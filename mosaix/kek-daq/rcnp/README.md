# RCNP 実機06・再生06

[実機の手順](../manuals/live_stfb_tfb_rcnp.md) ／ [再生の手順](../manuals/mosaix_stfb_tfb_rcnp.md)

GitHub には設定と配布物を作るためのソースを収録。Apptainer イメージ、プラグインのバイナリ、測定データは含まない。公開版の receiver-host は KEK 側から引ける RCNP ホスト名、198.51.100.21 は RCNP 内の受信アドレス、198.51.100.22 は NAT アドレスの例。rcnp/prepare.py と rcnp/eicrecon-rcnp.sh の値を現地用に設定してから作成する。DAQ 側のセンサー IP も現地の値を使用する。

## 配布ファイルの作成

実機04のビルド済み環境で実行する。[専用プラグインの作成](../docs/live04-monitor.md) を済ませ、Live04Reco、Mille、geometry provider、JSROOT、opt/eic.sif を用意する。空の出力先に作る。

```bash
cd /home/spadi/kobayash
(
  set -eu
  umask 077
  out=$(mktemp -d "$PWD/rcnp/releases/six-XXXXXX")
  ./rcnp-pack.sh > "$out/rcnp06-six.tar"
  cd "$out"
  sha256sum rcnp06-six.tar > rcnp06-six.tar.sha256
  pwd
)
```

出力されたディレクトリを手順書の転送元として使う。受信機は TCP 20570 と HTTP 8084 で全 IPv4 インターフェースに待ち受ける。認証機能はない。専用ネットワークで接続元を管理する。Valkey は DAQ PC だけで使う。

実機は 6 面の MXCR を DAQ PC に保存する。モニター用 XPUB/SUB は DAQ PC の MXTFB 内で動作する。RCNP への転送は 1 TF ごとの ACK 付き。往復遅延が大きいと間引きが増える。再生06は既存の 9,500 TF 試料を同期転送する。

隔離したループバック試験で実機用、再生用とも模擬 200 TF の受信を確認。実機用では 100 本ずつ 2 バッチを出力。KEK・RCNP 間の回線試験は未実施。
