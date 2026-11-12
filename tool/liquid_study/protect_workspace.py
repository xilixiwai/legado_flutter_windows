"""Hash protected original workspace files; never open a live database connection."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import argparse

ROOT = Path(__file__).resolve().parents[4]
parser = argparse.ArgumentParser()
parser.add_argument('action', nargs='?', default='snapshot', choices=['snapshot', 'verify'])
parser.add_argument('--output', default='build/liquid-study/evidence')
args = parser.parse_args()
OUT = Path(__file__).resolve().parents[2] / args.output

def snapshot():
    paths = []
    for relative in ['data', 'book_cache', 'dist', 'build/windows/x64/runner/Release']:
        directory = ROOT / relative
        if directory.exists():
            paths.extend(p for p in directory.rglob('*') if p.is_file())
    paths.extend(ROOT.glob('*.bat'))
    status = subprocess.check_output(['git', 'status', '--porcelain', '-z'], cwd=ROOT)
    # All modified tracked source and all third-party study files remain protected.
    names = subprocess.check_output(['git', 'diff', '--name-only', '-z'], cwd=ROOT).decode().split('\0')
    paths.extend(ROOT / n for n in names if n and (ROOT / n).is_file())
    for relative in ['tool', 'docs/liquid-theme-research/v4-independent']:
        directory = ROOT / relative
        if directory.exists():
            paths.extend(p for p in directory.rglob('*') if p.is_file())
    prefs = Path(os.environ['APPDATA']) / 'com.example' / 'legado_windows' / 'shared_preferences.json'
    if prefs.exists():
        paths.append(prefs)
    hashes = {}
    for path in sorted(set(paths)):
        with path.open('rb') as f:
            hashes[str(path)] = hashlib.file_digest(f, 'sha256').hexdigest()
    return {'root_head': subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT).decode().strip(),
            'root_branch': subprocess.check_output(['git', 'branch', '--show-current'], cwd=ROOT).decode().strip(),
            'status_sha256': hashlib.sha256(status).hexdigest(), 'files': hashes}

OUT.mkdir(parents=True, exist_ok=True)
result = snapshot()
if args.action == 'verify':
    before = json.loads((OUT / 'protected-before.json').read_text(encoding='utf8'))
    changes = [p for p, digest in before['files'].items() if result['files'].get(p) != digest]
    final = {'files_checked': len(before['files']), 'changed': changes,
             'root_head_unchanged': before['root_head'] == result['root_head'],
             'root_branch_unchanged': before['root_branch'] == result['root_branch'],
             'root_git_status_unchanged': before['status_sha256'] == result['status_sha256']}
    (OUT / 'protected-verification.json').write_text(json.dumps(final, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps(final, ensure_ascii=False))
    sys.exit(bool(changes) or not all(final[k] for k in ['root_head_unchanged', 'root_branch_unchanged', 'root_git_status_unchanged']))
else:
    (OUT / 'protected-before.json').write_text(json.dumps(result, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps({'protected_files': len(result['files']), 'head': result['root_head'], 'branch': result['root_branch']}))
