"""Run the development-only native reader with isolated writable data.
Windows process CPU/peak-working-set/I/O are process totals (not device I/O).
No OS cache flushing, source-file copies, or real preferences are used.
"""
import argparse
import ctypes as C
from ctypes import wintypes as W
import datetime
import hashlib
import json
import os
from pathlib import Path
import subprocess
import time

class Memory(C.Structure):
    _fields_ = [('cb', W.DWORD), ('PageFaultCount', W.DWORD)] + [
        (name, C.c_size_t) for name in ['PeakWorkingSetSize', 'WorkingSetSize',
        'QuotaPeakPagedPoolUsage', 'QuotaPagedPoolUsage',
        'QuotaPeakNonPagedPoolUsage', 'QuotaNonPagedPoolUsage',
        'PagefileUsage', 'PeakPagefileUsage']]

class IO(C.Structure):
    _fields_ = [(name, C.c_ulonglong) for name in ['ReadOperationCount',
        'WriteOperationCount', 'OtherOperationCount', 'ReadTransferCount',
        'WriteTransferCount', 'OtherTransferCount']]

kernel = C.WinDLL('kernel32', use_last_error=True)
psapi = C.WinDLL('psapi', use_last_error=True)
kernel.GetProcessTimes.argtypes = [W.HANDLE] + [C.POINTER(W.FILETIME)] * 4
kernel.GetProcessIoCounters.argtypes = [W.HANDLE, C.POINTER(IO)]
psapi.GetProcessMemoryInfo.argtypes = [W.HANDLE, C.POINTER(Memory), W.DWORD]

def resources(process):
    handle = W.HANDLE(int(process._handle))
    mem = Memory(); mem.cb = C.sizeof(mem)
    counters = IO()
    times = [W.FILETIME() for _ in range(4)]
    ok = [psapi.GetProcessMemoryInfo(handle, C.byref(mem), mem.cb),
          kernel.GetProcessIoCounters(handle, C.byref(counters)),
          kernel.GetProcessTimes(handle, *[C.byref(t) for t in times])]
    if not all(ok):
        raise C.WinError(C.get_last_error())
    seconds = lambda f: ((f.dwHighDateTime << 32) + f.dwLowDateTime) / 10000000
    return dict(peakWorkingSetBytes=mem.PeakWorkingSetSize,
        workingSetBytes=mem.WorkingSetSize,
        cpuSeconds=seconds(times[2]) + seconds(times[3]),
        readBytes=counters.ReadTransferCount, writeBytes=counters.WriteTransferCount)

def run(exe, root, sample, body, condition, opens, background):
    root.mkdir(parents=True, exist_ok=True)
    (root / '.epub-open-sandbox').touch()
    (root / 'request.json').write_text(json.dumps(dict(sample=str(sample),
        bodyIndex=body, condition=condition, opens=opens, backgroundSeconds=background)), encoding='utf-8')
    env = os.environ.copy()
    for key, name in [('APPDATA', 'Roaming'), ('LOCALAPPDATA', 'Local')]:
        folder = root / name; folder.mkdir(exist_ok=True); env[key] = str(folder)
    env['PATH'] = str(exe.parent) + os.pathsep + str(Path.cwd()) + os.pathsep + env['PATH']
    stamp = datetime.datetime.now().astimezone().isoformat()
    start = time.perf_counter()
    history = []
    with (root / f'{condition}.log').open('wb') as log:
        proc = subprocess.Popen([str(exe)], cwd=root, env=env, stdout=log, stderr=log)
        peak_cpu = 0; previous = None
        try:
            while proc.poll() is None:
                current = resources(proc); current['elapsedSeconds'] = time.perf_counter() - start
                if previous:
                    cpu = (current['cpuSeconds'] - previous['cpuSeconds']) / (current['elapsedSeconds'] - previous['elapsedSeconds']) * 100
                    peak_cpu = max(peak_cpu, cpu)
                history.append(current); previous = current
                if current['elapsedSeconds'] > 420:
                    proc.terminate(); raise TimeoutError('Isolated measurement exceeded 420s')
                time.sleep(.1)
            last = resources(proc)
        finally:
            if proc.poll() is None: proc.terminate(); proc.wait()
    result = dict(started=stamp, durationSeconds=time.perf_counter()-start,
        exitCode=proc.returncode, sample=str(sample), condition=condition,
        process=last, peakCpuOneCorePercent=peak_cpu, observations=history)
    result_path = root / 'result.json'
    if result_path.exists(): result['opens'] = json.loads(result_path.read_text(encoding='utf-8'))
    error = root / 'error.txt'
    if proc.returncode and error.exists(): result['error'] = error.read_text(encoding='utf-8')
    (root / f'{condition}-metrics.json').write_text(json.dumps(result,ensure_ascii=False,indent=2), encoding='utf-8')
    print(json.dumps({k:v for k,v in result.items() if k != 'observations'},ensure_ascii=True), flush=True)
    if proc.returncode: raise RuntimeError('Native measurement failed')

if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--exe', required=True, type=Path)
    parser.add_argument('--tag', required=True)
    parser.add_argument('--samples', default='0,3,4')
    parser.add_argument('--background', default=120, type=int)
    parser.add_argument('--repeat', action='store_true')
    parser.add_argument('--manifest', type=Path)
    args = parser.parse_args()
    evidence = Path('build/task-tmp/epub-open-20261113').resolve()
    baseline = json.loads((evidence/'baseline.json').read_text(encoding='utf-8'))
    if args.manifest:
        baseline = json.loads(args.manifest.read_text(encoding='utf-8'))
    body_indices = [7, 7, 4, 4, 17]
    for index in map(int,args.samples.split(',')):
        sample = Path(baseline['samples'][index]['path'])
        root = evidence / args.tag / f'sample-{index}'
        if (root/'data').exists() and not args.repeat:
            raise RuntimeError('First-open data already exists; choose a new tag or --repeat')
        body = baseline['samples'][index].get('bodyIndex', body_indices[index] if index < 5 else 0)
        run(args.exe.resolve(),root,sample,body,
            'reopen' if args.repeat else 'first-app-cache',1 if args.repeat else 2,args.background)
