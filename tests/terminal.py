#!/usr/bin/env python3
"""Run a command as if ANSWER was typed at its terminal.

Usage: terminal.py ANSWER COMMAND...

INPUT=text puts text on the command's stdin instead of the terminal.
TERMINAL=no runs the command with no terminal and ANSWER on its stdin.
A command still running after 5 seconds is killed and the status is 124.
"""

import fcntl
import os
import pty
import select
import signal
import subprocess
import sys
import tempfile
import termios
import time

answer = sys.argv[1] + "\n"
text = os.environ.pop("INPUT", None)
terminal = os.environ.pop("TERMINAL", "yes") != "no"
if not terminal:
    text = answer

ours, theirs = pty.openpty()
os.write(ours, answer.encode())

stdin = theirs
if text is not None:
    stdin = tempfile.TemporaryFile()
    stdin.write(text.encode())
    stdin.seek(0)


def attach_terminal():
    if terminal:
        fcntl.ioctl(theirs, termios.TIOCSCTTY, 0)


process = subprocess.Popen(sys.argv[2:], stdin=stdin, start_new_session=True,
                           preexec_fn=attach_terminal)
deadline = time.monotonic() + 5
while process.poll() is None:
    if time.monotonic() > deadline:
        os.killpg(process.pid, signal.SIGKILL)
        sys.exit(124)
    # Drain the echoed answer, or macOS can block the command's exit.
    if select.select([ours], [], [], 0.02)[0]:
        os.read(ours, 1024)
sys.exit(process.returncode if process.returncode >= 0 else 1)
