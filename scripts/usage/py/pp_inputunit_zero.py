#!/usr/bin/env python3
"""ACTIVE version: the standard filter 'lines without derived or last-trxn pricing or an input unit price' also takes lines
whose InputUnitPrice is 0 (local entries are 0 when the price comes from the USD conversion)."""
import re, sys
s = open(sys.argv[1]).read(); out = []; hit = 0
NEW = ("<advancedCondition><conditionLogic>(1 OR 5) AND 2 AND 3 AND 4</conditionLogic>"
 "<criteria><operator>IsNull</operator><sequenceNumber>1</sequenceNumber><sourceFieldName>InputUnitPrice</sourceFieldName></criteria>"
 "<criteria><operator>NotEquals</operator><sequenceNumber>2</sequenceNumber><sourceFieldName>ItemPricingSource</sourceFieldName><value>&apos;LastTransaction&apos;</value><valueType>Literal</valueType></criteria>"
 "<criteria><operator>IsNotNull</operator><sequenceNumber>3</sequenceNumber><sourceFieldName>DerivedPricingAttribute</sourceFieldName></criteria>"
 "<criteria><operator>Equals</operator><sequenceNumber>4</sequenceNumber><sourceFieldName>DerivedPricingAttribute</sourceFieldName><value>false</value><valueType>Literal</valueType></criteria>"
 "<criteria><operator>Equals</operator><sequenceNumber>5</sequenceNumber><sourceFieldName>InputUnitPrice</sourceFieldName><value>0</value><valueType>Literal</valueType></criteria>"
 "</advancedCondition>")
for part in re.split(r'(<versions>.*?</versions>)', s, flags=re.S):
    if part.startswith('<versions>') and '<status>Active</status>' in part:
        def fix(m):
            global hit
            b = m.group(0)
            if '<name>Filterlineswithoutderivedorlasttransactionpricingoraninputunitprice</name>' in b:
                b = re.sub(r'<advancedCondition>.*?</advancedCondition>', NEW, b, flags=re.S); hit += 1
            return b
        part = re.sub(r'<steps>(?:(?!<steps>).)*?</steps>', fix, part, flags=re.S)
    out.append(part)
if hit != 1: sys.exit(f"not patched {hit}")
open(sys.argv[2], 'w').write(''.join(out)); print("patched")
