"""Dart-heap probe for the profile-mode memory-audit run (tool-only).

Launches the profile exe in an isolated sandbox, waits for the VM service
URI on stdout, connects with a minimal stdlib WebSocket client, and polls
getMemoryUsage (heapUsage / heapCapacity / externalUsage) every 500 ms.
Writes heap-curve.json aligned to the sampler wall clock.

Profile mode keeps the VM service available in AOT, which Release cannot do;
numbers are labeled profile-mode evidence, not Release.
"""
import argparse
import base64
import json
import os
import socket
import struct
from datetime import datetime
from pathlib import Path
import subprocess
import time


def _find_vm_service_uri(text):
    for line in text.splitlines():
        if 'vm service' in line.lower() and 'http://' in line:
            url = line[line.index('http://'):].strip().rstrip('"')
            return url
    return None


def _ws_connect(host, port, path):
    sock = socket.create_connection((host, port), timeout=10)
    key = base64.b64encode(os.urandom(16)).decode()
    request = (f'GET {path}/ws HTTP/1.1\r\nHost: {host}:{port}\r\n'
               f'Upgrade: websocket\r\n'
               f'Connection: Upgrade\r\nSec-WebSocket-Key: {key}\r\n'
               f'Sec-WebSocket-Version: 13\r\n\r\n')
    sock.sendall(request.encode())
    response = b''
    while b'\r\n\r\n' not in response:
        chunk = sock.recv(4096)
        if not chunk:
            raise ConnectionError('handshake failed')
        response += chunk
    head = response.split(b'\r\n\r\n', 1)[0].decode('latin-1')
    if ' 101 ' not in head.split('\r\n')[0]:
        raise ConnectionError(f'handshake rejected: {head.splitlines()[0]}')
    leftover = response.split(b'\r\n\r\n', 1)[1]
    return sock, leftover


class _Ws:
    def __init__(self, sock, leftover=b''):
        self.sock = sock
        self.buf = leftover + b'\x00' * 0
        self.fragments = b''

    def send_text(self, text):
        payload = text.encode()
        mask = os.urandom(4)
        header = bytearray([0x81])
        length = len(payload)
        if length < 126:
            header.append(0x80 | length)
        elif length < 65536:
            header.append(0x80 | 126)
            header += struct.pack('>H', length)
        else:
            header.append(0x80 | 127)
            header += struct.pack('>Q', length)
        header += mask
        masked = bytes(b ^ mask[i % 4] for i, b in enumerate(payload))
        self.sock.sendall(bytes(header) + masked)

    def _recv_frame(self):
        # Returns (opcode, fin, payload) or None on EOF.
        while len(self.buf) < 2:
            chunk = self.sock.recv(65536)
            if not chunk:
                return None
            self.buf += chunk
        b0, b1 = self.buf[0], self.buf[1]
        opcode = b0 & 0x0F
        fin = bool(b0 & 0x80)
        length = b1 & 0x7F
        offset = 2
        if length == 126:
            while len(self.buf) < offset + 2:
                self.buf += self.sock.recv(65536)
            length = struct.unpack('>H', self.buf[offset:offset + 2])[0]
            offset += 2
        elif length == 127:
            while len(self.buf) < offset + 8:
                self.buf += self.sock.recv(65536)
            length = struct.unpack('>Q', self.buf[offset:offset + 8])[0]
            offset += 8
        while len(self.buf) < offset + length:
            self.buf += self.sock.recv(65536)
        payload = self.buf[offset:offset + length]
        self.buf = self.buf[offset + length:]
        return opcode, fin, payload

    def _send_pong(self, payload):
        mask = os.urandom(4)
        self.sock.sendall(bytes([0x8A, 0x80 | len(payload)]) + mask +
                          bytes(b ^ mask[i % 4] for i, b in enumerate(payload)))

    def recv_message(self, timeout=2.0):
        self.sock.settimeout(timeout)
        try:
            while True:
                frame = self._recv_frame()
                if frame is None:
                    return None
                opcode, fin, payload = frame
                if opcode == 9:  # ping -> pong
                    self._send_pong(payload)
                    continue
                if opcode == 8:  # close
                    return None
                if opcode in (1, 2, 0):
                    self.fragments += payload
                    if fin:
                        result, self.fragments = self.fragments, b''
                        return result
                    continue
                # other control frames ignored
        except (TimeoutError, socket.timeout, ConnectionError):
            return None


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--exe', required=True, type=Path)
    parser.add_argument('--tag', required=True)
    parser.add_argument('--sample-a', required=True, type=Path)
    parser.add_argument('--body-a', default=17, type=int)
    parser.add_argument('--max-seconds', default=240, type=float)
    args = parser.parse_args()

    project = Path(__file__).resolve().parents[2]
    root = project / 'build/task-tmp/memory-audit-20261114' / args.tag
    root.mkdir(parents=True, exist_ok=True)
    (root / '.memory-audit-sandbox').write_text('memory audit sandbox only',
                                                encoding='utf-8')
    (root / 'request.json').write_text(json.dumps(dict(
        sampleA=str(args.sample_a), sampleB=None,
        bodyIndexA=args.body_a)), encoding='utf-8')
    env = os.environ.copy()
    for key, name in [('APPDATA', 'Roaming'), ('LOCALAPPDATA', 'Local')]:
        folder = root / name
        folder.mkdir(exist_ok=True)
        env[key] = str(folder)
    env['PATH'] = str(args.exe.parent) + os.pathsep + env['PATH']

    log_path = root / 'audit.log'
    samples = []
    started = datetime.now()
    start = time.perf_counter()
    with log_path.open('wb') as log:
        proc = subprocess.Popen([str(args.exe), '--observe'], cwd=root, env=env,
                                stdout=log, stderr=log)
        uri = None
        sock = None
        ws = None
        vm_round = 0
        last_vm_sent = 0.0
        try:
            while proc.poll() is None and time.perf_counter() - start < args.max_seconds:
                if uri is None:
                    try:
                        uri = _find_vm_service_uri(
                            log_path.read_bytes().decode('utf-8', 'ignore'))
                    except (FileNotFoundError, OSError):
                        pass
                    if uri is not None:
                        authority, path = uri.split('//', 1)[1].split('/', 1)
                        host, port = authority.split(':')
                        sock, leftover = _ws_connect(host, int(port),
                                                     '/' + path.rstrip('/'))
                        # The Dart VM service resets frames sent before it
                        # finished the internal upgrade; let it settle.
                        time.sleep(0.4)
                        ws = _Ws(sock, leftover)
                        ws.send_text(json.dumps(
                            {'jsonrpc': '2.0', 'id': 'vm0', 'method': 'getVM',
                             'params': {}}))
                        last_vm_sent = time.perf_counter()
                    time.sleep(0.1)
                    continue
                message = ws.recv_message(timeout=0.3)
                if message:
                    data = json.loads(message)
                    rid = data.get('id')
                    # 每 0.5s 轮询一次 getVM，自动跟随新 spawn 的 isolate
                    #（worker 等）；对其返回的全部 isolate 逐个采样
                    # getMemoryUsage，样本带 isolateId——主/worker 分列。
                    if isinstance(rid, str) and rid.startswith('vm'):
                        for ref in data['result']['isolates']:
                            ws.send_text(json.dumps(
                                {'jsonrpc': '2.0',
                                 'id': f'm{vm_round}:{ref["id"]}',
                                 'method': 'getMemoryUsage',
                                 'params': {'isolateId': ref['id']}}))
                    elif isinstance(rid, str) and rid.startswith('m'):
                        isolate_id = rid.split(':', 1)[1]
                        r = data['result']
                        samples.append(dict(
                            t=round(time.perf_counter() - start, 3),
                            iso=datetime.now().isoformat(timespec='milliseconds'),
                            isolateId=isolate_id,
                            heap=r.get('heapUsage'), capacity=r.get('heapCapacity'),
                            external=r.get('externalUsage')))
                if ws is not None and time.perf_counter() - last_vm_sent > 0.5:
                    vm_round += 1
                    last_vm_sent = time.perf_counter()
                    ws.send_text(json.dumps(
                        {'jsonrpc': '2.0', 'id': f'vm{vm_round}',
                         'method': 'getVM', 'params': {}}))
        except (ConnectionError, OSError):
            # VM 服务中途断连（应用退出前偶发）：保留已采样本照常落盘。
            pass
        finally:
            if proc.poll() is None:
                proc.terminate()
                proc.wait()

    out = dict(started=started.isoformat(), tag=args.tag,
               vmService=uri, exitCode=proc.returncode, samples=samples)
    (root / 'heap-curve.json').write_text(json.dumps(out, ensure_ascii=False,
                                                     indent=1), encoding='utf-8')
    peak_heap = max((s['heap'] or 0) for s in samples) if samples else 0
    peak_ext = max((s['external'] or 0) for s in samples) if samples else 0
    print(json.dumps(dict(tag=args.tag, exit=proc.returncode,
                          vmService=bool(uri), samples=len(samples),
                          peakHeapMiB=round(peak_heap / 2**20, 1),
                          peakExternalMiB=round(peak_ext / 2**20, 1))))
    if not uri or not samples:
        raise RuntimeError('heap probe got no VM service data')


if __name__ == '__main__':
    main()
