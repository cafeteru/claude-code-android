# Agent instructions

Install scripts and guides for running Claude Code on Android (Termux, aarch64).

## Repository

- This project is maintained at `cafeteru/claude-code-android` (`origin`). Never push, or open pull requests or issues, anywhere else. When opening a pull request, name it: `gh pr create --repo cafeteru/claude-code-android --base main`.
- Keep the copyright and license notices in `LICENSE` and `native/LICENSE`. The license requires them.
- After a pull request is merged, delete its branch both locally and on the remote (`origin`), so that only `main` is left. Use `git branch -D` locally, because squash merges do not count as merged for git, and `git push origin --delete BRANCH` on the remote. Then run `git fetch --prune origin`.

## Where to edit

`install.sh` and `migrate.sh` are standalone scripts that carry copies of shared code. Edit the source, then run `bash scripts/embed.sh`.

| To change | Edit |
|---|---|
| Launcher (`$PREFIX/bin/claude`) | `native/wrapper.sh.in` |
| Shared installer and launcher functions | `native/runtime-functions.sh` |
| Questions, optional packages, endings | the `prompts` block in `install.sh` |
| Release download and verification | the `resolve-download-patch` block in `install.sh` |
| The program that opens links with one tap | `native/claude-tap.py` |
| C helpers | `native/*.c`, then rebuild (see `native/README.md`) |

- The closing message of `migrate.sh` is its own text: `embed.sh` does not rebuild it, so change it by hand when you change the one in `install.sh`.
- A function the launcher needs must also be listed in the `declare -f` line in `install.sh` and in `scripts/check-native-runtime.sh`.
- `native/execpath-shim.c` and `native/launcher-shim.c` are unchanged third-party files whose hashes are checked. Do not edit them.
- Scripts use LF line endings.

`main` only takes changes through a pull request, administrators included.

In `tests/wrapper-update-tests.sh`, add new scenarios before scenario 9, which leaves the native components changed.

## Rules for the code

- The installers never install anything optional without a typed answer, and never overwrite user settings without a backup.
- A downloaded release is used only after its signature (2.1.89 and later), checksum and startup check pass. Do not add a way around these.
- An inconclusive startup check is not a pass and not a crash.
- Claims in the docs need evidence from a real device. Say what was not tested on one.

## Checks

On the phone, run the checks for what you changed. The pull request runs all of them except `mutation-check.sh`, which is slow and runs only by hand: `gh workflow run mutation.yml --ref BRANCH`. Run it when you change the installers, the launcher or their tests: its cases match exact text, so an ordinary edit can leave one testing nothing.

```bash
shellcheck --shell=bash --severity=warning --exclude=SC2337 install.sh install-pinned.sh migrate.sh tests/*.sh scripts/*.sh examples/*.sh native/runtime-functions.sh
bash scripts/embed.sh && git diff --exit-code -- install.sh migrate.sh   # commit your own edits first
bash scripts/check-sync.sh
bash scripts/check-metadata.sh
bash scripts/check-native-runtime.sh
bash tests/release-signature-tests.sh
bash tests/wrapper-update-tests.sh
bash tests/installer-smoke-tests.sh
bash tests/installer-routing-tests.sh
bash tests/installer-prompt-tests.sh
bash tests/ssrf-guard-tests.sh
python3 tests/claude-tap-tests.py
bash tests/native-runtime-tests.sh   # ARM64 Linux or Termux
bash tests/mutation-check.sh         # ARM64 Linux or Termux
```

ShellCheck comes with the installer's developer tools, or `pkg install shellcheck`. `SC2337` is excluded because the newer ShellCheck in Termux reports it in existing code and the one on GitHub does not. The suites need `jq`, `gpg` and, for the SSRF guard, `node`. On Windows (Git Bash) some cases fail because symlinks and a Linux terminal are missing; compare with the same suite on an untouched copy before blaming a change.

## Style

- No em-dashes and no prose double-dashes (flags and code are exempt).
- Define terms a newcomer would not know.
- The launcher's update question is in Spanish on purpose, as in `copilot-termux`. The rest of the program and the docs are in English.
- Every version has its own `CHANGELOG.md` section saying what changed in it. A pull request with user-visible changes adds them under a dated heading for the new version (see Versions), leaving `[Unreleased]` empty above it.

## Versions

A pull request with user-visible changes raises the version: `VERSION`, the README badge, `docs/device-compatibility.md`, `CCA_VERSION` in the three scripts, and a dated heading in `CHANGELOG.md`. `scripts/check-metadata.sh` checks that they agree. Merging publishes the release (`.github/workflows/release.yml`), and installed launchers offer the update.
