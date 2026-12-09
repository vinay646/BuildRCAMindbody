import sys, glob, xml.etree.ElementTree as ET
NS='{http://soap.sforce.com/2006/04/metadata}'
t=lambda e,k: e.findtext(NS+k)
for f in sys.argv[1:]:
    r=ET.parse(f).getroot()
    print('DEF', f.split('/')[-1], '| base', t(r,'baseReference') or t(r,'inheritedFrom'), '| title', t(r,'title'))
    for v in r.findall(NS+'contextDefinitionVersions'):
        print(' VERSION', t(v,'versionNumber'), 'active', t(v,'isActive'), 'start', t(v,'startDate'))
        if t(v,'isActive')!='true': continue
        for n in v.iter(NS+'contextNodes'):
            attrs=n.findall(NS+'contextAttributes')
            print('  NODE', t(n,'title'), '| tags', [t(x,'title') for x in n.findall(NS+'contextTags')], '| attrs', len(attrs))
            for a in attrs:
                print('   ATTR', t(a,'title'), '|', t(a,'dataType'), '|', t(a,'fieldType'), '| tags', [t(x,'title') for x in a.findall(NS+'contextTags')])
        for m in v.findall(NS+'contextMappings'):
            print('  MAPPING', t(m,'title'), 'default', t(m,'isDefault'))
            for nm in m.findall(NS+'contextNodeMappings'):
                print('   NMAP', (t(nm,'contextNode') or '').split('/')[-1], '->', t(nm,'object'))
                for am in nm.findall(NS+'contextAttributeMappings'):
                    print('    AMAP', (t(am,'contextAttribute') or '').split('/')[-1], '<-', t(am,'contextInputAttributeName'))
