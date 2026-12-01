"""QA: 'Mindbody line term from quote' filter back to term-defined lines WITHOUT a subscription term (renewal lines keep their own term)."""
import sys,re,os
src,out=sys.argv[1],sys.argv[2]; VER=os.environ.get('VER','4')
x=open(src).read()
vers=re.findall(r'<versions>.*?</versions>', x, re.S)
v=[t for t in vers if f'<versionNumber>{VER}</versionNumber>' in t][0]
assert 'MindbodyLineTermFromQuote' in v, 'step missing'
old=re.search(r'<advancedCondition>(?:(?!</advancedCondition>).)*?</advancedCondition>(?=(?:(?!<steps>).)*?<name>MindbodyLineTermFromQuoteFilter</name>)', v, re.S)
newc=("<advancedCondition><conditionLogic>1 AND (2 OR 3)</conditionLogic>"
      "<criteria><operator>Equals</operator><sequenceNumber>1</sequenceNumber><sourceFieldName>SellingModelType</sourceFieldName><value>&apos;TermDefined&apos;</value><valueType>Literal</valueType></criteria>"
      "<criteria><operator>IsNull</operator><sequenceNumber>2</sequenceNumber><sourceFieldName>SalesTransactionActionType</sourceFieldName></criteria>"
      "<criteria><operator>IsNull</operator><sequenceNumber>3</sequenceNumber><sourceFieldName>ItemSubscriptionTerm</sourceFieldName></criteria></advancedCondition>")
v2=v[:old.start()]+newc+v[old.end():]
v2=v2.replace('<label>Filter term-defined lines without a subscription term</label>','<label>Filter new-business term lines, or lines without a term</label>').replace('<label>Filter term-defined lines</label>','<label>Filter new-business term lines, or lines without a term</label>')
v2=v2.replace('<status>Active</status>','<status>Draft</status>')
first=x.index(vers[0]); last=x.rindex(vers[-1])+len(vers[-1])
open(out,'w').write(x[:first]+v2+x[last:]); print('BUILT option B on version', VER, 'old condition:', re.sub(r'\s+',' ',old.group(0))[:300])
