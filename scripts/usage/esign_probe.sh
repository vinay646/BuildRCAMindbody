#!/usr/bin/env bash
# Read-only: what e-signature support exists in the org (objects, packages, named credentials, settings, quote document records)
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
qt() { sf data query --use-tooling-api --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)]'; }
echo "OBJECTS $(sf sobject list --sobject all --target-org target --json | jq -c '[.result[] | select(test("(?i)envelope|signature|esign|docusign|signer|recipient|documentgen|DocumentTemplate|Proposal"))]')"
echo "PACKAGES $(sf package installed list --target-org target --json 2>/dev/null | jq -c '[.result[]? | {n:.SubscriberPackageName, ns:.SubscriberPackageNamespace, v:.SubscriberPackageVersionNumber}]')"
echo "NAMEDCRED $(qt "SELECT DeveloperName, Endpoint FROM NamedCredential")"
echo "EXTCRED $(qt "SELECT DeveloperName, AuthenticationProtocol FROM ExternalCredential")"
for o in DocumentEnvelope DocumentEnvelopeRecipient DocumentRecipient DocumentSignatureRequest ESignatureEnvelope ESignatureRecipient; do
  d=$(sf sobject describe --sobject $o --target-org target --json 2>/dev/null | jq -c '{fields:[.result.fields[]? | select(.custom==false) | {n:.name, t:.type, p:([.picklistValues[]?.value]|join("|")), r:(.referenceTo|join(","))}]}' 2>/dev/null)
  [ -n "$d" ] && [ "$d" != '{"fields":[]}' ] && echo "DESC $o $d"
  echo "ROWS $o $(q "SELECT Id FROM $o LIMIT 3")"
done
echo "RLMSETTINGS $(sf data query --use-tooling-api --query "SELECT DurableId, MasterLabel FROM EntityDefinition WHERE QualifiedApiName LIKE '%Envelope%' OR QualifiedApiName LIKE '%Signature%'" --target-org target --json 2>&1 | jq -c '[.result.records[]? | .MasterLabel]')"
echo "QUOTEFIELDS $(sf sobject describe --sobject Quote --target-org target --json | jq -c '[.result.fields[] | select(.name|test("(?i)sign|envelope|document|proposal")) | .name]')"
echo "DOCRECS $(q "SELECT Id, Title, CreatedDate FROM ContentDocument WHERE Title LIKE '%Quote%' OR Title LIKE '%Proposal%' ORDER BY CreatedDate DESC LIMIT 5")"
echo "TPLS $(q "SELECT Name, IsActive, UsageType, ObjectType FROM DocumentTemplate WHERE UsageType = 'Revenue_Lifecycle_Management'")"
