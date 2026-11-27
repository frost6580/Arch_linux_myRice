#!/usr/bin/env bash
# save.sh: 今のデスクトップ設定を ./files とパッケージ一覧に取り込む。
#   ./save.sh        取り込み（前回の内容は上書き）
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
OUT=files
rm -rf "$OUT"; mkdir -p "$OUT"
while IFS= read -r p; do
    [[ -z "$p" || "$p" == \#* ]] && continue
    if [ -e "$HOME/$p" ]; then
        mkdir -p "$OUT/$(dirname "$p")"
        cp -a "$HOME/$p" "$OUT/$(dirname "$p")/"
        echo "  + $p"
    else
        echo "  - $p (見つからないのでスキップ)"
    fi
done < paths.txt
find "$OUT" -name "*.bak-*" -exec rm -rf {} +
# 個人的な中身（通知履歴）は保存しない
rm -f "$OUT/.local/state/sekaipop/notifications.json"
# ホームのパスを置き換え用の目印にする（別ユーザー名の環境でも復元できるように）
grep -rlI --null -F "$HOME" "$OUT" 2>/dev/null | xargs -0 -r sed -i "s|$HOME|@HOME@|g" || true
pacman -Qqen > pkglist.txt
pacman -Qqem > pkglist-aur.txt
echo "保存しました: $(find "$OUT" -type f | wc -l) ファイル, パッケージ $(wc -l < pkglist.txt) + AUR $(wc -l < pkglist-aur.txt)"
