#!/usr/bin/env bash
set -euo pipefail

DRY_RUN=0
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_SCRIPT="$SCRIPT_DIR/tinyasr-dictate"
INSTALL_BIN="$HOME/.local/bin/tinyasr-dictate"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/tinyasr-dictate"
CONFIG_FILE="$CONFIG_DIR/config"

print_usage() {
    cat <<'EOF'
Usage: ./install.sh [--dry-run] [--help]

Installs tinyasr-dictate (offline voice typing powered by dkaraush/tinyasr)
on Arch/CachyOS, Ubuntu/Debian, or Fedora.

Options:
  --dry-run    Inspect system and print planned actions without changing anything
  -h, --help   Show this help
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run) DRY_RUN=1; shift ;;
        -h|--help) print_usage; exit 0 ;;
        *) printf 'Unknown option: %s\n' "$1" >&2; print_usage >&2; exit 2 ;;
    esac
done

run_cmd() {
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[dry-run] would run:'
        printf ' %q' "$@"
        printf '\n'
    else
        "$@"
    fi
}

confirm() {
    local prompt="$1"
    local default="${2:-y}"
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[dry-run] prompt skipped: %s\n' "$prompt"
        return 0
    fi
    local hint="[Y/n]"
    [[ "$default" == "n" ]] && hint="[y/N]"
    local reply
    read -r -p "$prompt $hint " reply || reply=""
    reply="${reply:-$default}"
    [[ "$reply" =~ ^[Yy]$ ]]
}

detect_distro_family() {
    local id="" id_like=""
    if [[ -r /etc/os-release ]]; then
        id="$(awk -F= '/^ID=/{gsub(/^"|"$/,"",$2); print tolower($2)}' /etc/os-release)"
        id_like="$(awk -F= '/^ID_LIKE=/{gsub(/^"|"$/,"",$2); print tolower($2)}' /etc/os-release)"
    fi
    case " $id $id_like " in
        *" arch "*|*" cachyos "*|*" endeavouros "*|*" manjaro "*|*" garuda "*)
            printf 'arch' ;;
        *" ubuntu "*|*" debian "*|*" pop "*|*" linuxmint "*|*" elementary "*|*" zorin "*)
            printf 'debian' ;;
        *" fedora "*|*" nobara "*)
            printf 'fedora' ;;
        *)
            if command -v pacman >/dev/null 2>&1; then printf 'arch'
            elif command -v apt-get >/dev/null 2>&1; then printf 'debian'
            elif command -v dnf >/dev/null 2>&1; then printf 'fedora'
            else printf 'unknown'
            fi
            ;;
    esac
}

detect_session() {
    if [[ "${XDG_SESSION_TYPE:-}" == "wayland" ]] || [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
        printf 'wayland'
    elif [[ "${XDG_SESSION_TYPE:-}" == "x11" ]] || [[ -n "${DISPLAY:-}" ]]; then
        printf 'x11'
    else
        printf 'unknown'
    fi
}

export PATH="$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin:${PATH:-}"

if [[ ! -f "$SRC_SCRIPT" ]]; then
    printf 'ERROR: %s not found\n' "$SRC_SCRIPT" >&2
    exit 1
fi

FAMILY="$(detect_distro_family)"
SESSION="$(detect_session)"
PRETTY="$(awk -F= '/^PRETTY_NAME=/{gsub(/^"|"$/,"",$2); print $2}' /etc/os-release 2>/dev/null || echo unknown)"

printf '=== tinyasr-dictate installer ===\n'
[[ "$DRY_RUN" -eq 1 ]] && printf 'Mode    : DRY RUN (no changes will be made)\n'
printf 'Distro  : %s (family: %s)\n' "$PRETTY" "$FAMILY"
printf 'Session : %s\n' "$SESSION"
printf '\n'

# 1. Determine missing system packages
PKGS=()
add_if_missing_cmd() {
    local cmd="$1" pkg="$2"
    if ! command -v "$cmd" >/dev/null 2>&1; then
        PKGS+=("$pkg")
    fi
}

case "$FAMILY" in
    arch)
        add_if_missing_cmd pw-record pipewire
        add_if_missing_cmd notify-send libnotify
        add_if_missing_cmd uv uv
        if [[ "$SESSION" == "wayland" ]]; then
            add_if_missing_cmd ydotool ydotool
            add_if_missing_cmd wl-copy wl-clipboard
        elif [[ "$SESSION" == "x11" ]]; then
            add_if_missing_cmd xdotool xdotool
            if ! command -v xclip >/dev/null 2>&1 && ! command -v xsel >/dev/null 2>&1; then
                PKGS+=("xclip")
            fi
        fi
        ;;
    debian)
        add_if_missing_cmd pw-record pipewire-bin
        add_if_missing_cmd notify-send libnotify-bin
        if [[ "$SESSION" == "wayland" ]]; then
            add_if_missing_cmd ydotool ydotool
            add_if_missing_cmd wl-copy wl-clipboard
        elif [[ "$SESSION" == "x11" ]]; then
            add_if_missing_cmd xdotool xdotool
            if ! command -v xclip >/dev/null 2>&1 && ! command -v xsel >/dev/null 2>&1; then
                PKGS+=("xclip")
            fi
        fi
        ;;
    fedora)
        add_if_missing_cmd pw-record pipewire-utils
        add_if_missing_cmd notify-send libnotify
        add_if_missing_cmd uv uv
        if [[ "$SESSION" == "wayland" ]]; then
            add_if_missing_cmd ydotool ydotool
            add_if_missing_cmd wl-copy wl-clipboard
        elif [[ "$SESSION" == "x11" ]]; then
            add_if_missing_cmd xdotool xdotool
            if ! command -v xclip >/dev/null 2>&1 && ! command -v xsel >/dev/null 2>&1; then
                PKGS+=("xclip")
            fi
        fi
        ;;
    *)
        printf 'WARN: unrecognized distro family. Please install manually:\n'
        printf '  pipewire (pw-record), libnotify (notify-send), uv,\n'
        printf '  and ydotool + wl-clipboard (Wayland) OR xdotool + xclip (X11).\n'
        ;;
esac

if [[ ${#PKGS[@]} -gt 0 ]]; then
    printf 'Missing system packages: %s\n' "${PKGS[*]}"
    if confirm "Install missing packages now?" "y"; then
        case "$FAMILY" in
            arch)   run_cmd sudo pacman -S --needed "${PKGS[@]}" ;;
            debian) run_cmd sudo apt-get update && run_cmd sudo apt-get install -y "${PKGS[@]}" ;;
            fedora) run_cmd sudo dnf install -y "${PKGS[@]}" ;;
        esac
    fi
else
    printf '[ok] All required system packages appear to be installed.\n'
fi

if [[ "$SESSION" == "unknown" ]]; then
    printf 'WARN: Could not detect Wayland vs X11. Install ydotool + wl-clipboard (Wayland) or xdotool + xclip (X11).\n'
fi

# 2. Check uv availability (never silently run curl | sh)
if ! command -v uv >/dev/null 2>&1; then
    printf '\n[miss] uv is not installed.\n'
    printf 'Older Ubuntu/Debian/Fedora releases may not ship uv in default repos.\n'
    printf 'Install uv from the official instructions:\n'
    printf '  https://docs.astral.sh/uv/getting-started/installation/\n'
    printf 'Or run (after reviewing):\n'
    printf '  curl -LsSf https://astral.sh/uv/install.sh | sh\n'
    if [[ "$DRY_RUN" -eq 0 ]]; then
        printf 'Re-run ./install.sh after installing uv.\n'
        exit 1
    fi
else
    printf '[ok] uv found: %s\n' "$(command -v uv)"
fi

# 3. Wayland /dev/uinput permissions & ydotool service
NEED_RELOGIN=0
if [[ "$SESSION" == "wayland" ]]; then
    printf '\n--- Wayland /dev/uinput & ydotool check ---\n'
    if [[ -e /dev/uinput ]]; then
        printf '%s\n' "$(ls -l /dev/uinput)"
        if command -v getfacl >/dev/null 2>&1; then
            getfacl -p /dev/uinput 2>/dev/null | sed 's/^/  /' || true
        fi
        if [[ -w /dev/uinput ]]; then
            printf '[ok] /dev/uinput is already writable by %s (no group change needed).\n' "$(id -un)"
        else
            printf '[warn] /dev/uinput is NOT writable by %s.\n' "$(id -un)"
            printf 'Security note: adding your user to the "input" group grants read/write access\n'
            printf 'to raw input devices (including keystrokes). Never chmod 0666 /dev/uinput.\n'
            if confirm "Add $USER to the input group (sudo usermod -aG input $USER)?" "n"; then
                run_cmd sudo usermod -aG input "$USER"
                NEED_RELOGIN=1
                printf 'IMPORTANT: log out and log back in before starting ydotool.service.\n'
            fi
        fi
    else
        printf '[warn] /dev/uinput does not exist (try: sudo modprobe uinput).\n'
    fi

    if command -v systemctl >/dev/null 2>&1; then
        HAS_USER_UNIT=0
        HAS_SYS_UNIT=0
        systemctl --user list-unit-files ydotool.service >/dev/null 2>&1 && HAS_USER_UNIT=1
        systemctl list-unit-files ydotool.service >/dev/null 2>&1 && HAS_SYS_UNIT=1
        if [[ "$HAS_USER_UNIT" -eq 1 ]]; then
            if systemctl --user is-active ydotool.service >/dev/null 2>&1; then
                printf '[ok] ydotool.service (user) is already active.\n'
            elif [[ "$NEED_RELOGIN" -eq 1 ]]; then
                printf 'After logging out and back in, run: systemctl --user enable --now ydotool\n'
            elif confirm "Enable and start user ydotool.service now?" "y"; then
                run_cmd systemctl --user enable --now ydotool
            fi
        elif [[ "$HAS_SYS_UNIT" -eq 1 ]]; then
            printf '[info] ydotool.service is packaged as a SYSTEM unit on this distro (not --user).\n'
            printf '       Check: systemctl status ydotool.service\n'
        else
            printf '[warn] No ydotool.service unit file found.\n'
            printf '       On older Ubuntu/Debian packages (ydotool 0.1.x), ydotoold may not include\n'
            printf '       a systemd unit; check "man ydotoold" or run ydotoold in your session startup.\n'
        fi
    fi

    if command -v ydotool >/dev/null 2>&1; then
        YHELP="$(ydotool key --help 2>&1 || true)"
        if [[ "$YHELP" != *"<keycode>:<pressed>"* && "$YHELP" != *"raw keycodes"* ]]; then
            printf '[warn] Detected older ydotool 0.1.x syntax. Direct typing is disabled on 0.1.x;\n'
            printf '       tinyasr-dictate will fall back to clipboard + "ydotool key ctrl+v".\n'
        fi
    fi
fi

# 4. Install tinyasr CLI via uv (prebuilt wheels, avoid Rust build)
printf '\n--- tinyasr CLI ---\n'
if command -v tinyasr >/dev/null 2>&1; then
    printf '[ok] tinyasr already installed: %s\n' "$(command -v tinyasr)"
else
    run_cmd uv tool install --python 3.12 --no-build tinyasr
fi

# 5. Model selection & offline warm-test
CHOSEN_MODEL="en-es-it-pt"
CHOSEN_LANG="en"
printf '\n--- tinyasr Model Setup ---\n'
if command -v tinyasr >/dev/null 2>&1; then
    printf 'Available models (from "tinyasr models"):\n'
    tinyasr models | sed 's/^/  /'
    printf '\nNote: there is no standalone "en" pack. English is inside:\n'
    printf '  en-es-it-pt (used with --language en), en-ru-uk, en-fa, en-km\n'
    printf 'Standalone packs include bn (Bengali), ar (Arabic), ja, ko, etc.\n'
    if [[ "$DRY_RUN" -eq 0 ]]; then
        read -r -p "Model ID [$CHOSEN_MODEL]: " INPUT_MODEL || INPUT_MODEL=""
        CHOSEN_MODEL="${INPUT_MODEL:-$CHOSEN_MODEL}"
        read -r -p "Language code (blank for auto/standalone pack) [$CHOSEN_LANG]: " INPUT_LANG || INPUT_LANG=""
        if [[ -n "$INPUT_MODEL" && "$INPUT_MODEL" != en-* && -z "$INPUT_LANG" ]]; then
            CHOSEN_LANG=""
        else
            CHOSEN_LANG="${INPUT_LANG:-$CHOSEN_LANG}"
        fi
        printf 'Warm-testing model "%s" (downloads it once so --offline works immediately)...\n' "$CHOSEN_MODEL"
        SILENT_WAV="$(mktemp /tmp/tinyasr-warm.XXXXXX.wav)"
        python3 - "$SILENT_WAV" <<'PY'
import sys, wave
with wave.open(sys.argv[1], "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(16000)
    w.writeframes(b"\x00\x00" * 16000)
PY
        WARM_CMD=(tinyasr transcribe --model "$CHOSEN_MODEL")
        [[ -n "$CHOSEN_LANG" ]] && WARM_CMD+=(--language "$CHOSEN_LANG")
        WARM_CMD+=("$SILENT_WAV")
        "${WARM_CMD[@]}" >/dev/null
        rm -f "$SILENT_WAV"
        printf '[ok] Model "%s" cached and ready for --offline use.\n' "$CHOSEN_MODEL"
    else
        printf '[dry-run] would prompt for model ID/language and warm-test with a 1s silent WAV.\n'
    fi
else
    printf '[dry-run] tinyasr not installed yet; would run "tinyasr models" and warm-test chosen model.\n'
fi

# 6. Install script & default config (do not overwrite existing files without asking)
printf '\n--- Installing tinyasr-dictate ---\n'
run_cmd mkdir -p "$(dirname "$INSTALL_BIN")"
if [[ -e "$INSTALL_BIN" ]]; then
    if confirm "$INSTALL_BIN already exists. Overwrite it?" "n"; then
        run_cmd install -m 0755 "$SRC_SCRIPT" "$INSTALL_BIN"
    else
        printf 'Skipped overwriting %s\n' "$INSTALL_BIN"
    fi
else
    run_cmd install -m 0755 "$SRC_SCRIPT" "$INSTALL_BIN"
fi

if [[ ! -f "$CONFIG_FILE" ]]; then
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[dry-run] would write %s (MODEL=%s, LANGUAGE=%s, OUTPUT_MODE=auto)\n' \
            "$CONFIG_FILE" "$CHOSEN_MODEL" "$CHOSEN_LANG"
    else
        mkdir -p "$CONFIG_DIR"
        cat >"$CONFIG_FILE" <<EOF
MODEL=$CHOSEN_MODEL
LANGUAGE=$CHOSEN_LANG
OUTPUT_MODE=auto
EOF
        printf '[ok] Wrote %s\n' "$CONFIG_FILE"
    fi
else
    printf '[ok] Keeping existing config: %s\n' "$CONFIG_FILE"
fi

# 7. PATH check & shell hints
printf '\n--- PATH Check ---\n'
if [[ ":$PATH:" == *":$HOME/.local/bin:"* ]]; then
    printf '[ok] %s is already on PATH.\n' "$HOME/.local/bin"
else
    printf '[warn] %s is NOT on PATH. Add it using:\n' "$HOME/.local/bin"
    printf '  bash: echo '\''export PATH="$HOME/.local/bin:$PATH"'\'' >> ~/.bashrc\n'
    printf '  zsh : echo '\''export PATH="$HOME/.local/bin:$PATH"'\'' >> ~/.zshrc\n'
    printf '  fish: fish_add_path ~/.local/bin\n'
fi

# 8. Manual hotkey setup instructions
cat <<EOF

--- Next Step: Bind a Global Hotkey ---
Use the full path: $INSTALL_BIN

KDE Plasma:
  System Settings -> Keyboard -> Shortcuts -> Add New -> Command or Script
  Command: $INSTALL_BIN   (or e.g. $INSTALL_BIN bn for Bengali)
  Shortcut: Ctrl+Space (or any free combo)

GNOME (Ubuntu / Fedora):
  Settings -> Keyboard -> Keyboard Shortcuts -> View and Customize Shortcuts
  -> Custom Shortcuts -> Add Shortcut
  Command: $INSTALL_BIN
  Shortcut: Ctrl+Space (or any free combo)

Hyprland (~/.config/hypr/hyprland.conf):
  bind = CTRL, space, exec, $INSTALL_BIN

Sway (~/.config/sway/config):
  bindsym Control+space exec $INSTALL_BIN

Tips:
  - In terminals (Konsole, GNOME Terminal, etc.), paste is Ctrl+Shift+V.
    In OUTPUT_MODE=auto, ASCII text is typed directly (works in terminals too),
    while non-ASCII text (e.g. Bengali) uses clipboard + Ctrl+V.
  - Run "$INSTALL_BIN --diagnose" anytime to check your setup.
EOF
