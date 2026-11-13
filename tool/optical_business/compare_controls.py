"""Compare real Flutter controls and responsive search captures; no mock UI."""

import json
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

ROOT = Path('build/optical-business')
BEFORE = ROOT / 'material-control-before'
AFTER = ROOT / 'material-control-after'
OUT = Path('build/optical-controls/evidence')
OUT.mkdir(parents=True, exist_ok=True)
before = {r['name']: r for r in json.loads((BEFORE / 'manifest.json').read_text(encoding='utf-8'))}
after = {r['name']: r for r in json.loads((AFTER / 'manifest.json').read_text(encoding='utf-8'))}
assert before.keys() == after.keys()
rows = []
for name in sorted(before):
    assert all(before[name][key] == after[name][key] for key in ('logical', 'dpr', 'textScale'))
    with Image.open(BEFORE / f'{name}.png') as a, Image.open(AFTER / f'{name}.png') as b:
        assert a.size == b.size
        delta = ImageChops.difference(a.convert('RGB'), b.convert('RGB'))
        bbox = delta.getbbox()
        pixels = delta.crop(bbox).get_flattened_data() if bbox else []
        count, maximum = 0, 0
        for px in pixels:
            count += bool(any(px))
            maximum = max(maximum, max(px))
        rows.append(dict(name=name, changedPixels=count, maxChannelDelta=maximum, bbox=bbox))

legacy = [r for r in rows if not r['name'].startswith('optical-')]
url = [r for r in rows if r['name'].startswith('optical-') and 'subscriptions-edit-url' in r['name']]
dark_menu = [r for r in rows if r['name'].startswith('optical-dark-') and ('article-style' in r['name'] or 'editor-dropdown' in r['name'])]
def same(r):
    # Report the exact count too: a one-level AA difference is not hidden.
    return r['changedPixels'] <= 16 and r['maxChannelDelta'] <= 1
summary = dict(captures=len(rows), legacyExact=sum(r['changedPixels'] == 0 for r in legacy),
               legacyCount=len(legacy), legacyWithinNoise=sum(map(same, legacy)),
               urlExact=sum(r['changedPixels'] == 0 for r in url), urlCount=len(url),
               darkMenuExact=sum(r['changedPixels'] == 0 for r in dark_menu), darkMenuCount=len(dark_menu),
               legacyVariance=[r for r in legacy if r['changedPixels']])
search = []
for dark in ('light', 'dark'):
    for narrow in ('', '-narrow125'):
        names = [f'optical-{dark}-{page}{narrow}' for page in ('discovery', 'sources')]
        assert after[names[0]]['fieldRect'] == after[names[1]]['fieldRect']
        search.append(dict(names=names, before=[before[n]['fieldRect'] for n in names],
                           after=[after[n]['fieldRect'] for n in names]))
(OUT / 'comparison.json').write_text(json.dumps(dict(summary=summary, search=search, captures=rows), ensure_ascii=False, indent=2), encoding='utf-8')
print(json.dumps(dict(summary=summary, search=search), ensure_ascii=False, indent=2))
assert all(map(same, legacy)), 'legacy regression'
assert all(map(same, url)), 'read-only URL changed unexpectedly'
assert all(map(same, dark_menu)), 'approved dark menu changed'

def sheet(filename, cells, columns=2):
    width = 1280
    images = []
    for stage, name, title in cells:
        with Image.open((BEFORE if stage == 'before' else AFTER) / f'{name}.png') as image:
            # 1 logical pixel per output pixel; preserve complete production page.
            logical = after[name]['logical']
            resized = image.convert('RGB').resize((int(logical[0]), int(logical[1])), Image.Resampling.LANCZOS)
            images.append((resized, title))
    cell_height = max(im.height for im, _ in images) + 32
    out = Image.new('RGB', (width * columns, cell_height * ((len(cells) + columns - 1) // columns)), 'white')
    draw = ImageDraw.Draw(out)
    for i, (im, title) in enumerate(images):
        x, y = i % columns * width, i // columns * cell_height
        out.paste(im, (x, y + 32))
        draw.text((x + 12, y + 8), title, fill='black')
    out.save(OUT / filename)

for dark in ('light', 'dark'):
    sheet(f'url-{dark}.png', [(s, f'optical-{dark}-subscriptions-edit-url{focus}',
          f'{s.upper()} {dark} URL {focus or "default"}') for focus in ('', '-focus') for s in ('before', 'after')])
    sheet(f'article-menu-{dark}.png', [(s, f'optical-{dark}-edit-article-style-open', f'{s.upper()} {dark} article menu') for s in ('before', 'after')])
    sheet(f'article-states-{dark}.png', [('after', f'optical-{dark}-edit-article-style-{state}', f'AFTER {dark} {state}') for state in ('closed', 'hover', 'selected', 'selected-open')])
    for narrow in ('', '-narrow125'):
        sheet(f'search-{dark}{narrow}.png', [(s, f'optical-{dark}-{page}{narrow}', f'{s.upper()} {dark} {page}{narrow}') for s in ('before', 'after') for page in ('discovery', 'sources')])
