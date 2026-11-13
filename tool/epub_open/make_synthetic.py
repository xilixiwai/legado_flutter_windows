"""Small, explicitly synthetic many-chapter diagnostic; no source-book copying."""
from pathlib import Path
import hashlib
import json
from zipfile import ZipFile, ZIP_DEFLATED

root = Path('build/task-tmp/epub-open-20261113').resolve()
path = root / 'synthetic-4000.epub'
if path.exists():
    raise RuntimeError('Existing diagnostic fixture will not be overwritten')
count = 4000
with ZipFile(path, 'w', compression=ZIP_DEFLATED) as z:
    z.writestr('mimetype', 'application/epub+zip')
    z.writestr('META-INF/container.xml', '<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="book.opf" media-type="application/oebps-package+xml"/></rootfiles></container>')
    manifest = ''.join(f'<item id="c{i}" href="c{i}.xhtml" media-type="application/xhtml+xml"/>' for i in range(count))
    spine = ''.join(f'<itemref idref="c{i}"/>' for i in range(count))
    z.writestr('book.opf', f'<package xmlns="http://www.idpf.org/2007/opf" version="2.0" unique-identifier="id"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>Synthetic 4000 chapters</dc:title><dc:identifier id="id">synthetic4000</dc:identifier><dc:language>zh</dc:language></metadata><manifest><item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>{manifest}</manifest><spine toc="ncx">{spine}</spine></package>')
    entries = ''.join(f'<navPoint id="n{i}" playOrder="{i+1}"><navLabel><text>Chapter {i+1}</text></navLabel><content src="c{i}.xhtml"/></navPoint>' for i in range(count))
    z.writestr('toc.ncx', f'<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1"><head/><docTitle><text>Synthetic</text></docTitle><navMap>{entries}</navMap></ncx>')
    for i in range(count):
        body = '合成诊断正文，用于目录索引与跳章测试，不代表真实书籍。' * 12
        z.writestr(f'c{i}.xhtml', f'<html xmlns="http://www.w3.org/1999/xhtml"><head><title>Chapter {i+1}</title></head><body><h1>Chapter {i+1}</h1><p>{body}</p></body></html>')
data = {'samples': [{'path': str(path), 'bodyIndex': 0, 'synthetic': True, 'chapters': count, 'bytes': path.stat().st_size, 'sha256': hashlib.sha256(path.read_bytes()).hexdigest()}]}
(root / 'synthetic-manifest.json').write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding='utf-8')
print(json.dumps(data, ensure_ascii=True))
