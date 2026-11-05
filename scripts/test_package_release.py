"""隔离合成打包回归。仅主 EXE 借用版本资源，不运行任何合成包。"""
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
import zipfile

ROOT = Path(__file__).resolve().parents[1]
QA = ROOT / 'build' / 'package-qa'
RELEASE = ROOT / 'build/windows/x64/runner/Release'
POWERSHELL = shutil.which('pwsh') or shutil.which('powershell')
REQUIRED = [
    'legado_overlay_poc.exe', 'flutter_windows.dll', 'data/app.so',
    'data/icudtl.dat', 'data/flutter_assets/AssetManifest.bin',
    'data/flutter_assets/FontManifest.json',
    'data/flutter_assets/NativeAssetsManifest.json',
]


def snapshot(path):
    return {p.relative_to(path).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in path.rglob('*') if p.is_file()}


class PackageReleaseTest(unittest.TestCase):
    def setUp(self):
        self.assertIsNotNone(POWERSHELL)
        QA.mkdir(parents=True, exist_ok=True)
        self.root = Path(tempfile.mkdtemp(prefix='synthetic-', dir=QA))
        self.build = self.root / 'build/windows/x64/runner/Release'
        self.build.mkdir(parents=True)
        (self.root / 'scripts').mkdir()
        shutil.copy2(ROOT / 'scripts/package_release.ps1', self.root / 'scripts')
        shutil.copy2(ROOT / 'pubspec.yaml', self.root)
        shutil.copy2(RELEASE / 'legado_windows.exe', self.build)
        for name in REQUIRED:
            self.write(name, '{}')
        self.write('data/flutter_assets/config/settings.json', '{"legal":true}')
        for name in ['LICENSE', 'NOTICE', 'THIRD_PARTY_NOTICES.md', 'README.md']:
            (self.root / name).write_text('synthetic document', encoding='utf-8')
        (self.root / 'dist').mkdir()
        (self.root / 'dist/preserved.txt').write_text('do not change', encoding='utf-8')

    def write(self, name, text='synthetic user data'):
        p = self.build / name
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(text, encoding='utf-8')

    def run_package(self, success):
        before = snapshot(self.build)
        dist_before = snapshot(ROOT / 'dist')
        result = subprocess.run([
            POWERSHELL, '-NoProfile', '-File',
            str(self.root / 'scripts/package_release.ps1'),
            '-OutputDir', 'build/candidate',
        ], capture_output=True)
        (self.root / 'result.log').write_bytes(result.stdout + result.stderr)
        self.assertEqual(snapshot(self.build), before, 'source build mutated')
        self.assertEqual(snapshot(ROOT / 'dist'), dist_before, 'real dist mutated')
        self.assertEqual((self.root / 'dist/preserved.txt').read_text(), 'do not change')
        packages = list((self.root / 'build/candidate').glob('*.zip'))
        if not success:
            self.assertNotEqual(result.returncode, 0, result.stdout)
            self.assertEqual(packages, [])
            return
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(len(packages), 1)
        with zipfile.ZipFile(packages[0]) as archive:
            self.assertIsNone(archive.testzip())
            names = {name.replace('\\', '/') for name in archive.namelist()}
            for name in REQUIRED + ['legado_windows.exe', 'data/flutter_assets/config/settings.json']:
                self.assertIn('legado-windows/' + name, names)
            for name in names:
                lower = name.lower()
                self.assertFalse(lower.endswith(('.db', '.db-wal', '.db-shm', '.log', '.pdb')))
                self.assertFalse(lower.endswith(('temp_progress.json', 'temp_progress_private.json')))
                self.assertNotIn('/book_cache/', lower)
                self.assertNotIn('/logs/', lower)
            self.assertNotIn('legado-windows/native_assets.json', names)
            archive.extractall(self.root / 'unpacked')
            for item in archive.infolist():
                if not item.is_dir():
                    self.assertEqual((self.root / 'unpacked' / item.filename).read_bytes(), archive.read(item))
        return names

    def test_clean_release_keeps_runtime_and_json(self):
        self.run_package(True)

    def test_public_private_progress_and_other_traces_are_excluded(self):
        for name in ['temp_progress.json', 'temp_progress_private.json',
                     'legado.db', 'legado.db-wal', 'legado.db-shm',
                     'legado_private.db', 'legado_private.db-wal', 'legado_private.db-shm']:
            self.write('data/' + name)
        self.write('logs/runtime.log')
        self.write('book_cache/private/book.txt')
        self.write('native_assets.json', '{"build-path":"synthetic absolute path"}')
        self.write('symbols.pdb')
        self.run_package(True)

    def test_nested_progress_is_rejected(self):
        self.write('data/flutter_assets/extra/temp_progress_private.json')
        self.run_package(False)

    def test_unknown_data_file_is_rejected(self):
        self.write('data/reading-notes.json')
        self.run_package(False)

    def test_missing_overlay_is_rejected(self):
        (self.build / 'legado_overlay_poc.exe').unlink()
        self.run_package(False)

    def test_missing_core_resource_is_rejected(self):
        (self.build / 'data/icudtl.dat').unlink()
        self.run_package(False)


if __name__ == '__main__':
    unittest.main(verbosity=2)
