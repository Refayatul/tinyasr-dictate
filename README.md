# tinyasr-dictate

Minimal, CPU-only, offline toggle voice typing for Linux powered by [`dkaraush/tinyasr`](https://github.com/dkaraush/tinyasr) and PipeWire (`pw-record`). No Electron, Tauri, .NET, or Rust build required.

Press one hotkey to start recording, press it again to stop, transcribe offline in ~1–4 seconds on CPU, and insert text directly at the cursor.

> **License status:** Source-available and free for noncommercial use under the [PolyForm Noncommercial License 1.0.0](LICENSE) (not OSI open-source). That license covers **only** this repository's scripts, installer, and documentation. Upstream [`dkaraush/tinyasr`](https://github.com/dkaraush/tinyasr) remains **Apache-2.0** and [Silero VAD](https://github.com/snakers4/silero-vad) remains **MIT**.

> **Browser-only alternative:** Just want offline voice typing inside your browser with zero system setup (Linux, Windows, macOS)? Try [HushType — Offline Voice Typing](https://addons.mozilla.org/en-US/firefox/addon/hushtype/) for Firefox, also powered by `tinyasr`.

## Support Matrix

| Distro / Session | Status | Backend |
| --- | --- | --- |
| **Arch / CachyOS (Wayland, KDE Plasma)** | **Live-tested** | `pw-record` + `ydotool` (`1.0.x`) + `wl-copy` |
| Ubuntu / Debian / Pop!_OS / Mint (Wayland) | Implemented, not yet live-tested | `pw-record` + `ydotool` + `wl-copy` |
| Fedora (Wayland) | Implemented, not yet live-tested | `pw-record` + `ydotool` + `wl-copy` |
| Any of the above (X11) | Implemented, not yet live-tested | `pw-record` + `xdotool` + `xclip`/`xsel` |

## Quick Start

```bash
git clone https://github.com/Refayatul/tinyasr-dictate.git
cd tinyasr-dictate
./install.sh --dry-run   # preview what will happen
./install.sh             # interactive install
```

Check your setup anytime without recording:

```bash
tinyasr-dictate --diagnose
```

## How It Works

1. First keypress starts `pw-record --rate 16000 --channels 1` and shows a `Listening...` notification (if `notify-send` is available).
2. Second keypress stops `pw-record` cleanly via `SIGINT` (with a 2s polling loop — never `wait "$PID"`), guards against overlapping double-taps via `flock`, and runs `tinyasr transcribe --offline` on a temp copy.
3. With default `OUTPUT_MODE=auto`:
   - **ASCII text** is typed directly (`ydotool type` on Wayland `1.0.x`, `xdotool type` on X11) — works in terminals and avoids transient systemd `KillMode=control-group` clipboard races on KDE Wayland. Falls back to clipboard on failure.
   - **Non-ASCII text** (e.g., Bengali `bn`) is copied to clipboard (`wl-copy` / `xclip` / `xsel`) and pasted with `Ctrl+V` after `0.1s` so Unicode characters are never dropped.

## Configuration & Multi-Language Hotkeys

Default config lives at `~/.config/tinyasr-dictate/config`:

```ini
MODEL=en-es-it-pt
LANGUAGE=en
OUTPUT_MODE=auto
# Optional overrides:
# KEY_DELAY=2
# KEY_HOLD=2
# PASTE_DELAY=0.1
# LOG_FILE=$HOME/.cache/tinyasr-dictate.log
```

Bind multiple hotkeys without editing the script by passing `[MODEL] [LANG]`:

- **English (`Ctrl+Space`):** `/home/<user>/.local/bin/tinyasr-dictate en-es-it-pt en`
- **Bengali (`Ctrl+Alt+Space`):** `/home/<user>/.local/bin/tinyasr-dictate bn`

*(The English toggle path matches the live-tested Arch/CachyOS Wayland setup; the Bengali toggle uses the same script path with automatic clipboard `paste` for non-ASCII output, though live `bn` dictation has not been tested on-device yet. `tinyasr` has no standalone `en` pack — run `tinyasr models` to see exact IDs; English is bundled in `en-es-it-pt`, `en-ru-uk`, `en-fa`, and `en-km`. Pre-download any extra model once without `--offline` before relying on offline dictation.)*

### Hotkey Setup

- **KDE Plasma:** System Settings → Keyboard → Shortcuts → Add New → Command or Script → full path to `~/.local/bin/tinyasr-dictate`.
- **GNOME (Ubuntu / Fedora):** Settings → Keyboard → Keyboard Shortcuts → View and Customize Shortcuts → Custom Shortcuts → Add Shortcut.
- **Hyprland:** `bind = CTRL, space, exec, ~/.local/bin/tinyasr-dictate`
- **Sway:** `bindsym Control+space exec ~/.local/bin/tinyasr-dictate`

## Troubleshooting

- **Accuracy is poor or `"No speech detected."`:** check for mic clipping or 50/60 Hz mains hum. On a live CachyOS Realtek ALC3227 laptop test, lowering PipeWire source volume from `0.40` to `0.25` cut hum ~30× and dropped WER from `22.2%` to `11.1%` (and ~`2%` on clean read speech).
- **`ydotool` `1.0.x` vs `0.1.x`:** Arch/CachyOS ships `1.0.x` (raw keycodes `29:1 47:1 47:0 29:0` and `ydotool type --file -`). Older Ubuntu/Debian repos may ship `0.1.x` without a systemd unit; `tinyasr-dictate` detects this via `ydotool key --help` and falls back to clipboard + `ydotool key ctrl+v`.
- **Pasting in terminals:** terminals use `Ctrl+Shift+V`. In `OUTPUT_MODE=auto`, ASCII text is typed directly so terminals work out of the box; for non-ASCII paste mode, the text is already on your clipboard.
- **Errors & logs:** check `${XDG_CACHE_HOME:-$HOME/.cache}/tinyasr-dictate.log` and run `tinyasr-dictate --diagnose`.
- **`uv` missing on older Ubuntu/Debian:** install from [docs.astral.sh/uv/getting-started/installation](https://docs.astral.sh/uv/getting-started/installation/).

## Security Note

On Wayland, `ydotool` needs write access to `/dev/uinput`. Check `getfacl /dev/uinput` first — many modern distros already grant a per-user ACL (`user:<you>:rw-`) with no group changes required.

Only if `/dev/uinput` is **not** writable should you run `sudo usermod -aG input "$USER"` (and log out/in). Be aware that membership in the `input` group grants read/write access to raw input devices (including keystrokes). **Never** run `chmod 0666 /dev/uinput`.

## Uninstall

```bash
./uninstall.sh --dry-run
./uninstall.sh
```

Prompts before removing `~/.config/tinyasr-dictate`, logs, the `tinyasr` CLI, or `~/.cache/tinyasr`.

## Credits & Attribution

- Speech recognition engine & models: [`dkaraush/tinyasr`](https://github.com/dkaraush/tinyasr) / [`TelegramMessenger/TinyASR`](https://huggingface.co/TelegramMessenger/TinyASR) (**Apache-2.0**)
- Voice activity detection: [Silero VAD](https://github.com/snakers4/silero-vad) (**MIT**)

## License

Copyright (c) 2026 Refayatul. Licensed under the [PolyForm Noncommercial License 1.0.0](LICENSE). Commercial use (including paid products and company/business use) requires separate written permission from the author.
