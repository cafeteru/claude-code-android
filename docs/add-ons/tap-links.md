# Open links with one tap

In Termux, a long link in Claude Code wraps onto a second line, and tapping it opens only part of the address. `claude-tap` is an optional small program that fixes this. It runs `claude` inside a pseudo-terminal (a stand-in terminal that sits between Claude Code and Termux) and:

- turns a tap into Ctrl+click, which is how Claude Code's fullscreen mode opens a link, with the whole address;
- underlines and colours links.

## Set it up

1. Install Python: `pkg install python`
2. From a copy of this repository, install the program:

   ```bash
   install -m 755 examples/claude-tap.py "$PREFIX/bin/claude-tap"
   ```

3. Tell Claude Code how to open a web address. Android can block the default opener. In `~/.claude/settings.json`, keep what you have and add this inside `"env"`:

   ```json
   "BROWSER": "/data/data/com.termux/files/usr/bin/termux-open-url"
   ```

4. Start it with `claude-tap`, then type `/tui fullscreen` if Claude Code is not already in fullscreen mode.
5. Optional: to use it whenever you type `claude`, add this line to `~/.bashrc` and open a new session:

   ```bash
   alias claude=claude-tap
   ```

If you turned on `terminal-onclick-url-open` in `~/.termux/termux.properties`, turn it off. Otherwise one tap may also open the cut-off address.

## Limits

- Every tap reaches Claude Code as Ctrl+click. Placing the cursor by tapping still worked; expanding output and selecting text were not tested.
- It needs fullscreen mode. In the default mode Termux handles taps itself.
- It relies on how Claude Code 2.1.357 handles clicks and marks links. A later release may change that.

## What was tested

On a CPH2307 phone with Android 15, Termux 0.119.0-beta.3 and Claude Code 2.1.357, in a simulated terminal on the phone: clicks on either line of a wrapped link passed the whole address to `BROWSER`. `python3 tests/claude-tap-tests.py` checks the program itself against a stand-in `claude`.

## Remove it

```bash
rm "$PREFIX/bin/claude-tap"
```

Also remove the `alias` line and the `BROWSER` setting if you added them.
