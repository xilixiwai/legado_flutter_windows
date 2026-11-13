"""Summarize measured runs and check identical content/coordinates/resources."""
from pathlib import Path
import hashlib
import json
import sqlite3
from urllib.parse import quote

root = Path('build/task-tmp/epub-open-20261113').resolve()
output = Path('docs/epub-performance-20261113.json')
data = {'method': 'native callback/endOfFrame; application-cache first/reopen/hot; no OS cache flush',
        'versions': {'before': '1.0.103+199', 'after': '1.0.104+200'},
        'replicates': 1, 'runs': [], 'equivalence': []}
baseline = json.loads((root / 'baseline.json').read_text(encoding='utf-8'))
data['samples'] = [baseline['samples'][i] for i in [0, 3, 4]]
data['synthetic'] = json.loads((root / 'synthetic-manifest.json').read_text(encoding='utf-8'))
data['environment'] = {
    'os': 'Windows 11 Pro 10.0.26300',
    'cpu': 'AMD Ryzen 9 7945HX, 16 cores / 32 logical processors',
    'physicalMemoryBytes': 34024747008,
    'dart': '3.12.0', 'windowLogicalPixels': [1100, 800],
    'resourceSamplingMilliseconds': 100,
    'endpointClass': 'N; not human click-to-readable timing',
    'cpuUnit': 'one core = 100%; process cumulative CPU seconds',
    'ioUnit': 'process logical transfer bytes, not device IO',
    'peakScope': 'whole process including startup, opens and background observation',
    'osPageCache': 'not flushed',
}
data['profiles'] = {
    name: json.loads((root / name / 'profile.json').read_text(encoding='utf-8'))
    for name in ['profile-large-detail', 'profile-css-check', 'profile-resource-before']
}

for tag in ['baseline-measured', 'baseline-synthetic',
            'improved-measured', 'improved-synthetic',
            'finished-measured', 'finished-synthetic']:
    for path in sorted((root / tag).glob('sample-*/*-metrics.json')):
        run = json.loads(path.read_text(encoding='utf-8'))
        run.pop('observations', None)
        run['sample'] = Path(run['sample']).name
        run['evidence'] = str(path.relative_to(root))
        for opened in run.get('opens', []):
            body = opened.pop('bodyText', '')
            opened['bodyExcerptSha256'] = hashlib.sha256(body.encode()).hexdigest()
        data['runs'].append(run)

def normalized_text(folder):
    path = next((folder / 'book_cache').glob('*_epub.txt'))
    text = path.read_text(encoding='utf-8')
    for prefix in [str(folder), str(folder).replace('\\', '/')]:
        text = text.replace(prefix, '<SANDBOX>')
        text = text.replace(quote(prefix, safe="~!*'()-._"), '<SANDBOX>')
    return text

def chapter_rows(folder):
    uri = (folder / 'data/legado.db').resolve().as_uri() + '?mode=ro'
    with sqlite3.connect(uri, uri=True) as db:
        rows = db.execute('SELECT "index",title,start,end,is_volume,level,parent_id,is_fallback FROM chapters ORDER BY "index"').fetchall()
        progress = db.execute('SELECT dur_chapter_index,dur_chapter_pos FROM books').fetchall()
        return rows, progress

def assets(folder):
    return {str(p.relative_to(folder/'book_cache')):
            hashlib.sha256(p.read_bytes()).hexdigest()
            for p in (folder/'book_cache').rglob('*')
            if p.is_file() and '_epub_assets' in str(p.parent)}

for a, b, indices in [
    ('baseline-measured', 'finished-measured', [0, 3, 4]),
    ('baseline-synthetic', 'finished-synthetic', [0])]:
    for index in indices:
        before, after = root/a/f'sample-{index}', root/b/f'sample-{index}'
        x, y = normalized_text(before), normalized_text(after)
        xc, xp = chapter_rows(before)
        yc, yp = chapter_rows(after)
        xa, ya = assets(before), assets(after)
        row = dict(before=a, after=b, sample=index,
                   normalizedTextEqual=x==y,
                   normalizedUtf16Units=len(x.encode('utf-16-le'))//2,
                   normalizedTextSha256=hashlib.sha256(x.encode()).hexdigest(),
                   chapterCoordinatesEqual=xc==yc, chapters=len(xc),
                   resourceHashesEqual=xa==ya, resources=len(xa),
                   savedProgressBefore=xp, savedProgressAfter=yp,
                   savedProgressEqual=xp==yp)
        data['equivalence'].append(row)
        if not all(row[k] for k in ['normalizedTextEqual', 'chapterCoordinatesEqual',
                                   'resourceHashesEqual', 'savedProgressEqual']):
            raise RuntimeError('Content equivalence failed: ' + json.dumps(row))
        print(json.dumps(row, ensure_ascii=True))

data['sourceHashes'] = {str(p):hashlib.sha256(p.read_bytes()).hexdigest()
    for p in [Path('pubspec.yaml'), Path('lib/config/app_version.dart'),
              *Path('lib/model/local_book').glob('epub*.dart'),
              Path('lib/model/local_book/local_book_reader_service.dart'),
              Path('lib/ui/reader/read_page.dart')]}
data['external'] = {
    'Calibre': 'not found; unmeasured, user confirmed leave unmeasured',
    'KOReader': 'not found; unmeasured, user confirmed leave unmeasured',
    'Thorium': '3.5.1.0 actual same-book TOC/body/jump observed; no reliable precise timing'}
output.write_text(json.dumps(data,ensure_ascii=False,indent=2),encoding='utf-8')
print(str(output), output.stat().st_size)
