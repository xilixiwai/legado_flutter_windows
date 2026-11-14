"""Memory-audit sampler (tool-only).

Launches the memory-profile harness exe in an isolated sandbox, samples
Working Set / Peak Working Set / Private Bytes every 100 ms, aligns the
curve to [MEM-STAGE] markers from the app log, and writes JSON evidence.
Private Bytes come from PROCESS_MEMORY_COUNTERS_EX.PrivateUsage.
"""
import argparse
import ctypes as C
from ctypes import wintypes as W
import datetime
import json
import os
from pathlib import Path
import subprocess
import time


class _MemEx(C.Structure):
    _fields_ = [('cb', W.DWORD), ('PageFaultCount', W.DWORD)] + [
        (name, C.c_size_t) for name in [
            'PeakWorkingSetSize', 'WorkingSetSize', 'QuotaPeakPagedPoolUsage',
            'QuotaPagedPoolUsage', 'QuotaPeakNonPagedPoolUsage',
            'QuotaNonPagedPoolUsage', 'PagefileUsage', 'PeakPagefileUsage',
            'PrivateUsage']]


kernel = C.WinDLL('kernel32', use_last_error=True)
psapi = C.WinDLL('psapi', use_last_error=True)
psapi.GetProcessMemoryInfo.argtypes = [W.HANDLE, C.POINTER(_MemEx), W.DWORD]


def sample(handle_int):
    handle = W.HANDLE(handle_int)
    mem = _MemEx(); mem.cb = C.sizeof(mem)
    if not psapi.GetProcessMemoryInfo(handle, C.byref(mem), mem.cb):
        raise C.WinError(C.get_last_error())
    return dict(ws=mem.WorkingSetSize, peakWs=mem.PeakWorkingSetSize,
                private=mem.PrivateUsage)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--exe', required=True, type=Path)
    parser.add_argument('--tag', required=True)
    parser.add_argument('--sample-a', required=True, type=Path)
    parser.add_argument('--sample-b', type=Path)
    parser.add_argument('--body-a', default=17, type=int)
    parser.add_argument('--out', default='build/task-tmp/memory-audit-20261114', type=Path)
    parser.add_argument('--dev', action='store_true',
                        help='bookshelf-baseline mode: .epub-development-sandbox'
                             ' marker, sample path as argv, no request.json')
    parser.add_argument('--idle-exit', type=float, default=0,
                        help='terminate this many seconds after the last'
                             ' [MEM-STAGE] marker (for never-exiting entries)')
    args = parser.parse_args()

    project = Path(__file__).resolve().parents[2]
    out_root = project / args.out
    root = out_root / args.tag
    root.mkdir(parents=True, exist_ok=True)
    marker_name = ('.epub-development-sandbox' if args.dev
                   else '.memory-audit-sandbox')
    (root / marker_name).write_text('memory audit sandbox only',
                                    encoding='utf-8')
    if not args.dev:
        (root / 'request.json').write_text(json.dumps(dict(
            sampleA=str(args.sample_a), sampleB=str(args.sample_b) if args.sample_b else None,
            bodyIndexA=args.body_a)), encoding='utf-8')

    env = os.environ.copy()
    for key, name in [('APPDATA', 'Roaming'), ('LOCALAPPDATA', 'Local')]:
        folder = root / name
        folder.mkdir(exist_ok=True)
        env[key] = str(folder)
    env['PATH'] = str(args.exe.parent) + os.pathsep + env['PATH']

    log_path = root / 'audit.log'
    started = datetime.datetime.now().astimezone().isoformat()
    start = time.perf_counter()
    history, stage_events = [], []
    log_offset = 0
    last_marker_t = None
    idle_terminated = False
    with log_path.open('wb') as log:
        cmd = [str(args.exe)] + ([str(args.sample_a)] if args.dev else [])
        proc = subprocess.Popen(cmd, cwd=root, env=env,
                                stdout=log, stderr=log)
        try:
            while proc.poll() is None:
                rec = sample(int(proc._handle))
                rec['t'] = round(time.perf_counter() - start, 3)
                history.append(rec)
                # Parse stage markers from the app stdout log (audit.log).
                try:
                    data = log_path.read_bytes()
                    if len(data) > log_offset:
                        text = data[log_offset:].decode('utf-8', 'ignore')
                        log_offset = len(data)
                        for line in text.splitlines():
                            if '[MEM-STAGE]' in line:
                                head, _, rest = line.partition('[MEM-STAGE]')
                                name = rest.split()[0]
                                rss = int(rest.split('rss=')[1].split()[0])
                                stage_events.append(dict(
                                    name=name, ts=head.strip('[] '),
                                    dartRss=rss,
                                    t=round(time.perf_counter() - start, 3)))
                                last_marker_t = rec['t']
                except (FileNotFoundError, OSError):
                    pass
                if args.idle_exit and last_marker_t is not None and \
                        rec['t'] - last_marker_t > args.idle_exit:
                    idle_terminated = True
                    proc.terminate()
                    break
                if rec['t'] > 600:
                    proc.terminate()
                    raise TimeoutError('audit exceeded 600s')
                time.sleep(0.1)
            last = sample(int(proc._handle)) if proc.returncode == 0 else None
        finally:
            if proc.poll() is None:
                proc.terminate()
                proc.wait()

    # Per-stage windows: [stage_i, stage_i+1)
    stages = []
    for i, ev in enumerate(stage_events):
        t0 = ev['t']
        t1 = stage_events[i + 1]['t'] if i + 1 < len(stage_events) else (
            history[-1]['t'] if history else t0)
        window = [h for h in history if t0 <= h['t'] < t1]
        if not window:
            window = [h for h in history if h['t'] <= t0]
        stages.append(dict(
            name=ev['name'], tStart=t0, tEnd=round(t1, 3),
            dartRss=ev['dartRss'],
            wsMin=min(h['ws'] for h in window),
            wsMax=max(h['ws'] for h in window),
            wsLast=window[-1]['ws'],
            privateMin=min(h['private'] for h in window),
            privateMax=max(h['private'] for h in window),
            privateLast=window[-1]['private']))

    result = dict(started=started, tag=args.tag, exitCode=proc.returncode,
                  sampleA=str(args.sample_a), sampleB=str(args.sample_b),
                  peak=dict(ws=max(h['ws'] for h in history),
                            peakWs=max(h['peakWs'] for h in history),
                            private=max(h['private'] for h in history)),
                  stages=stages,
                  history=[dict(t=h['t'], ws=h['ws'], private=h['private'],
                                peakWs=h['peakWs']) for h in history[::2]])
    out = root / 'memory-curve.json'
    out.write_text(json.dumps(result, ensure_ascii=False, indent=1),
                   encoding='utf-8')
    brief = {s['name']: dict(wsMax=s['wsMax'], privMax=s['privateMax'],
                             dart=s['dartRss']) for s in stages}
    print(json.dumps(dict(tag=args.tag, exit=proc.returncode,
                          peak=result['peak'], stages=brief),
                     ensure_ascii=True))
    if proc.returncode and not idle_terminated:
        err = root / 'error.txt'
        if err.exists():
            print(err.read_text(encoding='utf-8')[:800])
        raise RuntimeError('memory audit run failed')


if __name__ == '__main__':
    main()
