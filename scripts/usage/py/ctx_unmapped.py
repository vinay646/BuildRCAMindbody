import sys, xml.etree.ElementTree as ET
NS='http://soap.sforce.com/2006/04/metadata'; n=lambda t:f'{{{NS}}}{t}'
r=ET.parse(sys.argv[1]).getroot(); ver=next(v for v in r.findall(n('contextDefinitionVersions')) if v.findtext(n('isActive'))=='true')
maps={}
for m in ver.findall(n('contextMappings')):
    for nm in m.findall(n('contextNodeMappings')):
        for am in nm.findall(n('contextAttributeMappings')): maps.setdefault((m.findtext(n('title')), nm.findtext(n('contextNode'))), set()).add(am.findtext(n('contextAttribute')))
print('mappings:', sorted({k[0] for k in maps}))
for nd in ver.iter(n('contextNodes')):
    t=nd.findtext(n('title'))
    if t not in ('SalesTransaction','SalesTransactionItem'): continue
    for a in nd.findall(n('contextAttributes')):
        if a.find(n('inheritedFrom')) is not None: continue
        nm=a.findtext(n('title')); inq=nm in maps.get(('QuoteEntitiesMapping',t),set())
        print(t, nm, a.findtext(n('fieldType')), a.findtext(n('dataType')), 'quote-mapped' if inq else 'NOT quote-mapped', [k[0] for k,v in maps.items() if k[1]==t and nm in v])
