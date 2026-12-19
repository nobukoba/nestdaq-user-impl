# MOSAIX DAQ ｜ KEK PF-AR 2026年12月

[運用手順書の全編（Google ドキュメント公開版）](docs/NestDAQ-operations.md) · [シフト用手順書の目次](docs/README.md) · [保存先・試験記録・バイナリ](docs/APPENDIX.md)

実機04は6面（TCP 18880～18884 と 18886、FEM ID 0～4 と 6）で、6番目は L5 として data/05 に保存します。各 Sampler が STFB と MxcrSink に同じデータを送り、6台の MxcrSink だけが MXCR を保存します。他の実機は MOSAIX 5面、再生は6面です。Web コントローラーから Run と Stop を操作します。実機の送信開始は全 Sampler の待ち受けを確認してから依頼してください。

実機04の並列保存に関しては以下の手順を使います。旧手順の Sampler による直接保存は廃止しました。

1. 展開後に `./container.sh ./build-raw04.sh` で転送専用の MosaixBridgeSampler04 と保存専用の MxcrSink04 を両方ビルドします。起動済みの構成は通常の終了操作を行ってから初期化し直します。
2. Web で Sampler 6、MxcrSink 6、STFB 6、TFB 1、MXTFB 1 が揃うことを確認します。保存先は従来どおり data/00 ～ data/05 です。
3. `./attach.sh MxcrSink` で保存ログを確認します。送信を終了し、転送と書き込みが落ち着いてから Stop を押します。
4. 各面で受信量、両方の転送量、保存量、ファイルサイズが一致すると MXCR MATCH が表示されます。6件揃ったことと終了照合の結果を確認してから次の Run に進みます。

[実機04の TCP 18886 と firewalld の確認手順](docs/live04-firewalld.md)

| 構成 | 実機 | 再生 |
|---|---|---|
| 01 | [面ごとの MXCR](manuals/live_mxcr.md) | [MXCR](manuals/mosaix_mxcr.md) |
| 02 | [面ごとの FileSink](manuals/live_file.md) | [FileSink](manuals/mosaix_file.md) |
| 03 | [TFB → FileSink](manuals/live_stfb_tfb_file.md) | [TFB → FileSink](manuals/mosaix_stfb_tfb_file.md) |
| 04 | [EICrecon と面別 MXCR 保存](manuals/live_stfb_tfb_mxtfb_eicrecon.md) | [Run 60 で EICrecon 監視](manuals/mosaix_stfb_tfb_mxtfb_eicrecon.md) |
| 05 | [ARTEMIS・EICrecon・FileSink](manuals/live_stfb_tfb_artemis.md) | [ARTEMIS・EICrecon・FileSink](manuals/mosaix_stfb_tfb_artemis.md) |
| 06 | [RCNP への転送](manuals/live_stfb_tfb_rcnp.md) | [RCNP への転送](manuals/mosaix_stfb_tfb_rcnp.md) |
| 07 | [TLU を別系統で記録](manuals/live_stfb_tfb_tlu.md) | 対象外 |

## 新規導入

このディレクトリは DAQ PC の実行環境のソースです。リポジトリ直下に NestDAQ デバイスと CMake 設定があります。実行環境を展開する前に、使用するブランチをチェックアウトしてください。既存の DAQ ディレクトリには上書きしません。

1. リポジトリ直下で次を実行します。Git で EICrecon 用ソースと FlatBuffers を指定コミットから取得します。取得先へのアクセス権が必要です。

   ```bash
   ./mosaix/kek-daq/prepare-source.sh /home/spadi/kobayash
   cd /home/spadi/kobayash
   python3 tools/configure-site.py
   ```

2. 公開版の DAQ・RCNP のホスト名と IP は例示値です。現地の値を入力し、センサー用インターフェイス名（run-hardware.sh の enp4s0）と名前解決を確認します。運用手順書のアドレスも同時に置換されます。受信・Web 制御の一部は全インターフェイスで待ち受け、認証を行いません。接続を許可したネットワーク内で運用し、ファイアウォールを確認してください。TLS 秘密鍵は初回起動時に生成されます。

3. Apptainer、tmux、xterm、Python 3、OpenSSL を用意します。opt/spadi-devel-full に spadi-devel-full のサンドボックス、opt/eic.sif に EIC のイメージを配置します。ARTEMIS 用の SIF は art-online.sh の指定先を確認してください。ホストの Python 用 aiohttp とコンテナの Python 用 pyzmq が必要です。

   ```bash
   python3 -m pip install --target opt/https-python aiohttp
   ./container.sh python3 -m pip install --target opt/python pyzmq
   ./container.sh ./build.sh
   ./container.sh ./build-five.sh
   ./container.sh ./build-raw04.sh
   ./container.sh ./build-live04-six.sh
   ./eic-build.sh
   ./src/live04-reco/build-live04-reco.sh
   ./check.sh
   ```

4. 実機04は ./eic.sh --live04、実機05は ./eic.sh --live05 で外部版と Statistics 対応画面を起動します。従来版はそれぞれ --live-local と --live05-local です。別途 /home/spadi/eic/EICTelescopeOnlineAlignment/build/step1 のビルド済みプラグインが必要です。参照した外部ソースのコミットは 7ddd306a85a178ae17260b2b708e1ca9c9ca79bd です。標準版の ./eic.sh --live は patches/eic.patch を適用したローカル版を使用し、全ペアの相関と個別の飛跡を表示します。

5. 再生データと収集ファイルは含みません。再生04では run/replay04-run000060-13000 に plane0.mxcr ～ plane5.mxcr と SHA256SUMS、他の再生では run/raw9500 に6面分を用意します。tools/prepare-run60.cpp は元の Run 60 から 25001～38000 の区間を切り出します。新しい作業用ディレクトリで run60 フォルダーを作って実行してください。analysis/tracking は解析用で、入力 longstream が別途必要です。

6. RCNP では配布物を新しく作成してから実機06・再生06の手順に進みます。現地の接続許可と NAT 経路を確認します。既定値は転送 TCP 20570、Web TCP 8084 です。

   ```bash
   cd /home/spadi/kobayash
   mkdir -p rcnp/releases/20261219-20570
   ( set -eC; ./rcnp-pack.sh >rcnp/releases/20261219-20570/mosaix-rcnp-06.tar
     cd rcnp/releases/20261219-20570
     sha256sum mosaix-rcnp-06.tar >mosaix-rcnp-06.tar.sha256 )
   ```

## 収録範囲と検証

configs/replayer_* と対応する旧手順書は直接再生方式の記録です。現行の再生は nc から TCP で Sampler に送ります。旧 stop.sh は運用手順では使用しません。Web の Stop とシフト終了時の shutdown-daq.sh を区別してください。

実機04の MXCR 同時保存は分離環境の2 Run で入力・保存・転送の一致を確認しました。外部版 EICrecon は5面の13,000 TF で試験しました。実機06の RCNP 実回線と、新規展開した環境での全構成の通し試験は未確認です。チェックアウト後の静的検査には python3 tools/check-release.py を使えます。

デバイスは kokircnp/nestdaq-user-impl の 4f90eed を基にした作業を含みます。MXTFB、ARTEMIS、相関処理の基になったこのリポジトリのコミットは fc37cd7、7c141de、0079ac1 です。外部依存の取得元とリビジョンは prepare-source.sh に記載しています。
