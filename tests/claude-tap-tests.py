"""Run examples/claude-tap.py in a pseudo-terminal against a stand-in claude.

Usage: python3 tests/claude-tap-tests.py
"""
import os, pty, select, subprocess, sys, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TAP = os.path.join(ROOT, 'examples', 'claude-tap.py')

# The stand-in prints a link, split across two writes, then reports its input.
FAKE = r'''#!%s
import os, sys, time, tty
tty.setraw(0)
os.write(1, b'\x1b]8;id=1;https://exa')
time.sleep(0.02)
os.write(1, b'mple.com/a\x07text\x1b]8;;\x07 after\r\nREADY')
data = b''
while not data.endswith(b'q'):
    data += os.read(0, 100)
os.write(1, b'GOT ' + data.hex().encode() + b' END')
sys.exit(7)
''' % sys.executable

failures = 0

def check(name, condition, detail=b''):
    global failures
    failures += not condition
    print('PASS ' if condition else 'FAIL ', name, '' if condition else repr(detail))

with tempfile.TemporaryDirectory() as prefix:
    os.mkdir(os.path.join(prefix, 'bin'))
    fake = os.path.join(prefix, 'bin', 'claude')
    with open(fake, 'w') as out:
        out.write(FAKE)
    os.chmod(fake, 0o755)
    env = dict(os.environ, PREFIX=prefix)

    pid, fd = pty.fork()
    if pid == 0:
        os.execve(sys.executable, [sys.executable, TAP], env)
    output = b''

    def read_until(marker):
        global output
        end = time.time() + 10
        while marker not in output and time.time() < end:
            if select.select([fd], [], [], 0.1)[0]:
                try:
                    output += os.read(fd, 4096)
                except OSError:
                    break

    read_until(b'READY')
    # A tap (press and release), a drag, a wheel step, then a tap in two parts.
    os.write(fd, b'\x1b[<0;5;9M\x1b[<0;5;9m\x1b[<32;6;9M\x1b[<64;5;9M\x1b[<0;')
    time.sleep(0.01)
    os.write(fd, b'7;9Mq')
    read_until(b' END')
    status = os.waitpid(pid, 0)[1]

    got = bytes.fromhex(output.split(b'GOT ')[-1].split(b' END')[0].decode())
    check('a tap becomes Ctrl+click', got.startswith(b'\x1b[<16;5;9M\x1b[<16;5;9m'), got)
    check('drag and wheel are unchanged', b'\x1b[<32;6;9M\x1b[<64;5;9M' in got, got)
    check('a tap split across reads is converted', got.endswith(b'\x1b[<16;7;9Mq'), got)
    check('a link is underlined and coloured',
          b'mple.com/a\x07\x1b[4;96mtext\x1b]8;;\x07\x1b[24;39m after' in output, output)
    check('the exit status is passed on', os.waitstatus_to_exitcode(status) == 7, status)

    piped = subprocess.run([sys.executable, TAP], env=env, capture_output=True,
                           input=b'q', timeout=10)
    # Without a terminal the stand-in runs directly, and cannot enter raw mode.
    check('without a terminal claude runs unwrapped', b'termios' in piped.stderr, piped.stderr)

sys.exit(1 if failures else 0)
