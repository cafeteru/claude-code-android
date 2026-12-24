#!/data/data/com.termux/files/usr/bin/python
# claude-tap: runs claude and turns a tap (left click) into Ctrl+click,
# so that one tap opens a link even when it wraps over several lines.
# Links are also underlined and coloured.
# Setup and limits: docs/add-ons/tap-links.md
import fcntl, os, pty, re, select, signal, sys, termios, tty

CLICK = re.compile(rb'\x1b\[<0;(\d+;\d+[Mm])')
PARTIAL = re.compile(rb'\x1b\[<[\d;]*$')
# Hidden (OSC 8) link marker: a URL starts the link, an empty one ends it.
LINK = re.compile(rb'\x1b\]8;[^;\x07\x1b]*;([^\x07\x1b]*)(?:\x07|\x1b\\)')
LINK_PARTIAL = re.compile(rb'\x1b(?:\](?:8(?:;[^\x07\x1b]*\x1b?)?)?)?$')

def highlight(m):
    return m[0] + (b'\x1b[4;96m' if m[1] else b'\x1b[24;39m')

CLAUDE = os.environ.get('PREFIX', '/data/data/com.termux/files/usr') + '/bin/claude'

if not (os.isatty(0) and os.isatty(1)):
    os.execv(CLAUDE, ['claude'] + sys.argv[1:])

pid, fd = pty.fork()
if pid == 0:
    os.execv(CLAUDE, ['claude'] + sys.argv[1:])

def resize(*_):
    fcntl.ioctl(fd, termios.TIOCSWINSZ, fcntl.ioctl(0, termios.TIOCGWINSZ, b'\0' * 8))

def write_all(out, data):
    while data:
        data = data[os.write(out, data):]

resize()
signal.signal(signal.SIGWINCH, resize)
for sig in (signal.SIGTERM, signal.SIGHUP):
    signal.signal(sig, lambda s, _: os.kill(pid, s))
saved = termios.tcgetattr(0)
pending = b''
held = b''  # output ending in an unfinished link marker
try:
    tty.setraw(0)
    while True:
        ready = select.select([0, fd], [], [], 0.05 if pending else 0.5 if held else None)[0]
        if not ready:  # an unfinished sequence that never completed
            write_all(fd, pending)
            write_all(1, held)
            pending = held = b''
        if fd in ready:
            try:
                data = os.read(fd, 65536)
            except OSError:
                break
            if not data:
                break
            data = LINK.sub(highlight, held + data)
            cut = LINK_PARTIAL.search(data)
            held = data[cut.start():] if cut else b''
            write_all(1, data[:cut.start()] if cut else data)
        if 0 in ready:
            data = os.read(0, 4096)
            if not data:
                break
            data = CLICK.sub(lambda m: b'\x1b[<16;' + m[1], pending + data)
            cut = PARTIAL.search(data)
            pending = data[cut.start():] if cut else b''
            write_all(fd, data[:cut.start()] if cut else data)
finally:
    write_all(1, held)
    termios.tcsetattr(0, termios.TCSAFLUSH, saved)

status = os.waitpid(pid, 0)[1]
code = os.waitstatus_to_exitcode(status)
sys.exit(code if code >= 0 else 128 - code)
