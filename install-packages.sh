#!/usr/bin/bash

cd "$(dirname "$0")"

# パッケージ更新
sudo pacman -Syu

# パッケージ一覧からインストール
sudo pacman -S --needed - < package/pacman.txt