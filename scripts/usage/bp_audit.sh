#!/usr/bin/env bash
# READ ONLY: Salesforce best-practice audit of QA metadata (custom fields, flows, validation rules, Apex, permission sets, catalog).
# Prints one JSON per section between =====SECTION markers.
TQ() { sf data query --use-tooling-api --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)]'; }
Q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)]'; }
echo "=====FIELDS"; TQ "SELECT DeveloperName, TableEnumOrId, Description, InlineHelpText, CreatedDate, CreatedBy.Name, LastModifiedDate FROM CustomField WHERE NamespacePrefix = null" | gzip | base64 -w0; echo
echo "=====ENTITIES"; TQ "SELECT Id, DeveloperName FROM CustomObject WHERE NamespacePrefix = null" | gzip | base64 -w0; echo
echo "=====VR"; TQ "SELECT ValidationName, EntityDefinition.QualifiedApiName, Active, Description, ErrorMessage, ErrorDisplayField, CreatedBy.Name, LastModifiedDate FROM ValidationRule WHERE NamespacePrefix = null" | gzip | base64 -w0; echo
echo "=====APEX"; TQ "SELECT Name, ApiVersion, Status, LengthWithoutComments, CreatedBy.Name, LastModifiedDate FROM ApexClass WHERE NamespacePrefix = null" | gzip | base64 -w0; echo
echo "=====TRIGGERS"; TQ "SELECT Name, TableEnumOrId, ApiVersion, Status, UsageBeforeInsert, UsageAfterInsert, UsageBeforeUpdate, UsageAfterUpdate FROM ApexTrigger WHERE NamespacePrefix = null" | gzip | base64 -w0; echo
echo "=====COVERAGE"; TQ "SELECT ApexClassOrTrigger.Name, NumLinesCovered, NumLinesUncovered FROM ApexCodeCoverageAggregate" | gzip | base64 -w0; echo
echo "=====ORGCOV"; TQ "SELECT PercentCovered FROM ApexOrgWideCoverage" ; echo
echo "=====PERMSETS"; Q "SELECT Name, Label, IsCustom, Description, (SELECT Id FROM Assignments) FROM PermissionSet WHERE IsOwnedByProfile = false AND NamespacePrefix = null AND IsCustom = true" | gzip | base64 -w0; echo
echo "=====PRODUCTS"; Q "SELECT ProductCode, Name, IsActive, Description, Family, Type, QuantityUnitOfMeasure FROM Product2" | gzip | base64 -w0; echo
echo "=====DT"; Q "SELECT DeveloperName, SetupName, Status, LastSyncDate, LastModifiedDate FROM DecisionTable" | gzip | base64 -w0; echo
echo "=====FLOWDEFS"; TQ "SELECT Id, DeveloperName, ActiveVersionId, LatestVersionId, Description FROM FlowDefinition WHERE NamespacePrefix = null" | gzip | base64 -w0; echo
echo "=====FLOWVERS"; TQ "SELECT Definition.DeveloperName, VersionNumber, Status, ProcessType, ApiVersion, LastModifiedBy.Name, LastModifiedDate FROM Flow WHERE Status = 'Active' AND Definition.NamespacePrefix = null" | gzip | base64 -w0; echo
# Active flow metadata, analysed locally in the run
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
sf data query --use-tooling-api --query "SELECT Definition.DeveloperName FROM Flow WHERE Status = 'Active' AND Definition.NamespacePrefix = null" --target-org target --json 2>/dev/null | jq -r '.result.records[].Definition.DeveloperName' | sort -u > all.txt
xargs -n 40 < all.txt | while read names; do args=""; for n in $names; do args="$args --metadata Flow:$n"; done; sf project retrieve start $args --target-org target >/dev/null 2>&1; done
echo "=====FLOWS"; python3 - <<'PY' | gzip | base64 -w0
import re, glob, json, os
out=[]
for f in glob.glob('force-app/**/*.flow-meta.xml', recursive=True):
    s=open(f).read(); n=os.path.basename(f).replace('.flow-meta.xml','')
    st=re.search(r'<start>.*?</start>', s, re.S); st=st.group(0) if st else ''
    g=lambda p,t=st: (re.search(p,t) or [None,None])[1]
    dml=['recordCreates','recordUpdates','recordDeletes']
    dml_n=sum(len(re.findall('<%s>'%d,s)) for d in dml)
    lookups=len(re.findall('<recordLookups>',s))
    # elements with fault connectors
    faultable=dml+['recordLookups','actionCalls']
    total_faultable=0; with_fault=0
    for d in faultable:
        for m in re.finditer(r'<%s>.*?</%s>'%(d,d), s, re.S):
            total_faultable+=1
            if '<faultConnector>' in m.group(0): with_fault+=1
    # DML / lookup inside loop: element reachable from a loop's nextValueConnector before noMoreValues (approx: loop body targets)
    loops=re.findall(r'<loops>.*?</loops>', s, re.S)
    names={}
    for d in ['recordCreates','recordUpdates','recordDeletes','recordLookups','assignments','decisions','actionCalls','subflows','screens','loops']:
        for m in re.finditer(r'<%s>\s*<name>([^<]+)</name>(.*?)</%s>'%(d,d), s, re.S):
            conns=re.findall(r'<targetReference>([^<]+)</targetReference>', m.group(2))
            names[m.group(1)]=(d,conns)
    in_loop=set()
    for lp in loops:
        ln=re.search(r'<name>([^<]+)</name>',lp).group(1)
        nxt=re.search(r'<nextValueConnector>\s*<targetReference>([^<]+)',lp)
        if not nxt: continue
        stack=[nxt.group(1)]; seen=set()
        while stack:
            x=stack.pop()
            if x in seen or x==ln or x not in names: continue
            seen.add(x); typ,conns=names[x]
            if typ in ('recordCreates','recordUpdates','recordDeletes','recordLookups'): in_loop.add(x)
            stack.extend(conns)
    hard_ids=sorted(set(re.findall(r'<stringValue>([a-zA-Z0-9]{3}[a-zA-Z0-9]{12}(?:[a-zA-Z0-9]{3})?)</stringValue>', s)))
    hard_ids=[h for h in hard_ids if re.match(r'^(001|003|005|006|00G|00e|0PS|01t|01s|01u|0Q0|801|800|a0|0fw|1BT|1C9)', h) and re.search(r'\d',h)]
    out.append({'flow':n,'processType':g(r'<processType>([^<]+)',s),'object':g(r'<object>([^<]+)'),'trigger':g(r'<triggerType>([^<]+)'),
      'recordTrigger':g(r'<recordTriggerType>([^<]+)'),'async':'AsyncAfterCommit' in st,'scheduled':'<scheduledPaths>' in st and 'offsetNumber' in st,
      'entryFilter': bool(re.search(r'<filters>|<filterFormula>', st)),'desc': bool(re.search(r'<description>[^<]{5,}',s)),'api':g(r'<apiVersion>([^<]+)',s),
      'runInMode':g(r'<runInMode>([^<]+)',s),'dml':dml_n,'lookups':lookups,'faultable':total_faultable,'withFault':with_fault,'dmlInLoop':sorted(in_loop),
      'hardIds':hard_ids[:5],'elements':len(names)})
print(json.dumps(out))
PY
echo
echo "=====FLOWS_DONE"
