#!/usr/bin/env python3
"""ACTIVE version only: FX filter -> every line with a product; FX formula -> $DIAG (diagnosis, restored afterwards)."""
import re, sys, os
s = open(sys.argv[1]).read(); d = os.environ['DIAG']; out = []; hit = 0
for part in re.split(r'(<versions>.*?</versions>)', s, flags=re.S):
    if part.startswith('<versions>') and '<status>Active</status>' in part:
        def fix(m):
            global hit
            b = m.group(0)
            if '<name>FilterlineswithaUSDListPriceandnolocallistprice</name>' in b:
                b = re.sub(r'<advancedCondition>.*?</advancedCondition>', '<advancedCondition><conditionLogic>1</conditionLogic><criteria><operator>IsNotNull</operator><sequenceNumber>1</sequenceNumber><sourceFieldName>Product</sourceFieldName></criteria></advancedCondition>', b, flags=re.S); hit += 1
            if '<name>ListpriceUSDlistpricexquoteexchangerate</name>' in b:
                b = b.replace('<value>ROUND(MbFxUsdPrice * MbFxRate, 2)</value>', f'<value>{d}</value>'); hit += 1
            return b
        part = re.sub(r'<steps>(?:(?!<steps>).)*?</steps>', fix, part, flags=re.S)
    out.append(part)
if hit != 2: sys.exit(f"diag not applied {hit}")
open(sys.argv[2], 'w').write(''.join(out)); print("diag", d)
