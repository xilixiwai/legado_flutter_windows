"""Compare selected production frames against retained, read-only 102 evidence."""
import json
import sys
from pathlib import Path
from PIL import Image, ImageChops
archive = Path(sys.argv[1])
root = Path('build/optical-final')
records = []
for group, current, previous in [
    ('business', root/'regression/material-control-final', archive/'optical-business/material-control-after'),
    ('shelf', Path('build/liquid-integration/final-ui'), archive/'liquid-integration/material-after'),
]:
    for file in sorted(current.glob('*.png')):
        old = previous/file.name
        if not old.exists():
            raise RuntimeError('Missing reference: '+str(old))
        a, b = Image.open(old).convert('RGBA'), Image.open(file).convert('RGBA')
        if a.size != b.size:
            raise RuntimeError('Geometry mismatch: '+file.name)
        delta = ImageChops.difference(a,b)
        mask = delta.split()[0]
        for band in delta.split()[1:]:
            mask = ImageChops.lighter(mask,band)
        count = a.width*a.height-mask.histogram()[0]
        records.append({'group':group,'name':file.stem,'pixels':count,'maximum':max(v[1] for v in delta.getextrema()),'identical':count==0})
metadata=[]
oldmeta={r['name']:r for r in json.loads((archive/'optical-business/material-control-after/manifest.json').read_text(encoding='utf-8-sig'))}
newmeta=json.loads((root/'regression/material-control-final/manifest.json').read_text(encoding='utf-8-sig'))
for r in newmeta:
    if 'fieldRect' in r:
        before=oldmeta[r['name']]
        metadata.append({'name':r['name'],'before':before.get('fieldRect'),'after':r['fieldRect'],'same':r['fieldRect']==before.get('fieldRect')})
result={'frames':len(records),'identical':sum(r['identical'] for r in records),'changed':[r for r in records if not r['identical']],'framesDetail':records,'fieldGeometry':metadata,'archive':str(archive)}
(root/'evidence/regression-comparison.json').write_text(json.dumps(result,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps({k:v for k,v in result.items() if k not in ['framesDetail','archive','fieldGeometry']},ensure_ascii=False))
print(json.dumps({'geometryCount':len(metadata),'geometryIdentical':sum(r['same'] for r in metadata)},ensure_ascii=False))
