# Open links with one tap

In Termux, a long link in Claude Code wraps onto a second line, and tapping it opens only part of the address. `claude-tap` is a small program that fixes this, and `install.sh` and `migrate.sh` set it up. It runs `claude` inside a pseudo-terminal (a stand-in terminal that sits between Claude Code and Termux) and:

- turns a tap into Ctrl+click, which is how Claude Code's fullscreen mode opens a link, with the whole address;
- underlines and colours links.

## What the installer changes

- Installs `$PREFIX/bin/claude-tap`, and Python if it is missing.
- Adds `alias claude=claude-tap` to `~/.bashrc`, unless it already has a `claude` alias. Type `command claude` to skip it once.
- Sets `BROWSER` to `termux-open-url` inside `"env"` in `~/.claude/settings.json`, unless you already set one. Android can block the default opener.

Open a new Termux session afterwards. If Claude Code is not in fullscreen mode, type `/tui fullscreen`.

If you turned on `terminal-onclick-url-open` in `~/.termux/termux.properties`, turn it off. Otherwise one tap may also open the cut-off address.

`install-pinned.sh` does not set this up.

## Limits

- Every tap reaches Claude Code as Ctrl+click. Placing the cursor by tapping still worked; expanding output and selecting text were not tested.
- It needs fullscreen mode. In the default mode Termux handles taps itself.
- It relies on how Claude Code 2.1.357 handles clicks and marks links. A later release may change that.

## What was tested

On a CPH2307 phone with Android 15, Termux 0.119.0-beta.3 and Claude Code 2.1.357, in a simulated terminal on the phone: clicks on either line of a wrapped link passed the whole address to `BROWSER`. `python3 tests/claude-tap-tests.py` checks the program itself against a stand-in `claude`.

The installer changes around the program were checked with stubbed package tools, not by running the installer on a phone.

## Remove it

```bash
rm "$PREFIX/bin/claude-tap"
```

Also remove the `alias` line from `~/.bashrc` and `BROWSER` from `~/.claude/settings.json`. Running an installer again puts them back.
