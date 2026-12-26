#!/usr/bin/env python3
"""Append CIL rules to a policy file, skipping any whose types do not exist.

usage: cil_add_rules.py RULES.cil TARGET.cil [OTHER_POLICY.cil ...]
RULES has one (allow ...) or (genfscon ...) per line. Types may be declared in
TARGET or in any OTHER_POLICY file; files that do not exist are ignored.
"""
import os
import re
import sys


def main(rules, target, *others):
    declared, text = set(), ''
    for path in (target, *others):
        if not os.path.isfile(path):
            continue
        with open(path, encoding='utf-8') as f:
            s = f.read()
        declared.update(re.findall(r'^\((?:type|typeattribute|typealias) ([^\s()]+)\)', s, re.M))
        text += s + '\n'
    present = set(text.split('\n'))
    add, skipped = [], []
    for line in open(rules, encoding='utf-8'):
        line = line.strip()
        if not line or line.startswith(';') or line in present:
            continue
        m = re.match(r'\(allow (\S+) (\S+) ', line)
        g = re.match(r'(\(genfscon \S+ \S+ )\(u object_r (\S+) ', line)
        if not m and not g:
            sys.exit(f'{rules}: unsupported statement: {line}')
        # a second genfscon for a path is an error when its label differs
        if g and g.group(1) in text:
            continue
        types = m.groups() if m else (g.group(2),)
        (add if all(t in declared for t in types) else skipped).append(line)
    if add:
        with open(target, encoding='utf-8') as f:
            tail = '' if f.read().endswith('\n') else '\n'
        with open(target, 'a', encoding='utf-8') as f:
            f.write(tail + '\n'.join(add) + '\n')
    print(f'{os.path.basename(target)}: {len(add)} rules added, {len(skipped)} skipped')
    for s in skipped:
        print(f'  type not in this ROM: {s}')


if __name__ == '__main__':
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    main(*sys.argv[1:])
