# my-rice

Arch + Hyprland + SekaiPop (Neon テーマ) の自分用 rice。

```bash
./save.sh                 # 今の設定を files/ に取り込む（いじったら毎回）
./install.sh              # 復元（パッケージ → SekaiPop → 設定ファイル）
./install.sh --dry-run    # 何をするか見るだけ
./install.sh --no-pkgs --no-sekaipop   # 設定ファイルだけ戻す
```

対象のフォルダは `paths.txt` で決まる。既存のファイルは `~/.rice-backup-<日時>/` に退避されてから置き換わる。
