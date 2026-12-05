import base64
import fcntl
import math
import struct
import sys
import termios

SIGNATURE = b"\x89PNG\r\n\x1a\n"
ESC = "\x1b"


def out(s):
    sys.stdout.write(s)
    sys.stdout.flush()


def fail(msg):
    out(msg + "\r\n")
    try:
        sys.stdin.readline()
    except Exception:
        pass
    sys.exit(1)


def main():
    if len(sys.argv) != 2:
        fail("usage: view.py <png-path>")
    path = sys.argv[1]
    try:
        with open(path, "rb") as f:
            data = f.read()
    except OSError as e:
        fail("cannot read %s: %s" % (path, e))
    if data[:8] != SIGNATURE or len(data) < 24:
        fail("not a PNG: %s" % path)
    w, h = struct.unpack(">II", data[16:24])
    if w == 0 or h == 0:
        fail("invalid PNG size: %s" % path)

    rows, cols, xpx, ypx = struct.unpack(
        "HHHH", fcntl.ioctl(1, termios.TIOCGWINSZ, b"\0" * 8)
    )
    if xpx == 0 or ypx == 0 or cols == 0 or rows == 0:
        cw, ch = 10.0, 20.0
    else:
        cw, ch = xpx / cols, ypx / rows

    fit_h = math.floor((rows - 2) * ch * w / h / cw)
    c = max(1, min(cols, fit_h, math.ceil(w / cw)))

    out(ESC + "[2J" + ESC + "[H")
    out("%s %dx%dpx" % (path, w, h))
    out(ESC + "[2;1H")

    b64 = base64.standard_b64encode(data).decode("ascii")
    chunks = [b64[i : i + 4096] for i in range(0, len(b64), 4096)] or [""]
    for i, chunk in enumerate(chunks):
        more = 1 if i < len(chunks) - 1 else 0
        if i == 0:
            ctrl = "a=T,f=100,q=2,C=1,c=%d,m=%d" % (c, more)
        else:
            ctrl = "m=%d" % more
        out("%s_G%s;%s%s\\" % (ESC, ctrl, chunk, ESC))

    out("%s[%d;1H" % (ESC, rows) + "Enter で閉じる")
    sys.stdin.readline()


main()
