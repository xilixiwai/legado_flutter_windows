"""Package existing Flutter rasters; never synthesize or repaint application UI."""
import hashlib
import json
from pathlib import Path
import re
import subprocess
from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / 'build/liquid-integration'
OUT = ROOT / 'docs/liquid-theme-research/optical-integration'
(OUT / 'screens').mkdir(parents=True, exist_ok=True)
(OUT / 'evidence').mkdir(exist_ok=True)
font = ImageFont.truetype('C:/Windows/Fonts/msyh.ttc', 18)
records = []

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

for mode in ['light', 'dark']:
    original = ROOT / f'build/liquid-study/screens/codex-{mode}-shelf.png'
    integrated = BUILD / f'after/optical-{mode}.png'
    a, b = Image.open(original).convert('RGB'), Image.open(integrated).convert('RGB')
    assert a.size == b.size == (2560, 1600)
    pair = Image.new('RGB', (2560, 832), '#f2f2f2')
    pair.paste(a.resize((1280, 800), Image.Resampling.LANCZOS), (0, 32))
    pair.paste(b.resize((1280, 800), Image.Resampling.LANCZOS), (1280, 32))
    draw = ImageDraw.Draw(pair)
    draw.text((16, 4), 'V1 原始 Flutter 样板 · 1280×800 / DPR 2 / 文字100%', font=font, fill='#222222')
    draw.text((1296, 4), '正式组件整合 · 同书籍 / 同封面 / 同窗口 / 同字体', font=font, fill='#222222')
    path = OUT / f'screens/before-after-{mode}.jpg'
    pair.save(path, quality=92, subsampling=0)
    records.append({'comparison': path.name, 'original': str(original.relative_to(ROOT)),
                    'originalSha256': digest(original), 'integrated': str(integrated.relative_to(ROOT)),
                    'integratedSha256': digest(integrated), 'conditions': {'logical': [1280, 800], 'dpr': 2, 'textScale': 1}})
    for suffix in ['selection', 'narrow-dpi150-text125', 'narrow-dpi150-text125-scrolled']:
        path = BUILD / f'after/optical-{mode}-{suffix}.png'
        raster = Image.open(path).convert('RGB')
        logical = (640, 720) if 'narrow' in suffix else (1280, 800)
        raster.resize(logical, Image.Resampling.LANCZOS).save(OUT / f'screens/{mode}-{suffix}.jpg', quality=92, subsampling=0)

old_themes = []
for original in (BUILD / 'before').glob('*.png'):
    updated = BUILD / 'after' / original.name
    a, b = Image.open(original).convert('RGB'), Image.open(updated).convert('RGB')
    bbox = ImageChops.difference(a, b).getbbox()
    assert bbox is None, original.name
    old_themes.append({'name': original.name, 'dimensions': a.size, 'changedPixels': 0,
                       'beforeSha256': digest(original), 'afterSha256': digest(updated)})

visual_source = []
for name in ['lib/ui/theme/liquid_study_backdrop.dart', 'lib/ui/theme/liquid_study_material.dart']:
    expected = subprocess.check_output(['git', 'show', 'fff580ed:' + name], cwd=ROOT).decode('utf8')
    actual = (ROOT / name).read_text(encoding='utf8')
    assert expected.replace('\r\n', '\n') == actual.replace('\r\n', '\n'), name
    visual_source.append({'file': name, 'identicalToV1': True})
source = 'lib/ui/theme/app_theme.dart'
expected = subprocess.check_output(['git', 'show', 'fff580ed:' + source], cwd=ROOT).decode('utf8')
actual = (ROOT / source).read_text(encoding='utf8')
getters = lambda s: re.findall(r'Color get (\w+) => tone\(([^)]+)\)', s.split('enum AppVisualProfile')[0])
assert getters(expected) == getters(actual)
visual_source.append({'file': source, 'allV1ColorGettersIdentical': True, 'getterCount': len(getters(actual))})

report = {'renderer': 'Real Flutter production MainPage/BookshelfPage/Providers/in-memory DAO',
          'covers': '11 original fixture covers, manifest SHA checked by renderer',
          'v1Comparison': records, 'existingThemes': old_themes, 'v1VisualSource': visual_source,
          'intentionalBusinessDifferences': ['演示筛选改为现有全部/本地/分组入口；保留全部原分组',
              '排序连接现有四种排序；100%书卡起点保持，文字缩放时行高增长',
              '本地书卡使用真实阅读进度；样板页脚改为主菜单，并连接现有导入',
              '多选行保留批量分组/删除；所有阅读和右键操作沿用原链路']}
(OUT / 'evidence/visual-verification.json').write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding='utf8')
for name in ['manifest.json']:
    (OUT / f'evidence/render-{name}').write_bytes((BUILD / 'after' / name).read_bytes())
print(json.dumps({'comparisons': len(records), 'oldThemeImagesIdentical': len(old_themes), 'v1SourceChecks': visual_source}, ensure_ascii=False))
