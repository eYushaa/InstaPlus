"""Compare Logos targets against 64-bit Instagram IPA Objective-C metadata."""
import csv

import re
import struct
import sys
import zipfile
from pathlib import Path


def inspect_image(b, classes):
    def u(i):
        return struct.unpack_from('<I', b, i)[0]

    def rel(i):
        return i + struct.unpack_from('<i', b, i)[0]

    def string(i):
        return b[i:b.index(b'\0', i, i+4096)].decode()

    def methods(m, prefix, result):
        if not m:
            return
        flags = u(m)
        stride = flags & 0xfffc
        if stride not in (12, 24) or u(m+4) > 10000:
            return
        for a in range(m+8, m+8+stride*u(m+4), stride):
            if flags >> 31:
                s = rel(a) if flags & 0x40000000 else u(rel(a))
                t = rel(a+4)
            else:
                s, t = u(a), u(a+8)
            result[prefix+string(s)] = string(t)

    # These builds have image-relative chained pointers or 4 GB preferred base.
    if u(0) != 0xfeedfacf:
        raise ValueError('Expected thin 64-bit Mach-O')
    sections = {}
    i = 32
    for _ in range(u(16)):
        if u(i) == 25:
            for j in range(i+72, i+u(i+4), 80):
                sections[b[j:j+16].rstrip(b'\0').decode()] = range(u(j+48), u(j+48)+u(j+40), 8)
        i += u(i+4)
    names = {}
    failures = 0
    for i in sections['__objc_classlist']:
        try:
            c = u(i)
            ro = u(c+32) & ~7
            name = string(u(ro+24))
            names[c] = name
            result = classes.setdefault(name, {})
            methods(u(ro+32), '-', result)
            methods(u((u(u(c)+32) & ~7)+32), '+', result)
        except (ValueError, struct.error, IndexError):
            failures += 1
    for i in sections.get('__objc_catlist', []):
        cat = u(i)
        name = names.get(u(cat+8))
        if name:
            methods(u(cat+16), '-', classes[name])
            methods(u(cat+24), '+', classes[name])
    print(len(names), 'classes,', failures, 'incomplete entries')


def scan(path):
    classes = {}
    with zipfile.ZipFile(path) as ipa:
        for name in ('Instagram', 'Frameworks/FBSharedFramework.framework/FBSharedFramework'):
            inspect_image(ipa.read('Payload/Instagram.app/'+name), classes)
    return classes


def report(images):
    make = Path('Makefile').read_text()
    with open('output/hooks.tsv', 'w', encoding='utf-8', newline='') as out:
        writer = csv.writer(out, delimiter='\t')
        writer.writerow(['file','built','class','selector','441','458'])
        for f in Path('src/Hooks').glob('*.x'):
            for name, body in re.findall(r'%hook (\w+)(.*?)%end', f.read_text(encoding='utf8'), re.S):
                for sign, decl in re.findall(r'^([-+])\s*\([^)]+\)([^\n{]+)', body, re.M):
                    sel = sign + (''.join(re.findall(r'\w+:', decl)) or decl.strip())
                    def status(d):
                        if name.startswith(('AV','NS','UI','CA','CL')):
                            return 'system'
                        if name not in d:
                            return 'class?'
                        return d[name].get(sel, 'selector?')
                    writer.writerow([f.name, f.as_posix() in make, name, sel, *map(status, images)])


    # Runtime lookups outside Logos. A missing getter may be an ivar or a dictionary key.
    with open('output/media-access.tsv', 'w', encoding='utf-8', newline='') as out:
        writer = csv.writer(out, delimiter='\t')
        writer.writerow(['class', 'getter', '441', '458'])
        access = {
            'FNFPlayer': ['currentItem', 'asset', 'representation'],
            'FNFVideoPlaybackItem': ['HDPlaybackURL', 'SDPlaybackURL'],
            'FNFQueuePlayerItem': ['hdProgressiveURL', 'sdProgressiveURL'],
            'IGFNFVideoPlayer': ['video'],
            '_TtC21IGVideoPlayerKitSwift13IGVideoPlayer': ['videoPlayer'],
            'IGPhoto': ['imageURLForWidth:'],
            'IGVideo': ['videoVersions', 'allVideoURLs', 'videoURLForCurrentNetworkConditions'],
            'IGDirectVisualMessage': ['rawVideo', 'video', 'rawPhoto', 'photo'],
            'IGDiscoveryGridItem': ['model'],
        }
        for name, keys in access.items():
            for key in keys:
                writer.writerow([name, key, *(d.get(name, {}).get('-'+key, '?') for d in images)])


if __name__ == '__main__':
    Path('output').mkdir(exist_ok=True)
    if len(sys.argv) != 3:
        sys.exit('Usage: python tools/compare_hooks.py old.ipa new.ipa')
    images = [scan(p) for p in sys.argv[1:]]
    report(images)
