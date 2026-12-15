"""Read test bytes from a new pseudoterminal without touching any EEG device."""
import argparse
import os
import pty
import select
import time
from pathlib import Path


def expected_bytes(protocol):
    codes = [10, 42, 11, 12, 42, 13, 14, 15]
    if protocol == 'Ghent':
        return ''.join(f'A{code:03d}' for code in codes).encode('ascii')
    if protocol == 'RobBinary57600':
        return b'\0' + b''.join(bytes([code, 0]) for code in codes)
    return bytes(codes)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('protocol', choices=['Nijmegen', 'Ghent', 'RobBinary57600'])
    parser.add_argument('output', type=Path, help='New directory for the MATLAB results')
    args = parser.parse_args()
    folder = args.output.resolve()
    folder.mkdir()
    master, slave = pty.openpty()
    try:
        port = os.ttyname(slave)
        path = str(folder).replace("'", "''")
        print(f"metalMarkerTest('{path}','{port}','{args.protocol}')", flush=True)
        received = bytearray()
        deadline = time.monotonic() + 90
        while not (folder / 'events.csv').exists():
            if time.monotonic() >= deadline:
                raise TimeoutError('Waiting for MATLAB. Inspect the MATLAB error or retry.')
            if select.select([master], [], [], .1)[0]:
                received.extend(os.read(master, 4096))
        while select.select([master], [], [], .2)[0]:
            received.extend(os.read(master, 4096))
        expected = expected_bytes(args.protocol)
        if received != expected:
            raise RuntimeError(f'Expected {list(expected)}, received {list(received)}')
        print(f'All bytes matched {list(received)}. Check the MATLAB assertions separately.')
    finally:
        os.close(slave)
        os.close(master)


if __name__ == '__main__':
    main()
