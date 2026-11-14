"""Offline stage re-windowing for memory-audit runs (tool-only).

The in-run sampler parsed [MEM-STAGE] markers from a log that the harness
truncates mid-run (writeAsString('') before opening book A); Dart's
block-buffered stdout plus that truncation made several consecutive markers
parse at identical sampler times, so their windows collapsed and the
fallback ("whole history up to now") contaminated some per-stage maxima.

audit.log lines carry app-side ISO timestamps, so we re-map every marker to
sampler history time as (appTime - runStarted).totalSeconds() and rebuild the
per-stage windows honestly. startup_done was written before the truncation
and is unrecoverable from the log; everything before reader_open_A is treated
as the startup window.
"""
import json
import re
import sys
from datetime import datetime
from pathlib import Path

MARKER = re.compile(
    r'\[(\d{4}-\d{2}-\d{2}T[^\]]+)\] \[INFO\] \[Legado\] \[MEM-STAGE\] (\S+) rss=(\d+)'
)


def rewindow(run_dir: Path) -> dict:
    curve = json.loads((run_dir / 'memory-curve.json').read_text(encoding='utf-8'))
    started = datetime.fromisoformat(curve['started']).replace(tzinfo=None)
    history = curve['history']

    markers = []
    text = (run_dir / 'audit.log').read_bytes().decode('utf-8', 'ignore')
    for match in MARKER.finditer(text):
        app_time, name, rss = match.groups()
        delta = (datetime.fromisoformat(app_time) - started).total_seconds()
        markers.append(dict(name=name, t=round(delta, 3), dart=int(rss)))
    if not markers:
        raise RuntimeError(f'no markers found in {run_dir}')

    # Clock-skew anchor: the biggest single-sample WS drop in the history is
    # the build-commit cliff (worker hands over / buffers freed). Align its
    # history time with the app-side build_commit marker time.
    anchor_app = next(m for m in markers if m['name'] == 'build_commit_A')['t']
    drops = [(history[i - 1]['ws'] - history[i]['ws'], history[i]['t'])
             for i in range(1, len(history))]
    drop, drop_t = max(drops)
    skew = round(drop_t - anchor_app, 3)
    for marker in markers:
        marker['t'] = round(marker['t'] + skew, 3)

    # startup window: process start (~t=0.2, first sample) .. first recovered marker
    first = markers[0]
    startup_window = [h for h in history if h['t'] < first['t']]
    stages = [dict(name='startup(pre-reader_open)',
                   tStart=round(startup_window[0]['t'], 3) if startup_window else 0.0,
                   tEnd=first['t'], dart=None, samples=len(startup_window),
                   wsMin=min(h['ws'] for h in startup_window),
                   wsMax=max(h['ws'] for h in startup_window),
                   wsLast=startup_window[-1]['ws'],
                   privMin=min(h['private'] for h in startup_window),
                   privMax=max(h['private'] for h in startup_window),
                   privLast=startup_window[-1]['private'])]

    for i, marker in enumerate(markers):
        t0 = marker['t']
        t1 = markers[i + 1]['t'] if i + 1 < len(markers) else (
            history[-1]['t'] if history else t0)
        window = [h for h in history if t0 <= h['t'] < t1]
        if not window:
            window = [h for h in history if h['t'] <= t0][-1:]
        stages.append(dict(
            name=marker['name'], tStart=t0, tEnd=round(t1, 3), dart=marker['dart'],
            samples=len(window),
            wsMin=min(h['ws'] for h in window),
            wsMax=max(h['ws'] for h in window),
            wsLast=window[-1]['ws'],
            privMin=min(h['private'] for h in window),
            privMax=max(h['private'] for h in window),
            privLast=window[-1]['private']))

    # sanity: mapped time of reader_open_A should sit where WS ~ dart rss
    sanity = next(s for s in stages if s['name'] == 'reader_open_A')
    result = dict(tag=curve['tag'], peak=curve['peak'], stages=stages)
    out = run_dir / 'rewindow.json'
    out.write_text(json.dumps(result, ensure_ascii=False, indent=1),
                   encoding='utf-8')
    print(f"== {curve['tag']}  peak WS {curve['peak']['peakWs']/2**20:.0f} MiB /"
          f" Priv {curve['peak']['private']/2**20:.0f} MiB; skew {skew:+.3f}s"
          f" (cliff {drop/2**20:.0f} MiB @ {drop_t}s vs commit {anchor_app}s);"
          f" sanity reader_open_A window [{sanity['tStart']}-{sanity['tEnd']}s]"
          f" wsMax {sanity['wsMax']/2**20:.0f} MiB vs dart {sanity['dart']/2**20:.0f} MiB")
    for s in stages:
        dart = f"{s['dart']/2**20:7.0f}" if s['dart'] else '      -'
        print(f"  {s['name']:<22} [{s['tStart']:6.1f}-{s['tEnd']:6.1f}s]"
              f" n={s['samples']:<4} dart {dart} |"
              f" ws {s['wsMin']/2**20:4.0f}..{s['wsMax']/2**20:4.0f}"
              f" (last {s['wsLast']/2**20:4.0f}) |"
              f" priv {s['privMin']/2**20:4.0f}..{s['privMax']/2**20:4.0f}"
              f" (last {s['privLast']/2**20:4.0f}) MiB")
    return result


def main():
    root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path('.')
    for run_dir in sorted(root.glob('seq-r*')):
        rewindow(run_dir)


if __name__ == '__main__':
    main()
