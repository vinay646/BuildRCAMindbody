#!/usr/bin/env python3
"""Quote exchange-rate pricing in the ACTIVE RLM_DefaultPricingProcedure version (in place), around "Get base prices from price book" (USD lookup before it, so discounts see the standard lookup last; conversion after it):
  1 Mindbody FX - get USD list price: same price book lookup (quote price book, quote currency) on the
    "MB Price Book Entries FX" table, reading the entry's USD List Price -> MbFxUsdPrice
  2 Mindbody FX - convert: lines with a USD List Price whose local List Price is 0 or blank get
    ListPrice = ROUND(MbFxUsdPrice x MbFxRate, 2). Lines with a local price keep it (manual override per currency).
Env: FX_DT_ID (decision table Id). Usage: fx_pp_patch2.py <retrieved file> <out file>"""
import sys, re, os
src, out = sys.argv[1], sys.argv[2]
x = re.sub(r'>\s+<', '><', open(src).read())
vers = re.findall(r'<versions>.*?</versions>', x, re.S)
act = [v for v in vers if '<status>Active</status>' in v][0]
n = re.search(r'<versionNumber>(\d+)</versionNumber>', act).group(1)
assert 'MindbodyFx' not in act, 'already applied'
blocks = re.findall(r'<steps>(?:(?!<steps>).)*?</steps>', act, re.S)
lp = next(b for b in blocks if '<name>Getbasepricesfrompricebook</name>' in b)
seq = int(re.search(r'<sequenceNumber>(\d+)</sequenceNumber><shouldExpos', lp).group(1))
def shift(mm):
    b = mm.group(0)
    if '<parentStep>' in b: return b
    m = re.search(r'<sequenceNumber>(\d+)</sequenceNumber>(<shouldExpos)', b)
    if not m or int(m.group(1)) < seq: return b
    return b[:m.start()] + f'<sequenceNumber>{int(m.group(1)) + 2}</sequenceNumber>' + m.group(2) + b[m.end():]
v = re.sub(r'<steps>(?:(?!<steps>).)*?</steps>', shift, act, flags=re.S)
CONST = 'Constant_USD_MB_PBE_FX_LP'
def lit(name, val, b): return re.sub(rf'(<name>{name}</name><output>false</output><type>Literal</type><value>)[^<]*', lambda m: m.group(1) + val, b)
usd = lp.replace('<name>Getbasepricesfrompricebook</name>', '<name>MindbodyFxUsdListPrice</name>')
usd = usd.replace('<label>Get base prices from price book</label>', '<label>Mindbody FX – get USD list price</label>')
usd = lit('LookUpName', 'MB Price Book Entries FX', usd); usd = lit('LookUpId', os.environ['FX_DT_ID'], usd); usd = lit('LookUpApiName', 'MB_PBE_FX', usd)
usd = lit('HideWaterfall', 'true', usd)
usd = re.sub(r'(<name>ListPriceField</name><output>false</output><type>Parameter</type><value>)[^<]*', lambda m: m.group(1) + CONST, usd)
usd = re.sub(r'(<name>ListPrice</name><output>true</output><type>Parameter</type><value>)ListPrice', r'\1MbFxUsdPrice', usd)
usd = re.sub(r'<sequenceNumber>\d+</sequenceNumber>(<shouldExpos)', f'<sequenceNumber>{seq}</sequenceNumber>\\1', usd, count=1)
assert 'MB_PBE_FX' in usd and CONST in usd and 'MbFxUsdPrice' in usd and os.environ['FX_DT_ID'] in usd, 'lookup copy failed'
FL = ('<shouldExposExecPathMsgOnly>true</shouldExposExecPathMsgOnly><shouldExposeConditionDetails>false</shouldExposeConditionDetails>'
      '<shouldShowExplExternally>false</shouldShowExplExternally>')
def P(nm, t, val, o=False): return f"<parameters><input>{'false' if o else 'true'}</input><name>{nm}</name><output>{'true' if o else 'false'}</output><type>{t}</type><value>{val}</value></parameters>"
G = 'MindbodyFxConversion'
conv = (f"<steps><hasNestedExplainability>false</hasNestedExplainability><label>Mindbody FX – convert USD list price to quote currency</label><name>{G}</name>"
  f"<resultIncluded>false</resultIncluded><sequenceNumber>{seq + 2}</sequenceNumber>{FL}<stepType>ListGroup</stepType></steps>"
  + ("<steps><advancedCondition><conditionLogic>1</conditionLogic><criteria><operator>IsNotNull</operator><sequenceNumber>1</sequenceNumber><sourceFieldName>Product</sourceFieldName></criteria>" if os.environ.get("FX_DIAG") else "<steps><advancedCondition><conditionLogic>1 AND (2 OR 3)</conditionLogic>"
  "<criteria><operator>IsNotNull</operator><sequenceNumber>1</sequenceNumber><sourceFieldName>MbFxUsdPrice</sourceFieldName></criteria>"
  "<criteria><operator>IsNull</operator><sequenceNumber>2</sequenceNumber><sourceFieldName>ListPrice</sourceFieldName></criteria>"
  "<criteria><operator>Equals</operator><sequenceNumber>3</sequenceNumber><sourceFieldName>ListPrice</sourceFieldName><value>0</value><valueType>Literal</valueType></criteria>") +
  f"</advancedCondition><hasNestedExplainability>false</hasNestedExplainability><label>Filter lines with a USD List Price and no local list price</label>"
  f"<name>{G}Filter</name><parentStep>{G}</parentStep><resultIncluded>false</resultIncluded><sequenceNumber>1</sequenceNumber>{FL}<stepType>AdvancedListFilter</stepType></steps>"
  "<steps><actionType>FormulaBasedPricing</actionType><customElement>"
  + P('formula-section-0-input', 'Formula', os.environ.get('FX_DIAG') or 'ROUND(MbFxUsdPrice * MbFxRate, 2)') + P('formulaSectionCount', 'Literal', '1')
  + P('HideWaterfall', 'Literal', 'false') + P('sectionCount', 'Literal', '0') + P('selectedFunction', 'Literal', 'Get') + P('IsRealTime', 'Literal', 'false')
  + P('formula-section-0-output', 'Parameter', 'ListPrice', True) + P('Output Variable', 'Parameter', 'ListPrice', True)
  + "</customElement><description>Formula Based Pricing</description><hasNestedExplainability>false</hasNestedExplainability>"
  f"<label>List price = USD list price x quote exchange rate</label><name>{G}Formula</name><parentStep>{G}</parentStep>"
  f"<resultIncluded>false</resultIncluded><sequenceNumber>2</sequenceNumber>{FL}<stepType>BusinessKnowledgeModel</stepType></steps>")
lp2 = re.sub(r'<sequenceNumber>\d+</sequenceNumber>(<shouldExpos)', f'<sequenceNumber>{seq + 1}</sequenceNumber>\\1', lp, count=1)
lps = re.sub(r'<sequenceNumber>\d+</sequenceNumber>(<shouldExpos)', f'<sequenceNumber>{seq + 2}</sequenceNumber>\\1', lp, count=1)
i = v.index(lps)
v = v[:i] + usd + lp2 + conv + v[i + len(lps):]
if f'<name>{CONST}</name>' not in v:
    j = v.index('<variables>')
    v = v[:j] + (f'<variables><collection>false</collection><dataType>Text</dataType><decimalPlaces>2</decimalPlaces><description>{CONST}</description>'
                 f'<input>false</input><name>{CONST}</name><output>false</output><type>Constant</type><value>MB_USD_List_Price__c</value></variables>') + v[j:]
first = x.index(vers[0]); last = x.rindex(vers[-1]) + len(vers[-1])
open(out, 'w').write(x[:first] + v + x[last:]); print('PATCHED active version', n, 'after step seq', seq)
