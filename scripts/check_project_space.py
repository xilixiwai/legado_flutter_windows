#!/usr/bin/env python3
"""Read-only allocation gate; --self-test uses and cleans a tiny temporary fixture."""
import argparse
import ctypes
import json
import os
from pathlib import Path
from tempfile import TemporaryDirectory

DEFAULT_EXCLUDED_ROOT_PATHS = ("build", ".dart_tool", "backups")


def inspect(root, excluded_root_paths=DEFAULT_EXCLUDED_ROOT_PATHS):
    root = Path(root).resolve()
    excluded_paths = tuple(Path(path).as_posix().strip("/") for path in excluded_root_paths)
    excluded_keys = {os.path.normcase(path) for path in excluded_paths}
    kernel = None
    if os.name == 'nt':
        kernel = ctypes.WinDLL('kernel32', use_last_error=True)
        kernel.CreateFileW.argtypes = [ctypes.c_wchar_p, ctypes.c_uint32, ctypes.c_uint32, ctypes.c_void_p, ctypes.c_uint32, ctypes.c_uint32, ctypes.c_void_p]
        kernel.CreateFileW.restype = ctypes.c_void_p
        kernel.GetFileInformationByHandleEx.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_void_p, ctypes.c_uint32]
        kernel.CloseHandle.argtypes = [ctypes.c_void_p]
    class StandardInfo(ctypes.Structure):
        _fields_ = [('allocation', ctypes.c_longlong), ('length', ctypes.c_longlong), ('links', ctypes.c_uint32), ('pending', ctypes.c_ubyte), ('directory', ctypes.c_ubyte)]
    def allocation(path, info):
        if kernel is None:
            return getattr(info, 'st_blocks', (info.st_size + 511) // 512) * 512
        handle = kernel.CreateFileW(str(path), 0, 7, None, 3, 0x02200000, None)
        if handle == ctypes.c_void_p(-1).value:
            raise OSError(ctypes.get_last_error(), 'Cannot open allocation metadata', str(path))
        try:
            result = StandardInfo()
            if not kernel.GetFileInformationByHandleEx(handle, 1, ctypes.byref(result), ctypes.sizeof(result)):
                raise OSError(ctypes.get_last_error(), 'Cannot read allocation metadata', str(path))
            return result.allocation
        finally:
            kernel.CloseHandle(handle)
    todo = [root]
    seen = set()
    total = logical = files = links = duplicate_links = 0
    errors = []
    groups = {}
    matched_excluded_paths = set()
    while todo:
        directory = todo.pop()
        try:
            with os.scandir(directory) as entries:
                for entry in entries:
                    path = Path(entry.path)
                    try:
                        info = entry.stat(follow_symlinks=False)
                        if getattr(info, 'st_file_attributes', 0) & 0x400 or entry.is_symlink():
                            links += 1
                            continue
                        if entry.is_dir(follow_symlinks=False):
                            relative = path.relative_to(root)
                            relative_name = relative.as_posix()
                            if len(relative.parts) == 1 and os.path.normcase(relative_name) in excluded_keys:
                                matched_excluded_paths.add(relative_name)
                                continue
                            todo.append(path)
                            continue
                        identity = (info.st_dev, info.st_ino)
                        if not info.st_ino:
                            file_info = path.stat(follow_symlinks=False)
                            identity = (file_info.st_dev, file_info.st_ino)
                        if identity[1] and identity in seen:
                            duplicate_links += 1
                            continue
                        if identity[1]:
                            seen.add(identity)
                        count = allocation(path, info)
                        total += count
                        logical += info.st_size
                        files += 1
                        rel = path.relative_to(root)
                        group = rel.parts[0] if len(rel.parts) > 1 else '(root files)'
                        groups[group] = groups.get(group, 0) + count
                    except OSError as error:
                        errors.append(str(error))
        except OSError as error:
            errors.append(str(error))
    return {
        'root': str(root),
        'allocated_bytes': total,
        'logical_bytes': logical,
        'allocated_GB': round(total / 1e9, 6),
        'allocated_GiB': round(total / 2**30, 6),
        'files': files,
        'skipped_reparse_points': links,
        'deduplicated_hardlinks': duplicate_links,
        'excluded_paths': list(excluded_paths),
        'matched_excluded_paths': sorted(matched_excluded_paths),
        'excluded_path_count': len(excluded_paths),
        'matched_excluded_path_count': len(matched_excluded_paths),
        'error_count': len(errors),
        'errors': errors[:20],
        'top_level_bytes': dict(sorted(groups.items(), key=lambda item: item[1], reverse=True)),
    }


def gate_exit_code(result, limit_bytes):
    if result['error_count']:
        return 2
    return 0 if result['allocated_bytes'] <= limit_bytes else 1


def self_test():
    with TemporaryDirectory(prefix='.check-project-space-self-test-') as temporary:
        root = Path(temporary)
        (root / 'src').mkdir()
        (root / 'src' / 'small.txt').write_text('source', encoding='utf-8')
        for excluded in DEFAULT_EXCLUDED_ROOT_PATHS:
            nested = root / excluded / 'must-not-be-read'
            nested.mkdir(parents=True)
            (nested / 'sentinel.bin').write_bytes(b'x' * 4096)

        excluded_roots = {(root / item).resolve() for item in DEFAULT_EXCLUDED_ROOT_PATHS}
        scanned_paths = []
        real_scandir = os.scandir

        def guarded_scandir(path):
            resolved = Path(path).resolve()
            if resolved in excluded_roots or any(parent in excluded_roots for parent in resolved.parents):
                raise AssertionError(f"Excluded subtree was scanned: {resolved.name}")
            scanned_paths.append(resolved)
            return real_scandir(path)

        os.scandir = guarded_scandir
        try:
            result = inspect(root)
        finally:
            os.scandir = real_scandir

        if result['error_count'] or result['files'] != 1:
            raise AssertionError(f"Expected only one controlled file to be counted: {result}")
        if set(result['matched_excluded_paths']) != set(DEFAULT_EXCLUDED_ROOT_PATHS):
            raise AssertionError(f"Exclusion reporting mismatch: {result['matched_excluded_paths']}")
        if gate_exit_code(result, result['allocated_bytes']) != 0:
            raise AssertionError("Expected the within-limit sample to pass")
        if result['allocated_bytes'] <= 0 or gate_exit_code(result, result['allocated_bytes'] - 1) != 1:
            raise AssertionError("Expected the over-limit sample to fail")
        print("PASS: controlled sample passes; over-limit sample fails; build/, .dart_tool/, and backups/ were reported and not traversed")
    return 0

def main():
    default_root = Path(__file__).resolve().parents[1]
    marker = default_root / '.git'
    if marker.is_file():
        pointer = marker.read_text(encoding='utf-8').strip()
        if pointer.startswith('gitdir: '):
            gitdir = (default_root / pointer[8:]).resolve()
            if gitdir.parent.name == 'worktrees' and gitdir.parent.parent.name == '.git':
                default_root = gitdir.parent.parent.parent
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=default_root)
    parser.add_argument('--max-gb', type=float, default=2.0, help='Hard limit in decimal GB for included controlled assets (default: 2).')
    parser.add_argument('--self-test', action='store_true', help='Run tiny temporary-directory positive/negative and exclusion tests; do not inspect the project root.')
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    if args.max_gb <= 0:
        parser.error('--max-gb must be positive')
    root = args.root.resolve()
    if not root.is_dir():
        parser.error('Project root must be an existing directory')
    result = inspect(root)
    result['limit_bytes'] = int(args.max_gb * 1e9)
    exit_code = gate_exit_code(result, result['limit_bytes'])
    result['passed'] = exit_code == 0
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return exit_code

if __name__ == '__main__':
    raise SystemExit(main())

