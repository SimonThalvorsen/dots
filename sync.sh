#!/usr/bin/env bash
# Symlink every file in ./config into ~/.config and every file in ./bin into
# ~/.local/bin (per-file, so app state stays out of the repo).
# Existing real files are moved to ~/.config-backup/<timestamp>/ before linking.
#
#   ./sync.sh        link everything
#   ./sync.sh -n     dry run
set -euo pipefail

DOTS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP="$HOME/.config-backup/$(date +%Y%m%d-%H%M%S)"
DRY=0
[[ "${1:-}" == "-n" ]] && DRY=1

run() { if ((DRY)); then echo "  [dry] $*"; else "$@"; fi; }

linked=0 skipped=0 backed=0

# link_tree SRC DEST PREFIX: link every file under SRC to the same path under
# DEST; PREFIX keeps backups and log lines apart ("" for config, "bin/" for bin).
link_tree() {
    local src=$1 dest=$2 prefix=$3 file rel target
    [[ -d $src ]] || return 0
    while IFS= read -r -d '' file; do
        rel="${file#"$src"/}"
        target="$dest/$rel"

        if [[ -L "$target" && "$(readlink "$target")" == "$file" ]]; then
            skipped=$((skipped + 1))
            continue
        fi

        if [[ -e "$target" || -L "$target" ]]; then
            run mkdir -p "$BACKUP/$(dirname "$prefix$rel")"
            run mv "$target" "$BACKUP/$prefix$rel"
            echo "backup  $prefix$rel"
            backed=$((backed + 1))
        fi

        run mkdir -p "$(dirname "$target")"
        run ln -s "$file" "$target"
        echo "link    $prefix$rel"
        linked=$((linked + 1))
    done < <(find "$src" -type f -print0 | sort -z)
}

link_tree "$DOTS/config" "${XDG_CONFIG_HOME:-$HOME/.config}" ""
link_tree "$DOTS/bin" "$HOME/.local/bin" "bin/"

echo
echo "linked: $linked  up-to-date: $skipped  backed up: $backed"
((backed)) && echo "backups in: $BACKUP"
exit 0
