"""Read-only check that the main workspace and user files stayed unchanged."""

import hashlib
import json
import subprocess
from pathlib import Path

EVIDENCE = Path('build/optical-business/evidence')
before = json.loads((EVIDENCE / 'protected-before.json').read_text(encoding='utf-8'))
root = Path(__file__).resolve().parents[4]


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(8 * 1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


changed = []
for name, expected in before['files'].items():
    path = Path(name)
    if not path.is_file() or sha256_file(path) != expected:
        changed.append(name)
branch = subprocess.check_output(['git', 'branch', '--show-current'], cwd=root, text=True).strip()
head = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=root, text=True).strip()
status = subprocess.check_output(['git', 'status', '--porcelain', '-z'], cwd=root)
result = {
    'checkedFiles': len(before['files']),
    'changedFiles': changed,
    'rootBranchMatches': branch == before['root_branch'],
    'rootHeadMatches': head == before['root_head'],
    'rootStatusSha256Matches': hashlib.sha256(status).hexdigest() == before['status_sha256'],
}
(EVIDENCE / 'protected-after.json').write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding='utf-8')
print(json.dumps(result, ensure_ascii=False, indent=2))
if changed or not result['rootBranchMatches'] or not result['rootHeadMatches']:
    raise SystemExit(1)
