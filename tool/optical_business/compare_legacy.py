"""Compare unchanged themes in real Flutter before/after captures."""

import json
from pathlib import Path

from PIL import Image, ImageChops

ROOT = Path('build/optical-business')
BEFORE = ROOT / 'before'
AFTER = ROOT / 'after'
PROFILES = ('quietLibrary', 'precisionLibrary', 'modernEditorial', 'liquid')
before_manifest = {item['name']: item for item in json.loads((BEFORE / 'manifest.json').read_text(encoding='utf-8'))}
after_manifest = {item['name']: item for item in json.loads((AFTER / 'manifest.json').read_text(encoding='utf-8'))}
records = []
for name, before in sorted(before_manifest.items()):
    if not name.startswith(PROFILES):
        continue
    after = after_manifest[name]
    assert {key: before[key] for key in ('logical', 'dpr', 'textScale')} == {key: after[key] for key in ('logical', 'dpr', 'textScale')}, name
    with Image.open(BEFORE / f'{name}.png') as old, Image.open(AFTER / f'{name}.png') as new:
        assert old.size == new.size, name
        diff = ImageChops.difference(old.convert('RGBA'), new.convert('RGBA'))
        if diff.getbbox() is None:
            changed, max_delta = 0, 0
        else:
            pixels = list(diff.getdata())
            changed = sum(any(channel for channel in pixel[:3]) for pixel in pixels)
            max_delta = max(max(pixel[:3]) for pixel in pixels)
    records.append({'name': name, 'changedPixels': changed, 'maxChannelDelta': max_delta})
assert len(records) == 64, len(records)
summary = {'captures': len(records), 'identical': sum(row['changedPixels'] == 0 for row in records),
           'nonIdentical': [row for row in records if row['changedPixels']]}
out = ROOT / 'evidence' / 'legacy-comparison-final.json'
out.write_text(json.dumps({'summary': summary, 'captures': records}, ensure_ascii=False, indent=2), encoding='utf-8')
print(json.dumps(summary, ensure_ascii=False, indent=2))
