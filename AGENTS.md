# Agent instructions

Install scripts and guides for running Claude Code on Android (Termux, aarch64).

## Repository

- This project is maintained at `cafeteru/claude-code-android` (`origin`). Never push, or open pull requests or issues, anywhere else. When opening a pull request, name it: `gh pr create --repo cafeteru/claude-code-android --base main`.
- Keep the copyright and license notices in `LICENSE` and `native/LICENSE`. The license requires them.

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

- A function the launcher needs must also be listed in the `declare -f` line in `install.sh` and in `scripts/check-native-runtime.sh`.
- `native/execpath-shim.c` and `native/launcher-shim.c` are unchanged third-party files whose hashes are checked. Do not edit them.
- Scripts use LF line endings.

## Rules for the code

- The installers never install anything optional without a typed answer, and never overwrite user settings without a backup.
- A downloaded release is used only after its signature (2.1.89 and later), checksum and startup check pass. Do not add a way around these.
- An inconclusive startup check is not a pass and not a crash.
- Claims in the docs need evidence from a real device. Say what was not tested on one.

## Checks

```bash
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

The suites need `jq`, `gpg` and, for the SSRF guard, `node`. On Windows (Git Bash) some cases fail because symlinks and a Linux terminal are missing; compare with the same suite on an untouched copy before blaming a change.

## Style

- No em-dashes and no prose double-dashes (flags and code are exempt).
- Define terms a newcomer would not know.
- Every version has its own `CHANGELOG.md` section saying what changed in it. A pull request with user-visible changes adds them under a dated heading for the new version (see Versions), leaving `[Unreleased]` empty above it.

## Versions

A pull request with user-visible changes raises the version: `VERSION`, the README badge, `docs/device-compatibility.md`, `CCA_VERSION` in the three scripts, and a dated heading in `CHANGELOG.md`. `scripts/check-metadata.sh` checks that they agree. Merging publishes the release (`.github/workflows/release.yml`), and installed launchers offer the update.
