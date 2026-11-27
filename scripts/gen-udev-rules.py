#!/usr/bin/env python3
"""Turn the Android ueventd.rc files into udev rules for Ubuntu Touch.

usage: gen-udev-rules.py <rootfs /etc/passwd> <rootfs /etc/group> <ueventd.rc>... > 70-android.rules
Android user/group names are mapped to the ones that exist in the rootfs.
"""
import re, sys

passwd, group, files = sys.argv[1], sys.argv[2], sys.argv[3:]
users = {l.split(':')[0] for l in open(passwd) if l.strip()}
groups = {l.split(':')[0] for l in open(group) if l.strip()}

def pick(name, known):
    if name in known:
        return name
    if 'android_' + name in known:
        return 'android_' + name
    return None

rules = {}
for f in files:
    for line in open(f):
        p = line.split()
        if len(p) != 4 or not p[0].startswith('/dev/'):
            continue
        path, mode, owner, grp = p
        name = path[5:].rsplit('/', 1)[-1]
        if name in ('*', '') or not re.fullmatch(r'0[0-7]{3}', mode):
            continue
        parts = ['ACTION=="add"', 'KERNEL=="%s"' % name]
        if pick(owner, users):
            parts.append('OWNER="%s"' % pick(owner, users))
        if pick(grp, groups):
            parts.append('GROUP="%s"' % pick(grp, groups))
        parts.append('MODE="%s"' % mode)
        rules[path] = ', '.join(parts)

extra = ['ACTION=="add", KERNEL=="%s", MODE="0666"' % d
         for d in ('binder', 'hwbinder', 'vndbinder', 'ashmem')]
print('# Generated from the Android ueventd.rc files of the Moto G6 (ali)')
print('\n'.join(list(rules.values()) + extra))
