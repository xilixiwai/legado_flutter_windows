"""Package real Flutter captures; only label/crop/scale, never repaint the UI."""
from pathlib import Path
import hashlib
import json
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / 'build/liquid-study'
OUT = ROOT / 'docs/liquid-theme-research/codex-optical-study'
SCREENS = OUT / 'screens'
EVIDENCE = OUT / 'evidence'
SCREENS.mkdir(parents=True, exist_ok=True)
EVIDENCE.mkdir(parents=True, exist_ok=True)
font = ImageFont.truetype('C:/Windows/Fonts/segoeui.ttf', 21)
small = ImageFont.truetype('C:/Windows/Fonts/segoeui.ttf', 16)
records = []

def record(src, dest, operation):
    records.append({'source': str(src.relative_to(ROOT)),
                    'sourceSha256': hashlib.sha256(src.read_bytes()).hexdigest(),
                    'delivered': str(dest.relative_to(OUT)), 'operation': operation,
                    'deliveredSha256': hashlib.sha256(dest.read_bytes()).hexdigest()})

for tone in ['light', 'dark']:
    tiles = []
    for design in ['glm', 'deepseek', 'codex']:
        src = BUILD / f'native/{design}-{tone}-native.png'
        im = Image.open(src).convert('RGB')
        dest = SCREENS / f'{design}-{tone}-native.jpg'
        im.save(dest, quality=96, subsampling=0)
        record(src, dest, 'Full native capture, same pixels, JPEG quality 96')
        tile = Image.new('RGB', (640, 449), '#eef1f4')
        ImageDraw.Draw(tile).text((14, 9), design.upper() + ' / ' + tone, font=font, fill='#193347')
        im.thumbnail((640, 402), Image.Resampling.LANCZOS)
        tile.paste(im, (0, 47))
        tiles.append(tile)
    sheet = Image.new('RGB', (1920, 449), '#eef1f4')
    for index, tile in enumerate(tiles):
        sheet.paste(tile, (640 * index, 0))
    sheet.save(SCREENS / f'compare-{tone}.jpg', quality=95, subsampling=0)

    # Two complete native multi-selection windows, with no review bar.
    src = BUILD / f'native/codex-{tone}-selected-native.png'
    dest = SCREENS / f'codex-{tone}-selection-native.jpg'
    Image.open(src).convert('RGB').save(dest, quality=96, subsampling=0)
    record(src, dest, 'Full native capture, same pixels, JPEG quality 96')

    # Preserve test-engine 2x local crops as lossless PNGs for edge/text inspection.
    for state in ['card', 'hover', 'states']:
        src = BUILD / f'screens/codex-{tone}-{state}.png'
        dest = SCREENS / src.name
        dest.write_bytes(src.read_bytes())
        record(src, dest, 'Unmodified Flutter test-engine PNG / DPR 2')
    for suffix in ['narrow-dpi150-text125', 'narrow-scrolled']:
        src = BUILD / f'screens/codex-{tone}-{suffix}.png'
        dest = SCREENS / src.with_suffix('.jpg').name
        Image.open(src).convert('RGB').save(dest, quality=96, subsampling=0)
        record(src, dest, 'Same pixels, JPEG quality 96 / DPR 1.5 / text 1.25')

    # Reference hover and multi-select crops, with their original physical pixels.
    panels = []
    for design in ['glm', 'deepseek', 'codex']:
        for state in ['hover', 'states']:
            src = BUILD / f'screens/{design}-{tone}-{state}.png'
            im = Image.open(src).convert('RGB')
            panel = Image.new('RGB', (max(1060, im.width), 44 + im.height), '#eef1f4')
            ImageDraw.Draw(panel).text((12, 8), f'{design.upper()} / {state} / original 2x pixels', font=small, fill='#193347')
            panel.paste(im, (0, 44))
            panels.append(panel)
    width = max(p.width for p in panels)
    sheet = Image.new('RGB', (width * 2, sum(max(panels[i].height, panels[i+1].height) for i in [0,2,4])), '#eef1f4')
    top = 0
    for i in [0,2,4]:
        sheet.paste(panels[i], (0,top))
        sheet.paste(panels[i+1], (width,top))
        top += max(panels[i].height, panels[i+1].height)
    sheet.save(SCREENS / f'compare-states-{tone}.jpg', quality=96, subsampling=0)

for source in (BUILD / 'native').glob('*.json'):
    (EVIDENCE / source.name).write_bytes(source.read_bytes())
(EVIDENCE / 'capture-manifest.json').write_text(json.dumps(records, ensure_ascii=False, indent=2), encoding='utf8')
(EVIDENCE / 'raster-matrix.json').write_bytes((BUILD / 'render-evidence.json').read_bytes())
print(json.dumps({'screens': len(list(SCREENS.glob('*'))), 'output': str(OUT)}))
