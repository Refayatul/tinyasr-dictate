#!/usr/bin/env bash
set -euo pipefail

DRY_RUN=0
INSTALL_BIN="$HOME/.local/bin/tinyasr-dictate"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/tinyasr-dictate"
LOG_FILE="${XDG_CACHE_HOME:-$HOME/.cache}/tinyasr-dictate.log"
MODEL_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/tinyasr"
RUNTIME_DIR="${XDG_RUNTIME_DIR:-/tmp}"

print_usage() {
    cat <<'EOF'
Usage: ./uninstall.sh [--dry-run] [--help]

Removes ~/.local/bin/tinyasr-dictate and optionally prompts to remove
configuration, logs, the tinyasr CLI, and cached models.
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run) DRY_RUN=1; shift ;;
        -h|--help) print_usage; exit 0 ;;
        *) printf 'Unknown option: %s\n' "$1" >&2; print_usage >&2; exit 2 ;;
    esac
done

run_rm() {
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[dry-run] would run:'
        printf ' %q' rm "$@"
        printf '\n'
    else
        rm "$@"
    fi
}

confirm() {
    local prompt="$1"
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[dry-run] would prompt: %s [y/N]\n' "$prompt"
        return 1
    fi
    local reply
    read -r -p "$prompt [y/N] " reply || reply=""
    [[ "$reply" =~ ^[Yy]$ ]]
}

if [[ -e "$INSTALL_BIN" ]]; then
    run_rm -f "$INSTALL_BIN"
    [[ "$DRY_RUN" -eq 0 ]] && printf 'Removed %s\n' "$INSTALL_BIN"
else
    printf 'Not found: %s\n' "$INSTALL_BIN"
fi

run_rm -f "$RUNTIME_DIR/tinyasr-dictate.pid" "$RUNTIME_DIR/tinyasr-dictate.wav" "$RUNTIME_DIR/tinyasr-dictate.lock" \
          /tmp/tinyasr-dictate.pid /tmp/tinyasr-dictate.wav /tmp/tinyasr-dictate.lock

if [[ -d "$CONFIG_DIR" ]] && confirm "Remove config directory $CONFIG_DIR?"; then
    run_rm -rf "$CONFIG_DIR"
fi

if [[ -f "$LOG_FILE" ]] && confirm "Remove log file $LOG_FILE?"; then
    run_rm -f "$LOG_FILE"
fi

if command -v uv >/dev/null 2>&1 && uv tool list 2>/dev/null | grep -q '^tinyasr '; then
    if confirm "Uninstall tinyasr CLI via 'uv tool uninstall tinyasr'?"; then
        if [[ "$DRY_RUN" -eq 1 ]]; then
            printf '[dry-run] would run: uv tool uninstall tinyasr\n'
        else
            uv tool uninstall tinyasr
        fi
    fi
fi

if [[ -d "$MODEL_CACHE" ]] && confirm "Remove cached tinyasr models at $MODEL_CACHE?"; then
    run_rm -rf "$MODEL_CACHE"
fi

printf '\nRemember to remove any manual hotkey binding (e.g. in KDE/GNOME Settings, Hyprland, or Sway).\n'
printf 'If you added a KDE launcher file, remove ~/.local/share/applications/tinyasr-dictate.desktop as well.\n'
