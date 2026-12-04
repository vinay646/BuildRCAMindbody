#!/usr/bin/env python3
"""In the ACTIVE pricing procedure version only: on step MindbodyFXgetUSDlistprice remove the CurrencyIsoCode input
(it forced a USD entry lookup inside the quote's local price book, which has none) and read the USD List Price field."""
import re, sys
src, dst = sys.argv[1], sys.argv[2]
import os
STEPS = os.environ.get('STEPS', 'MindbodyFXgetUSDlistprice').split(',')
s = open(src).read()
out, n = [], 0
for part in re.split(r'(<versions>.*?</versions>)', s, flags=re.S):
    if part.startswith('<versions>') and '<status>Active</status>' in part:
        def fix(m):
            global n
            blk = m.group(0)
            if not any(f'<name>{x}</name>' in blk for x in STEPS): return blk
            b2 = re.sub(r'\s*<parameters>\s*<input>true</input>\s*<name>CurrencyIsoCode</name>.*?</parameters>', '', blk, flags=re.S)
            b2 = b2.replace('<value>Constant_UnitPrice_MB_PBE_FX_LP</value>', '<value>Constant_USD_MB_PBE_FX_LP</value>')
            n += (b2 != blk); return b2
        part = re.sub(r'<steps>(?:(?!<steps>).)*?</steps>', fix, part, flags=re.S)
    out.append(part)
if n < 1: sys.exit(f"step not patched (n={n})")
open(dst, 'w').write(''.join(out)); print("patched")
