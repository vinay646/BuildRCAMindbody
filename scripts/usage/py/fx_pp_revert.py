#!/usr/bin/env python3
"""Removes the Mindbody FX steps from the ACTIVE RLM_DefaultPricingProcedure version and closes the sequence gap."""
import sys, re
src, out = sys.argv[1], sys.argv[2]
x = re.sub(r'>\s+<', '><', open(src).read())
vers = re.findall(r'<versions>.*?</versions>', x, re.S)
act = [v for v in vers if '<status>Active</status>' in v][0]
assert 'MindbodyFx' in act, 'no FX steps'
fx = [int(re.search(r'<sequenceNumber>(\d+)</sequenceNumber><shouldExpos', b).group(1)) for b in re.findall(r'<steps>(?:(?!<steps>).)*?</steps>', act, re.S) if re.search(r'<name>MindbodyFx[A-Za-z]*</name><resultIncluded>', b)]
v = re.sub(r'<steps>(?:(?!<steps>).)*?</steps>', lambda m: '' if re.search(r'<name>MindbodyFx', m.group(0)) or '<parentStep>MindbodyFx' in m.group(0) else m.group(0), act, flags=re.S)
def shift(mm):
    b = mm.group(0)
    if '<parentStep>' in b: return b
    m = re.search(r'<sequenceNumber>(\d+)</sequenceNumber>(<shouldExpos)', b)
    if not m: return b
    k = int(m.group(1)); d = sum(1 for f in fx if f < k)
    return b if d == 0 else b[:m.start()] + f'<sequenceNumber>{k - d}</sequenceNumber>' + m.group(2) + b[m.end():]
v = re.sub(r'<steps>(?:(?!<steps>).)*?</steps>', shift, v, flags=re.S)
assert 'MindbodyFx' not in v
first = x.index(vers[0]); last = x.rindex(vers[-1]) + len(vers[-1])
open(out, 'w').write(x[:first] + v + x[last:]); print('REVERTED FX steps')
