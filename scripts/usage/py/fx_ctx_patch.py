#!/usr/bin/env python3
"""Adds the quote exchange-rate pricing attributes to RLM_SalesTransactionContext (active version), in place:
  SalesTransaction: MbFxRate (number) <- Quote.MB_FX_Rate__c, MbUsdPriceBook (string) <- Quote.MB_FX_Source_Pricebook_Id__c,
                    MbUsdCurrency (string) <- Quote.MB_FX_Source_Currency__c
  SalesTransactionItem: MbFxUsdListPrice (number, input/output), no mapping (filled by pricing)."""
import sys, os
import xml.etree.ElementTree as ET
NS = 'http://soap.sforce.com/2006/04/metadata'; ET.register_namespace('', NS); n = lambda t: f'{{{NS}}}{t}'
HEADER = {'MbFxRate': ('number', 'MB_FX_Rate__c'), 'MbUsdPriceBook': ('string', 'MB_FX_Source_Pricebook_Id__c'), 'MbUsdCurrency': ('string', 'MB_FX_Source_Currency__c')}
ITEM = {'MbFxUsdPrice': 'number'}
path = sys.argv[1]; tree = ET.parse(path); root = tree.getroot()
ver = next(v for v in root.findall(n('contextDefinitionVersions')) if v.findtext(n('isActive')) == 'true')
def node(title): return next(x for x in ver.iter(n('contextNodes')) if x.findtext(n('title')) == title)
def add_attr(nd, name, dtype, ftype='input', transient='false'):
    for a in nd.findall(n('contextAttributes')):
        if a.findtext(n('title')) == name:
            if a.findtext(n('fieldType')) != ftype: a.find(n('fieldType')).text = ftype; print('attribute fieldType set:', name, ftype)
            else: print('attribute exists:', name)
            return
    a = ET.Element(n('contextAttributes'))
    tg = ET.SubElement(a, n('contextTags')); ET.SubElement(tg, n('title')).text = name
    for k, v in (('customMappingAllowed', 'false'), ('dataType', dtype), ('fieldType', ftype), ('key', 'false'),
                 ('localizationDisabled', 'false'), ('title', name), ('transient', transient), ('value', 'false')):
        ET.SubElement(a, n(k)).text = v
    idx = max(i for i, c in enumerate(list(nd)) if c.tag == n('contextAttributes')) + 1
    nd.insert(idx, a); print('attribute added:', nd.findtext(n('title')), name, dtype)
st = node('SalesTransaction'); it = node('SalesTransactionItem')
for name, (dt, f) in HEADER.items(): add_attr(st, name, dt)
for name, dt in ITEM.items(): add_attr(it, name, dt, 'inputoutput', 'true')
qm = next(m for m in ver.findall(n('contextMappings')) if m.findtext(n('title')) == 'QuoteEntitiesMapping')
nm = next(x for x in qm.findall(n('contextNodeMappings')) if x.findtext(n('contextNode')) == 'SalesTransaction')
mapped = {x.findtext(n('contextAttribute')) for x in nm.findall(n('contextAttributeMappings'))}
for name, (dt, field) in HEADER.items():
    if name in os.environ.get('FX_REMOVE_MAPS', ''): continue
    if name in mapped: print('mapping exists:', name); continue
    m = ET.Element(n('contextAttributeMappings'))
    h = ET.SubElement(m, n('contextAttrHydrationDetails'))
    ET.SubElement(h, n('objectName')).text = 'Quote'; ET.SubElement(h, n('queryAttribute')).text = field
    ET.SubElement(m, n('contextAttribute')).text = name; ET.SubElement(m, n('contextInputAttributeName')).text = field
    idx = max(i for i, c in enumerate(list(nm)) if c.tag == n('contextAttributeMappings')) + 1
    nm.insert(idx, m); print('mapping added:', name, '<- Quote.' + field)
import os
for name in [r for r in os.environ.get('FX_REMOVE_MAPS', '').split(',') if r]:
    for m in list(nm.findall(n('contextAttributeMappings'))):
        if m.findtext(n('contextAttribute')) == name: nm.remove(m); print('mapping removed:', name)
for name in [r for r in os.environ.get('FX_REMOVE_ATTRS', '').split(',') if r]:
    for nd in (st, it):
        for a in list(nd.findall(n('contextAttributes'))):
            if a.findtext(n('title')) == name: nd.remove(a); print('attribute removed:', name)
tree.write(path, xml_declaration=True, encoding='UTF-8')
