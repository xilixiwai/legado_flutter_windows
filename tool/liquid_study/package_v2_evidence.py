"""V2 evidence: retain original pixels, label comparisons, never repaint UI."""
from pathlib import Path
import hashlib
import json
import shutil
import sys
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / 'build/liquid-study-v2'
BASE = ROOT / 'build/liquid-study'
OUT = ROOT / 'docs/liquid-theme-research/codex-optical-study-v2'
SCREENS = OUT / 'screens'
EVIDENCE = OUT / 'evidence'


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def freeze_v1():
    target = BUILD / 'v1'
    target.mkdir(parents=True, exist_ok=True)
    matrix = json.loads((BASE / 'render-evidence.json').read_text(encoding='utf8'))
    records = []
    for row in matrix['images']:
        if not row['file'].startswith('codex-'):
            continue
        src = BASE / 'screens' / row['file']
        assert digest(src) == row['sha256'], src
        dest = target / row['file']
        if dest.exists():
            assert digest(dest) == row['sha256'], dest
        else:
            shutil.copyfile(src, dest)
        records.append(row)
    (BUILD / 'evidence/v1-baseline.json').write_text(json.dumps({
        'commit': 'fff580edef6b6b7726fe6e7202bc13e01b3c3f64',
        'version': '1.0.97+193', 'source': 'V1 preserved Flutter raster output',
        'images': records,
    }, ensure_ascii=False, indent=2), encoding='utf8')
    print(f'Preserved {len(records)} verified V1 rasters')


def package():
    SCREENS.mkdir(parents=True, exist_ok=True)
    EVIDENCE.mkdir(parents=True, exist_ok=True)
    font = ImageFont.truetype('C:/Windows/Fonts/segoeui.ttf', 20)
    records = []

    def deliver(src, dest, operation):
        if dest.suffix == '.png':
            shutil.copyfile(src, dest)
        else:
            Image.open(src).convert('RGB').save(dest, quality=96, subsampling=0)
        records.append({'source': str(src.relative_to(ROOT)),
                        'sourceSha256': digest(src),
                        'delivered': str(dest.relative_to(OUT)),
                        'deliveredSha256': digest(dest), 'operation': operation})

    for tone in ['light', 'dark']:
        for suffix in ['shelf', 'selection', 'narrow', 'narrow-scrolled',
                       'narrow-dpi150-text125', 'narrow-dpi150-text125-scrolled',
                       'dpi150-text125', 'dpi150-text125-scrolled']:
            src = BUILD / f'screens/codex-{tone}-{suffix}.png'
            deliver(src, SCREENS / src.with_suffix('.jpg').name, 'Same pixels / JPEG96')
        for suffix in ['card', 'hover', 'states', 'navigation']:
            src = BUILD / f'screens/codex-{tone}-{suffix}.png'
            deliver(src, SCREENS / src.name, 'Unmodified Flutter PNG / DPR2')
        for suffix in ['shelf', 'narrow-dpi150-text125']:
            before = Image.open(BUILD / f'v1/codex-{tone}-{suffix}.png').convert('RGB')
            after = Image.open(BUILD / f'screens/codex-{tone}-{suffix}.png').convert('RGB')
            assert before.size == after.size
            deliver(BUILD / f'v1/codex-{tone}-{suffix}.png',
                    SCREENS / f'v1-{tone}-{suffix}.jpg', 'Preserved V1 / same pixels / JPEG96')
            # Each pane scales equally; full-resolution originals are above.
            before.thumbnail((960, 600), Image.Resampling.LANCZOS)
            after.thumbnail((960, 600), Image.Resampling.LANCZOS)
            width, height = before.size
            sheet = Image.new('RGB', (width * 2, height + 42), '#e9eff3')
            draw = ImageDraw.Draw(sheet)
            draw.text((12, 8), 'V1 / 1.0.97+193 / ' + tone, font=font, fill='#183548')
            draw.text((width + 12, 8), 'V2 / 1.0.98+194 / ' + tone, font=font, fill='#183548')
            sheet.paste(before, (0, 42))
            sheet.paste(after, (width, 42))
            sheet.save(SCREENS / f'before-after-{tone}-{suffix}.jpg', quality=96, subsampling=0)
        native = BUILD / f'native/codex-{tone}-native.png'
        if native.exists():
            deliver(native, SCREENS / f'codex-{tone}-native.jpg', 'Windows Release export / same pixels / JPEG96')

    for name in ['render-evidence.json', 'evidence/v1-baseline.json',
                 'evidence/protected-verification.json', 'evidence/validation.json',
                 'evidence/gui-session.json']:
        src = BUILD / name
        if src.exists():
            shutil.copyfile(src, EVIDENCE / src.name)
    for src in (BUILD / 'native').glob('*.json'):
        shutil.copyfile(src, EVIDENCE / src.name)
    (EVIDENCE / 'capture-manifest.json').write_text(json.dumps(records, ensure_ascii=False, indent=2), encoding='utf8')
    print(f'Packaged {len(records)} source images into {OUT}')


if __name__ == '__main__':
    if '--freeze-v1' in sys.argv:
        freeze_v1()
    else:
        package()
