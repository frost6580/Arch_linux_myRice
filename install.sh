#!/usr/bin/env bash
# install.sh: save.sh で保存した rice を復元する。
#
# Usage: ./install.sh [options]
#   --dry-run       何をするか表示だけ（何も変更しない）
#   --yes, -y       確認なし
#   --no-pkgs       パッケージを入れない（ファイルだけ）
#   --no-sekaipop   SekaiPop 本体のインストールを飛ばす
#   -h, --help
#
# 既存のファイルは ~/.rice-backup-<日時>/ に退避してから置き換える。
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
DRY=0 YES=0 PKGS=1 SP=1
while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run) DRY=1 ;;
        --yes|-y) YES=1 ;;
        --no-pkgs) PKGS=0 ;;
        --no-sekaipop) SP=0 ;;
        -h|--help) sed -n '2,11p' "$0"; exit 0 ;;
        *) echo "unknown option: $1 (--help)" >&2; exit 2 ;;
    esac; shift
done
[ "$EUID" = 0 ] && { echo "root ではなく普通のユーザーで実行してください" >&2; exit 1; }
[ -d files ] || { echo "files/ がありません。先に ./save.sh を実行してください" >&2; exit 1; }

C=$'\e[38;5;213m' B=$'\e[1m' Z=$'\e[0m'
say() { printf '\n%s──%s %s%s%s\n' "$C" "$Z" "$B" "$*" "$Z"; }
run() { if [ "$DRY" = 1 ]; then echo "  [dry] $*"; else "$@"; fi; }
ask() { [ "$YES" = 1 ] || [ "$DRY" = 1 ] && return 0; read -rp "  $1 [Y/n] " a; [[ -z "$a" || "$a" =~ ^[Yy] ]]; }

# 1. パッケージ
if [ "$PKGS" = 1 ] && ask "パッケージを入れますか？"; then
    say "パッケージ (pacman)"
    mapfile -t repo < <(comm -23 <(sort -u pkglist.txt) <(pacman -Qq | sort -u))
    if [ ${#repo[@]} -gt 0 ]; then run sudo pacman -S --needed "${repo[@]}"; else echo "  全部入っています"; fi
    say "パッケージ (AUR)"
    mapfile -t aur < <(comm -23 <(sort -u pkglist-aur.txt) <(pacman -Qq | sort -u))
    if [ ${#aur[@]} -gt 0 ]; then
        if ! command -v yay >/dev/null; then
            run sudo pacman -S --needed git base-devel
            t=$(mktemp -d); run git clone https://aur.archlinux.org/yay-bin.git "$t/yay-bin"
            ( cd "$t/yay-bin" && run makepkg -si --noconfirm )
        fi
        run yay -S --needed "${aur[@]}"
    else echo "  全部入っています"; fi
fi

# 2. SekaiPop 本体（Hyprland 設定は下で自分のものを入れるので skip）
if [ "$SP" = 1 ] && ask "SekaiPop 本体をインストールしますか？"; then
    say "SekaiPop"
    f=(--yes --hypr skip); [ "$DRY" = 1 ] && f+=(--dry-run)
    if [ "$DRY" = 1 ]; then echo "  [dry] get.sh ${f[*]}"
    else bash <(curl -fsSL https://raw.githubusercontent.com/Blapples/SekaiPop/main/get.sh) "${f[@]}"; fi
fi

# 3. 設定ファイル
say "設定ファイル"
BK="$HOME/.rice-backup-$(date +%Y%m%d-%H%M%S)"
while IFS= read -r p; do
    [[ -z "$p" || "$p" == \#* ]] && continue
    [ -e "files/$p" ] || continue
    if [ -e "$HOME/$p" ]; then
        run mkdir -p "$BK/$(dirname "$p")"
        run mv "$HOME/$p" "$BK/$p"
    fi
    run mkdir -p "$HOME/$(dirname "$p")"
    run cp -a "files/$p" "$HOME/$p"
    if [ "$DRY" = 0 ]; then
        grep -rlI --null -F '@HOME@' "$HOME/$p" 2>/dev/null | xargs -0 -r sed -i "s|@HOME@|$HOME|g" || true
    fi
    echo "  ✓ $p"
done < paths.txt
[ -d "$BK" ] && echo "  元のファイルは $BK に退避しました"

# 4. 反映
say "反映"
if [ "$DRY" = 0 ] && command -v hyprctl >/dev/null && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
    hyprctl reload >/dev/null && echo "  Hyprland を再読み込みしました"
fi
echo "  完了。全部反映するにはログアウト→ログインしてください。"
