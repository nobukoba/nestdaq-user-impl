Language: [English](README.md) | [日本語](README.ja.md)

# KEK PF-AR 2026-12 · MOSAIX / NestDAQ / EICrecon

MosaixSTFB × 6 → TimeFrameBuilder × 1 → MXTFB × 1 → EICrecon (MXTF / ETZ1 v3)

DockerかApptainerのどちらかを選びます。最初に同じ端末で以下を実行し、INPUTを実際のディレクトリに変更します。各面のファイル名は `plane0.mxcr` ～ `plane5.mxcr` です。

```bash
git clone --branch feature/mosaix-mxtf-kek-pf-ar-202612 --single-branch \
  https://github.com/nobukoba/nestdaq-user-impl.git nestdaq-kek-pf-ar-202612
cd nestdaq-kek-pf-ar-202612
export INPUT=/absolute/path/to/input
export SPADI_IMAGE=ghcr.io/nobukoba/spadi-containers-first-trial/spadi-devel-full@sha256:12f7380216b2da22f1989149a026692fe2ea71d2c746126caed8cce0503ef51c
export EIC_IMAGE=eicweb/eic_xl@sha256:adfad8d3ad800b2ee3f14a6f62f3294d136ef110e04ab5644cc70ec301386527
```

| 用途 | OCI image (linux/amd64) | Docker コンテナ名 | Apptainer SIF |
|---|---|---|---|
| NestDAQ + daq-webctl | `ghcr.io/nobukoba/spadi-containers-first-trial/spadi-devel-full` | `mosaix-daq` | `spadi-devel-full.sif` |
| flatc + EICrecon | `eicweb/eic_xl` | `mosaix-eic` | `eic_xl.sif` |

**受信側の前提**　EICイメージだけではMXTFを受信できません。以下の受信例では、同じEICイメージでビルドしたMXTF対応の互換プラグイン `TelescopeStreaming.so` と `MosaixParentAudit.so` を使います。これらとRAWデータは別途必要です。熊岡さんの旧ETFB専用版では動きません。別のMXTF受信側がある場合は受信例を省略し、その受信側をRUN前に起動してください。

**実行環境を1つ選びます。** MacはA、LinuxはBまたはCです。AとBは同じDocker受信例に進みます。いずれも既定値は10 windows/TFの合成境界試験用です。

## A · Mac (macOS) + Docker Desktop

Docker DesktopとXQuartzをインストール済みのMacで実行します。XQuartzの初回インストール後にDISPLAYが未設定なら再ログインしてください。Apple Siliconでもlinux/amd64を指定します。Dockerが起動し、XQuartzが利用できることを確認してからビルドします。
```bash
open -a Docker
open -a XQuartz
export PATH="/opt/X11/bin:$PATH"
docker info >/dev/null
xdpyinfo >/dev/null
command -v xterm curl
docker pull --platform linux/amd64 "$SPADI_IMAGE"
docker pull --platform linux/amd64 "$EIC_IMAGE"
bash mosaix/build-spadi.sh
DAQ_NAME=mosaix-daq DAQ_PORT=8080 bash mosaix/start-web.sh "$INPUT"
docker exec mosaix-daq valkey-cli keys '*:fair-mq-state'
```

次は「Docker受信例」に進みます。Linux用の起動は不要です。

## B · Linux x86_64 + Docker Engine

Docker Engineが使えるLinux端末で実行します。Ubuntu/Debianでは必要に応じて `sudo apt-get install curl xterm x11-utils xdg-utils` で画面用のツールを用意します。
```bash
uname -m
docker info >/dev/null
command -v xterm xdpyinfo curl xdg-open
xdpyinfo >/dev/null
docker pull --platform linux/amd64 "$SPADI_IMAGE"
docker pull --platform linux/amd64 "$EIC_IMAGE"
bash mosaix/build-spadi.sh
DAQ_NAME=mosaix-daq DAQ_PORT=8080 bash mosaix/start-web.sh "$INPUT"
docker exec mosaix-daq valkey-cli keys '*:fair-mq-state'
```

X11のないLinuxでは、画面用の確認を省略し、上の起動行を `XTERM=0 OPEN_BROWSER=0 bash mosaix/start-web.sh "$INPUT"` に置き換えます。遠隔操作する場合はMacの別端末から `ssh -N -L 18080:127.0.0.1:8080 user@daq-host` を実行し、[転送先](http://127.0.0.1:18080/) を開きます。

MacとLinuxのGUI環境では、9枚のxtermと[Web Controller](http://127.0.0.1:8080/) が開きます。

## Docker受信例

```bash
export PLUGINS=/absolute/path/to/build/tf
export OUT=$(mktemp -d "$PWD/../receiver.XXXXXX")
docker run -d --rm --platform linux/amd64 --name mosaix-eic --network container:mosaix-daq \
  -v "$PLUGINS:/plugins:ro" -v "$OUT:/data" -w /data "$EIC_IMAGE" bash -lc '
  export JANA_PLUGIN_PATH="/plugins:${JANA_PLUGIN_PATH:-}"
  exec eicrecon -Pplugins_to_ignore=default -Pplugins=log,TelescopeStreaming,MosaixParentAudit \
    -Pnthreads=1 -Pmosaix_audit:output=/data/received.jsonl \
    -Ptelescope_zmq_source:run_id=test -Ptelescope_zmq_source:ready_file=/data/ready.json \
    -Ptelescope_zmq_source:eos_file=/data/eos.json mosaix-tf-ack:tcp://127.0.0.1:5569'
docker logs --tail 20 mosaix-eic
for i in {1..60}; do test -s "$OUT/ready.json" && break; sleep 1; done
test -s "$OUT/ready.json" && echo "Receiver ready"
```

Receiver ready を確認し、[操作](#操作) に進みます。STOP後に受信側の終了を確認し、最後に以下でDAQを終了します。
```bash
bash mosaix/start-web.sh --down
```

## C · Linux x86_64 + Apptainer

LinuxのApptainer用です。MacではDockerを使用してください。起動スクリプトはSPADIのDocker環境で8台のIdleを確認済みです。SIFでの実行は未検証です。ホストのネットワークを共有するため、6379、5901、5902、8080、5569番を空けてください。Docker版との同時実行は避けてください。

```bash
apptainer version
export SIF="$PWD/../kek-pf-ar-202612-sif"
mkdir -p "$SIF" mosaix/build-sif
export BUILD="$PWD/mosaix/build-sif"
export APPTAINERENV_WINDOWS=10
export APPTAINERENV_ORIGINS=0,0,0,0,0,0
export LOGS=$(mktemp -d "$PWD/../daq.XXXXXX")
apptainer pull "$SIF/spadi-devel-full.sif" "docker://$SPADI_IMAGE"
apptainer pull "$SIF/eic_xl.sif" "docker://$EIC_IMAGE"
apptainer exec --cleanenv --bind "$PWD/mosaix:/src:ro,$BUILD:/build" \
  "$SIF/eic_xl.sif" /opt/local/sbin/entrypoint.sh bash -lc '
  set -e
  mkdir -p /build/flatbuffers
  cp -RL /opt/local/include/flatbuffers/. /build/flatbuffers/
  flatc --cpp --scoped-enums -o /build /src/MosaixTimeframe.fbs'
apptainer exec --cleanenv --bind "$PWD:/repo:ro,$BUILD:/build" \
  "$SIF/spadi-devel-full.sif" bash -lc '
  set -e
  cmake -S /repo/mosaix -B /build -DCMAKE_PREFIX_PATH=/opt/spadi \
    -DFLATBUFFERS_INCLUDE=/build -DMXTF_GENERATED=/build
  cmake --build /build -j2'
apptainer exec --cleanenv --bind "$PWD/mosaix:/src:ro,$BUILD:/devices:ro,$INPUT:/input:ro,$LOGS:/logs" \
  "$SIF/spadi-devel-full.sif" bash /src/run-apptainer.sh &
DAQ_PID=$!
```

Readyが表示されたら同じ端末で実行します。ホストにX11とxtermが必要です。
```bash
for id in web MXTFB-0 TFB-0 MosaixSTFB-{0..5}; do
  xterm -T "$id" -e tail -n 80 -F "$LOGS/$id.log" &
done
xdg-open http://127.0.0.1:8080/
```

### Apptainer受信例

```bash
export PLUGINS=/absolute/path/to/build/tf
export OUT=$(mktemp -d "$PWD/../receiver.XXXXXX")
apptainer exec --cleanenv --bind "$PLUGINS:/plugins:ro,$OUT:/data" --pwd /data \
  "$SIF/eic_xl.sif" /opt/local/sbin/entrypoint.sh bash -lc '
  export JANA_PLUGIN_PATH="/plugins:${JANA_PLUGIN_PATH:-}"
  exec eicrecon -Pplugins_to_ignore=default -Pplugins=log,TelescopeStreaming,MosaixParentAudit \
    -Pnthreads=1 -Pmosaix_audit:output=/data/received.jsonl \
    -Ptelescope_zmq_source:run_id=test -Ptelescope_zmq_source:ready_file=/data/ready.json \
    -Ptelescope_zmq_source:eos_file=/data/eos.json mosaix-tf-ack:tcp://127.0.0.1:5569' >"$OUT/eic.log" 2>&1 &
```

受信例では `$OUT/ready.json` の生成を確認してからRUNします。STOP、リセット、END PROCESSの後に、元の端末で次を実行してください。
```bash
kill -TERM "$DAQ_PID"
wait "$DAQ_PID" || true
```

[Apptainer pull](https://apptainer.org/docs/user/latest/cli/apptainer_pull.html) · [Apptainer exec](https://apptainer.org/docs/user/latest/cli/apptainer_exec.html)

## 標準TimeFrameBuilderの適用条件

標準TFBのまま使える条件は、INIT TASK時に6台が接続済みで、各面が各IDにつき1本のSTFを同じID順に出し、タイムアウトまでに6本すべてが到着することです。MOSAIXでは標準TDC用の区切り検査を `--enable-check-hbf false` で無効化し、MXTFBが末尾のTRIGGERを照合します。

独立したDockerコンテナで `bash mosaix/test-tfb.sh` を実行すると、合成STFで次の動作を再現できます。初回はホストのPython 3とpipでコンテナ用のpyzmqを取得します。テストは標準TFBのみを対象とし、EICreconは不要です。

| 入力 | 標準TFBで観測した出力 |
|---|---|
| 面の到着順が異なる | 6本目まで待って13パートのTFを出力 |
| FemIDが0,1,2,3,4,4 | 6本のためcomplete扱い。MXTFBでは重複を拒否 |
| 122の最後の1本より先に123が完成 | 123 → 122の順で出力。MXTFBは連番異常で停止 |
| 124の1面が欠落 | タイムアウト後に破棄。次の125は出力 |

テストのタイムアウトは500 ms、通常の起動時は10秒です。標準TFBは接続本数に基づいて判定します。欠落した最終TFは次のIDが来ないので、連番検査だけでは検出できません。各面のSTF数とMXTFBのEOS件数を照合してください。不完全TFを自動補完する機能はありません。

## 操作

1. Control Targets を all / all にし、State Summaryで MosaixSTFB 6、TFB 1、MXTFB 1 がIdleであることを確認します。RUN #を設定します。
2. **INIT DEVICE** → 全8台がD-R → **INIT TASK** → 全8台がRdy → **RUN** の順に操作します。接続完了を待ってからINIT TASKを押してください。標準TFBはこの時点で入力数を数えます。
3. 6面ともEOFになり、受信側で期待したTF数に達するまで待ちます。**STOP** でMXTFBがEOSを送り、ログに `MXTFB EOS ACK` と件数を出します。早いSTOPは未処理データを残すことがあります。ACKは再構成完了を意味しません。
4. **RESET TASK** → D-R → **RESET DEVICE** → Idle。次のRUNでは必要に応じて受信側を再起動します。終了時は **END PROCESS** の後に、使用した環境の終了手順を実行します。

## データ条件

各面のMXCR v2を順に読み、末尾のTRIGGERをそのSTFに含めます。オフセット4からのリトルエンディアン32ビットがtimeFrameIdで、FemIDは0～5です。最初のHBFだけに元のヘッダーを含め、パディングを追加しません。TRIGGERで閉じない末尾は送信しません。ファイル再生の代わりに、MosaixSTFBの `--mxcr-file` を省略し、FairMQのinチャネルに面ごとの連続したMXCRバイト列を渡せます。

MXTFBは13パートを検査し、送信連番を0から開始します。形式識別子はMXTF、通信はETZ1 v3 REQ/REPです。既定の `WINDOWS=10` と `ORIGINS=0,0,0,0,0,0` は合成境界試験用です。実機では1 TFの固定ウィンドウ数と各面の同期済み先頭カウンターを指定してください。同期は自動推定しません。欠番、重複、範囲外、ACK異常では処理を停止します。

`DAQ_PORT` は既定8080、`DAQ_SEVERITY=debug` でTF別ACKを表示します。画面なしの試験だけ `XTERM=0 OPEN_BROWSER=0` が使えます。
