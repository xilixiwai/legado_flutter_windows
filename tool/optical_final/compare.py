"""Compare full real Flutter frames at identical size/DPR/scale."""
from pathlib import Path
import json
from PIL import Image, ImageChops, ImageDraw
root = Path('build/optical-final')
records = []
for before in sorted((root/'before').glob('*.png')):
    after = root/'after'/before.name
    if not after.exists():
        raise RuntimeError('Missing after: '+before.name)
    a, b = Image.open(before).convert('RGBA'), Image.open(after).convert('RGBA')
    assert a.size == b.size
    delta = ImageChops.difference(a, b)
    extrema = delta.getextrema()
    bands = delta.split()
    mask = bands[0]
    for band in bands[1:]:
        mask = ImageChops.lighter(mask, band)
    pixels = a.width * a.height - mask.histogram()[0]
    records.append(dict(name=before.stem, pixels=pixels, maximum=max(v[1] for v in extrema), identical=pixels==0))
(root/'evidence'/'pixel-comparison.json').write_text(json.dumps(records,ensure_ascii=False,indent=2),encoding='utf-8')
legacy=[r for r in records if not r['name'].startswith('optical-')]
print(json.dumps(dict(total=len(records),legacy=len(legacy),legacyIdentical=sum(r['identical'] for r in legacy),legacyChanged=[r for r in legacy if not r['identical']]),ensure_ascii=False))
names=['detail','directory','reader-directory','settings-typography','results','source-url-focus']
for dark in ['light','dark']:
    canvas=Image.new('RGB',(1280,6*226),(234,238,242));d=ImageDraw.Draw(canvas)
    for row,name in enumerate(names):
        for col,stage in enumerate(['before','after']):
            file=root/stage/('optical-'+dark+'-'+name+'.png')
            im=Image.open(file).convert('RGB');im.thumbnail((630,200))
            canvas.paste(im,(col*640,row*226+23));d.text((col*640+8,row*226+4),stage+' / '+name,fill=(10,30,50))
    canvas.save(root/'evidence'/('comparison-'+dark+'.jpg'),quality=92)
