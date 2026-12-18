Language: [English](README.md) | 日本語

# MOSAIX の Web Controller 実行手順

MosaixSTFB 6台 → 標準 TimeFrameBuilder 1台 → MXTFB 1台 → EICrecon の構成です。既存のSTFBuilderとTimeFrameBuilderは変更しません。C++ DeviceではPythonを使用しません。

## 準備と起動

Docker、bash、curl、xterm、xdpyinfoを使用します。MacではDocker DesktopとXQuartzを起動してください。リポジトリ直下から実行します。入力ディレクトリには先頭ヘッダー付きの plane0.mxcr ～ plane5.mxcr を置きます。

```bash
bash mosaix/build-spadi.sh
bash mosaix/start-web.sh /absolute/path/to/input
```

ビルドはEICイメージのflatcと同じ版のヘッダーを使い、spadi-devel-fullでコンパイルします。ネイティブ環境ではFairMQ、Boost、FairLogger、fmt、nlohmann/json、ZeroMQ、FlatBuffersとflatcを用意し、次の手順でもビルドできます。

```bash
cmake -S mosaix -B mosaix/build -DCMAKE_PREFIX_PATH=/opt/spadi
cmake --build mosaix/build -j2
```

起動すると、専用のValkey、daq-webctl、8台のDeviceが立ち上がります。ホスト上のxterm 9枚はログ表示用です。ウィンドウを閉じてもDeviceは停止しません。ブラウザは [DAQ Controller](http://127.0.0.1:8080/) を開きます。ホストから公開するのはループバックのWebポートだけです。

**RUN前に** MXTF対応のEICrecon受信側を起動してください。既定では受信コンテナに `--network container:mosaix-daq` を付け、コンテナ内で5569番をbindします。別の受信先なら起動前に `EIC_ENDPOINT` を設定します。旧ETFB専用EventSourceでは受信できません。受信側のビルドと実験RAWは含みません。

## 操作

1. Control Targets を all / all にし、State Summaryで MosaixSTFB 6、TFB 1、MXTFB 1 がIdleであることを確認します。RUN #を設定します。
2. **INIT DEVICE** → 全8台がD-R → **INIT TASK** → 全8台がRdy → **RUN** の順に操作します。接続完了を待ってからINIT TASKを押してください。標準TFBはこの時点で入力数を数えます。
3. 6面ともEOFになり、受信側で期待したTF数に達するまで待ちます。**STOP** でMXTFBがEOSを送り、ログに `MXTFB EOS ACK` と件数を出します。早いSTOPは未処理データを残すことがあります。ACKは再構成完了を意味しません。
4. **RESET TASK** → D-R → **RESET DEVICE** → Idle。次のRUNでは必要に応じて受信側を再起動します。終了時は **END PROCESS** の後に次を実行します。

```bash
bash mosaix/start-web.sh --down
```

## データ条件

各面のMXCR v2を順に読み、末尾のTRIGGERをそのSTFに含めます。オフセット4からのリトルエンディアン32ビットがtimeFrameIdで、FemIDは0～5です。最初のHBFだけに元のヘッダーを含め、パディングを追加しません。TRIGGERで閉じない末尾は送信しません。ファイル再生の代わりに、MosaixSTFBの `--mxcr-file` を省略し、FairMQのinチャネルに面ごとの連続したMXCRバイト列を渡せます。

MXTFBは13パートを検査し、送信連番を0から開始します。形式識別子はMXTF、通信はETZ1 v3 REQ/REPです。既定の `WINDOWS=10` と `ORIGINS=0,0,0,0,0,0` は合成境界試験用です。実機では1 TFの固定ウィンドウ数と各面の同期済み先頭カウンターを指定してください。同期は自動推定しません。欠番、重複、範囲外、ACK異常では処理を停止します。

`DAQ_PORT` は既定8080、`DAQ_SEVERITY=debug` でTF別ACKを表示します。画面なしの試験だけ `XTERM=0 OPEN_BROWSER=0` が使えます。
