#!/usr/bin/env python3
"""Adds quote exchange-rate conversion to the ACTIVE RLM_DefaultPricingProcedure version (in place), right after
"Get base prices from price book":
  - Get USD list price: same price book lookup, from the quote's USD source price book in USD -> MbFxUsdPrice
  - Mindbody currency conversion: lines with a USD price and a quote Exchange Rate get ListPrice = ROUND(MbFxUsdPrice x MbFxRate, 2)
Usage: fx_pp_patch.py <retrieved file> <out file>"""
import sys, re, os
src, out = sys.argv[1], sys.argv[2]
x = re.sub(r'>\s+<', '><', open(src).read())
vers = re.findall(r'<versions>.*?</versions>', x, re.S)
act = [v for v in vers if '<status>Active</status>' in v][0]
n = re.search(r'<versionNumber>(\d+)</versionNumber>', act).group(1)
assert 'MindbodyFxUsdListPrice' not in act, 'already applied'
blocks = re.findall(r'<steps>(?:(?!<steps>).)*?</steps>', act, re.S)
lp = next(b for b in blocks if '<name>Getbasepricesfrompricebook</name>' in b)
seq = int(re.search(r'<sequenceNumber>(\d+)</sequenceNumber>\s*<shouldExpos', lp).group(1))
def shift(mm):
    b = mm.group(0)
    if '<parentStep>' in b: return b
    m = re.search(r'<sequenceNumber>(\d+)</sequenceNumber>(\s*<shouldExpos)', b)
    if not m or int(m.group(1)) <= seq: return b
    return b[:m.start()] + f'<sequenceNumber>{int(m.group(1)) + 2}</sequenceNumber>' + m.group(2) + b[m.end():]
v = re.sub(r'<steps>(?:(?!<steps>).)*?</steps>', shift, act, flags=re.S)
# 1. USD list price lookup = copy of the price book step
usd = lp.replace('<name>Getbasepricesfrompricebook</name>', '<name>MindbodyFxUsdListPrice</name>')
usd = usd.replace('<label>Get base prices from price book</label>', '<label>Mindbody FX – get USD list price</label>')
usd = re.sub(r'<name>Pricebook2Id</name><output>false</output><type>Parameter</type><value>[^<]*', '<name>Pricebook2Id</name><output>false</output><type>Literal</type><value>' + os.environ['FX_USD_BOOK'], usd)
usd = re.sub(r'(<name>HideWaterfall</name><output>false</output><type>Literal</type><value>)[^<]*', r'\1true', usd)
usd = re.sub(r'(<name>ListPrice</name><output>true</output><type>Parameter</type><value>)ListPrice', r'\1MbFxUsdPrice', usd)
import os
DTID = os.environ['FX_DT_ID']
STD = os.environ.get('FX_STD_DT') == '1'
if not STD: usd = re.sub(r'(<name>LookUpName</name><output>false</output><type>Literal</type><value>)[^<]*', r'\1MB USD Price Book Entries', usd)
if not STD: usd = re.sub(r'(<name>LookUpId</name><output>false</output><type>Literal</type><value>)[^<]*', r'\g<1>' + DTID, usd)
if not STD: usd = re.sub(r'(<name>LookUpApiName</name><output>false</output><type>Literal</type><value>)[^<]*', r'\1MB_USD_Price_Book_Entries', usd)
if not STD: usd = re.sub(r'(<name>ListPriceField</name><output>false</output><type>Parameter</type><value>)[^<]*', r'\1Constant_UnitPrice_MB_USD_Price_Book_Entries_LP', usd)
usd = re.sub(r'<sequenceNumber>\d+</sequenceNumber>(\s*<shouldExpos)', f'<sequenceNumber>{seq + 1}</sequenceNumber>\\1', usd, count=1)
if os.environ.get('FX_CUR_PARAM'):
    usd = usd.replace('<parameters><input>true</input><name>Pricebook2Id</name>', '<parameters><input>true</input><name>CurrencyIsoCode</name><output>false</output><type>Parameter</type><value>' + os.environ['FX_CUR_PARAM'] + '</value></parameters><parameters><input>true</input><name>Pricebook2Id</name>', 1)
if os.environ.get('FX_CUR_LITERAL'):
    usd = usd.replace('<parameters><input>true</input><name>Pricebook2Id</name>', '<parameters><input>true</input><name>CurrencyIsoCode</name><output>false</output><type>Literal</type><value>USD</value></parameters><parameters><input>true</input><name>Pricebook2Id</name>', 1)
assert os.environ['FX_USD_BOOK'] in usd and 'MbFxUsdPrice' in usd and (STD or 'MB_USD_Price_Book_Entries' in usd), 'lookup copy failed'
FL = ('<shouldExposExecPathMsgOnly>true</shouldExposExecPathMsgOnly><shouldExposeConditionDetails>false</shouldExposeConditionDetails>'
      '<shouldShowExplExternally>false</shouldShowExplExternally>')
def P(nm, t, val, o=False): return f"<parameters><input>{'false' if o else 'true'}</input><name>{nm}</name><output>{'true' if o else 'false'}</output><type>{t}</type><value>{val}</value></parameters>"
G = 'MindbodyFxConversion'
conv = (f"<steps><hasNestedExplainability>false</hasNestedExplainability><label>Mindbody FX – convert USD list price to quote currency</label><name>{G}</name>"
  f"<resultIncluded>false</resultIncluded><sequenceNumber>{seq + 2}</sequenceNumber>{FL}<stepType>ListGroup</stepType></steps>"
  + (f"<steps><advancedCondition><conditionLogic>1</conditionLogic>" if os.environ.get("FX_NO_RATE") else f"<steps><advancedCondition><conditionLogic>1 AND 2 AND 3</conditionLogic>")
  + f"<criteria><operator>IsNotNull</operator><sequenceNumber>1</sequenceNumber><sourceFieldName>{os.environ.get('FX_FILTER_TAG', 'MbFxUsdPrice')}</sourceFieldName></criteria>"
  + ("" if os.environ.get("FX_NO_RATE") else "<criteria><operator>IsNotNull</operator><sequenceNumber>2</sequenceNumber><sourceFieldName>MbFxRate</sourceFieldName></criteria>"
  "<criteria><operator>GreaterThan</operator><sequenceNumber>3</sequenceNumber><sourceFieldName>MbFxRate</sourceFieldName><value>0</value><valueType>Literal</valueType></criteria>") +
  f"</advancedCondition><hasNestedExplainability>false</hasNestedExplainability><label>Filter lines with a USD price and a quote exchange rate</label>"
  f"<name>{G}Filter</name><parentStep>{G}</parentStep><resultIncluded>false</resultIncluded><sequenceNumber>1</sequenceNumber>{FL}<stepType>AdvancedListFilter</stepType></steps>"
  f"<steps><actionType>FormulaBasedPricing</actionType><customElement>"
  + P('formula-section-0-input', 'Formula', os.environ.get('FX_FORMULA', 'ROUND(MbFxUsdPrice * MbFxRate, 2)')) + P('formulaSectionCount', 'Literal', '1')
  + P('HideWaterfall', 'Literal', 'false') + P('sectionCount', 'Literal', '0') + P('selectedFunction', 'Literal', 'Get') + P('IsRealTime', 'Literal', 'false')
  + P('formula-section-0-output', 'Parameter', 'ListPrice', True) + P('Output Variable', 'Parameter', 'ListPrice', True)
  + f"</customElement><description>Formula Based Pricing</description><hasNestedExplainability>false</hasNestedExplainability>"
  f"<label>List price = USD list price x quote exchange rate</label><name>{G}Formula</name><parentStep>{G}</parentStep>"
  f"<resultIncluded>false</resultIncluded><sequenceNumber>2</sequenceNumber>{FL}<stepType>BusinessKnowledgeModel</stepType></steps>")
i = v.index(lp) + len(lp) if lp in v else None
assert i, 'price book step moved'
if os.environ.get('FX_ONLY') == 'lookup': conv = ''
if os.environ.get('FX_ONLY') == 'conv': usd = ''
v = v[:i] + usd + conv + v[i:]
VAR = ('<variables><collection>false</collection><dataType>Text</dataType><decimalPlaces>2</decimalPlaces>'
       '<description>Constant_UnitPrice_MB_USD_Price_Book_Entries_LP</description><input>false</input>'
       '<name>Constant_UnitPrice_MB_USD_Price_Book_Entries_LP</name><output>false</output><type>Constant</type><value>UnitPrice</value></variables>')
if os.environ.get('FX_CUR_PARAM') == 'BaseCurrency' and '<name>BaseCurrency</name>' not in v:
    j = v.index('<variables>'); v = v[:j] + ('<variables><collection>false</collection><dataType>Text</dataType><decimalPlaces>2</decimalPlaces><description>Base price list currency</description>'
        '<input>false</input><name>BaseCurrency</name><output>false</output><type>Constant</type><value>USD</value></variables>') + v[j:]
if not STD and 'Constant_UnitPrice_MB_USD_Price_Book_Entries_LP</name>' not in v:
    j = v.index('<variables>'); v = v[:j] + VAR + v[j:]
first = x.index(vers[0]); last = x.rindex(vers[-1]) + len(vers[-1])
open(out, 'w').write(x[:first] + v + x[last:])
print('PATCHED active version', n, 'after step seq', seq)
