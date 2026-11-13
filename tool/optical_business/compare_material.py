"""Compare identical Flutter capture states around the optical field adjustment."""

import json
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw


ROOT = Path('build/optical-business')
BEFORE = ROOT / 'material-before'
AFTER = ROOT / 'material-after'
before = {r['name']: r for r in json.loads((BEFORE / 'manifest.json').read_text(encoding='utf-8'))}
after = {r['name']: r for r in json.loads((AFTER / 'manifest.json').read_text(encoding='utf-8'))}
assert before.keys() == after.keys()
rows = []
for name in sorted(before):
    assert all(before[name][key] == after[name][key] for key in ('logical', 'dpr', 'textScale'))
    with Image.open(BEFORE / f'{name}.png') as old, Image.open(AFTER / f'{name}.png') as new:
        assert old.size == new.size
        delta = ImageChops.difference(old.convert('RGB'), new.convert('RGB'))
        bbox = delta.getbbox()
        pixels = list(delta.get_flattened_data()) if bbox is not None else []
        count = sum(any(px) for px in pixels)
        maximum = max((max(px) for px in pixels), default=0)
        rows.append({'name': name, 'changedPixels': count, 'maxChannelDelta': maximum, 'bbox': bbox})

legacy = [r for r in rows if not r['name'].startswith('optical-')]
dark = [r for r in rows if r['name'].startswith('optical-dark-')]
summary = {
    'captures': len(rows),
    'legacyExact': sum(r['changedPixels'] == 0 for r in legacy),
    'legacyWithin1Level2Pixels': sum(r['changedPixels'] <= 2 and r['maxChannelDelta'] <= 1 for r in legacy),
    'legacyCount': len(legacy),
    'legacyVariance': [r for r in legacy if r['changedPixels']],
    'opticalDarkUnchanged': sum(r['changedPixels'] == 0 for r in dark),
    'opticalDarkCount': len(dark),
    'opticalLightChanged': [r['name'] for r in rows if r['name'].startswith('optical-light-') and r['changedPixels']],
}
out = ROOT / 'evidence' / 'material-comparison.json'
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(json.dumps({'summary': summary, 'captures': rows}, ensure_ascii=False, indent=2), encoding='utf-8')
assert summary['legacyWithin1Level2Pixels'] == summary['legacyCount']
assert summary['opticalDarkUnchanged'] == summary['opticalDarkCount']
print(json.dumps(summary, ensure_ascii=False, indent=2))

for name in (
    'optical-light-discovery',
    'optical-light-sources-editor',
    'optical-light-sources-import',
    'optical-dark-sources-editor',
):
    with Image.open(BEFORE / f'{name}.png') as old, Image.open(AFTER / f'{name}.png') as new:
        paired = Image.new('RGB', (old.width + new.width, old.height + 40), 'white')
        paired.paste(old.convert('RGB'), (0, 40))
        paired.paste(new.convert('RGB'), (old.width, 40))
        draw = ImageDraw.Draw(paired)
        draw.text((16, 12), 'BEFORE 1.0.100+196', fill='black')
        draw.text((old.width + 16, 12), 'AFTER 1.0.101+197', fill='black')
        paired.save(ROOT / 'evidence' / f'compare-{name}.png')
