Language: [English](README.md) | [日本語](README.ja.md)

# KEK PF-AR 2026-12 · MOSAIX / NestDAQ / EICrecon

MosaixReplayer × 6 → TimeFrameBuilder × 1 → MXTFB × 1 → EICrecon (MXTF / ETZ1 v3)

[田中さんのC++ STFBから標準TFB・MXTFB・EICreconまで実TRIGGERで接続する手順](tanaka/README.ja.md) · Mac + Docker Desktop

## 12月17日 19時32分54秒の実TRIGGER版（9,500区間）

リポジトリ直下で実行します。MacとLinuxで共通です。Python 3.9以上とcurlで[6面ZIP](https://drive.google.com/file/d/15JnWWmA3J06Y-7s6tap1elknSV0ZYf6B/view)を取得し、SHA-256検査後、新規ディレクトリに6本を無改変で展開します。

```bash
python3 mosaix/run9500.py ../raw-9500
```

各面9,502個のTRIGGERを検査。42335は開始境界、42336～51835が解析する終端ID、51836は確認用。1区間は12窓（600 µs）。下記の10窓デモは別の試験です。このRAWに --transport を使わないでください。

非圧縮のNestDAQ v1 FileSinkファイルがある場合は、先頭と末尾を含む9,502 TFを検査し、各面の元バイト列を照合した後、499,817ヒットを集計します。熊岡さんのリポジトリの2a58000を隣に展開し、Python環境にpyzmqとflatbuffersを導入して実行します。

```bash
PYTHONPATH=../EICTelescopeOnlineAlignment python3 mosaix/run9500.py ../raw-9500 --sink ../mosaix.dat
```

範囲外の空DATAは6区間12件。範囲外にヒットがあれば停止します。--endpoint は12窓対応のMXTF受信側だけに指定してください。送信連番は終端IDから42336を引いた値です。

## Macで最短の起動方法

Git、Python 3.9以上、curl、Docker Desktop、XQuartzが必要です。Docker DesktopとXQuartzを起動し、新しい作業ディレクトリで次をまとめて実行します。Linuxでは[Apptainerの一括起動](#linux-demo)に進んでください。

[Google Driveの6面RAW](https://drive.google.com/file/d/1PH86zMENqidgD52rRgSfTCasSMS-81Sc/view) を取得し、SHA-256検査、再生用コピーの作成、ビルド、9枚のxtermとEICreconの起動まで自動で行います。**6面の実ヒットと合成TRIGGERを使った通信試験**です。原本は変更しません。

```bash
git clone --branch feature/mosaix-mxtf-kek-pf-ar-202612 --single-branch \
  https://github.com/nobukoba/nestdaq-user-impl.git nestdaq-kek-pf-ar-202612
cd nestdaq-kek-pf-ar-202612
bash mosaix/demo-mac.sh
```

既にこの実験ブランチを取得済みの場合は、リポジトリ直下で次の2行を実行します。

```bash
git pull --ff-only
bash mosaix/demo-mac.sh --rebuild
```

1. 初回はビルドを待ちます。端末にREADYが出たら [デモ用Web Controller](http://127.0.0.1:18080/) を開きます。デモは `mosaix-demo-daq` と `mosaix-demo-eic` を使い、通常の8080番とは別に動きます。
2. **INIT DEVICE** → D-R合計8 → **INIT TASK** → Rdy合計8 → **RUN**。端末に `100 TF received` が出たら **STOP**。
3. 端末で `PASS: 100 TF, 4616 hits, EOS 100` を確認します。各面は順に526、96、626、153、237、2,978ヒットです。受信結果は端末のOutput欄に表示されたディレクトリに残ります。
4. Rdy合計8 → **RESET TASK** → D-R合計8 → **RESET DEVICE** → Idle合計8 → **END PROCESS**。最後に下のコマンドでデモを終了します。次回は同じ起動行で再実行でき、ソース更新後の再ビルドには `bash mosaix/demo-mac.sh --rebuild` を使います。

```bash
bash mosaix/demo-mac.sh --down
```

デモだけならここで完了です。以下は個別に起動する場合の手順です。

<a id="linux-demo"></a>

## Linux x86_64 + Apptainer

Linuxの初回試験は以下のブロックだけで開始できます。Git、Python 3.9以上、curl、Apptainer、ss、setsidが必要です。X11環境ではxtermとxdg-openを用意してください。TCP 6379、5901、5902、5569、18080番を使用します。**Linux実機でのSIF実行は未検証です。**

```bash
git clone --branch feature/mosaix-mxtf-kek-pf-ar-202612 --single-branch \
  https://github.com/nobukoba/nestdaq-user-impl.git nestdaq-kek-pf-ar-202612
cd nestdaq-kek-pf-ar-202612
bash mosaix/demo-apptainer.sh
```

取得済みの実験ブランチではリポジトリ直下で `git pull --ff-only` の後に `bash mosaix/demo-apptainer.sh --rebuild` を実行します。Google Driveから取得した6面の実ヒットに合成TRIGGERを付けた試験です。初回は `spadi-devel-full.sif` と `eic_xl.sif` を取得し、DAQとEICreconをビルドします。

1. 端末にREADYが出たら[デモ用Web Controller](http://127.0.0.1:18080/)を開きます。X11なしで遠隔操作する場合は手元の端末で `ssh -N -L 18080:127.0.0.1:18080 user@daq-host` を実行してください。
2. **INIT DEVICE** → D-R合計8 → **INIT TASK** → Rdy合計8 → **RUN**。端末に `100 TF received` が出たら **STOP**。
3. `PASS: 100 TF, 4616 hits, EOS 100` を確認します。Rdy合計8 → **RESET TASK** → D-R合計8 → **RESET DEVICE** → Idle合計8 → **END PROCESS**。起動端末でEnterを押すとデモを終了します。ログと受信結果は端末に表示されたLogsとOutputに残ります。

以下の手動手順Bは個別に起動する場合のみ使用します。デモと同時には実行しないでください。

<a id="manual"></a>

## 手動セットアップ（MacとLinux共通）

Git、Python 3.9以上、curlが必要です。MacはDocker DesktopとXQuartzを起動してください。LinuxはApptainerを使用します。新しい作業ディレクトリで下のブロックを実行します。すでに同じブランチを取得済みなら、リポジトリ直下で `git pull --ff-only` を実行してから、下の `python3` の行以降を実行してください。

[Google Driveの6面RAW](https://drive.google.com/file/d/1PH86zMENqidgD52rRgSfTCasSMS-81Sc/view) を自動取得します。12月18日の共有分は12月16日と同じ `MOSAIX_6planes_sample_20261216.tar.gz` です。アーカイブと各RAWのSHA-256を検査し、原本は `../mosaix-raw-20261216/sample_6planes/` に保存します。実TRIGGERがあるのはFemID 1と3だけです。試験用コピーには各面の元ヘッダーと先頭のローカルwindow 0～999のDATAだけを使い、10 windowsごとに合成TRIGGERを追加します。実機同期や物理相関の検証には使えません。

```bash
git clone --branch feature/mosaix-mxtf-kek-pf-ar-202612 --single-branch \
  https://github.com/nobukoba/nestdaq-user-impl.git nestdaq-kek-pf-ar-202612
cd nestdaq-kek-pf-ar-202612
python3 mosaix/prepare_raw.py ../mosaix-raw-20261216
export INPUT="$PWD/../mosaix-raw-20261216/synthetic-trigger"
export SPADI_IMAGE=ghcr.io/nobukoba/spadi-containers-first-trial/spadi-devel-full@sha256:12f7380216b2da22f1989149a026692fe2ea71d2c746126caed8cce0503ef51c
export EIC_IMAGE=eicweb/eic_xl@sha256:adfad8d3ad800b2ee3f14a6f62f3294d136ef110e04ab5644cc70ec301386527
```

Googleの確認画面などで取得できない場合は、上のリンクからブラウザでダウンロードし、次を実行します。すでにSHA256 OKが6行出た場合は不要です。

```bash
python3 mosaix/prepare_raw.py ../mosaix-raw-20261216 --archive "$HOME/Downloads/MOSAIX_6planes_sample_20261216.tar.gz"
```

## 詳細手順で使うイメージ

| 用途 | OCI image (linux/amd64) | Docker コンテナ名 | Apptainer SIF |
|---|---|---|---|
| NestDAQ + daq-webctl | `ghcr.io/nobukoba/spadi-containers-first-trial/spadi-devel-full` | `mosaix-daq` | `spadi-devel-full.sif` |
| flatc + EICrecon | `eicweb/eic_xl` | `mosaix-eic` | `eic_xl.sif` |

### リプレイヤーはどれ？

Web Controllerのサービス名は **MosaixReplayer** です。xtermの `MosaixReplayer-0` ～ `MosaixReplayer-5` がそれぞれ `plane0.mxcr` ～ `plane5.mxcr` を読みます。実体は [MosaixSTFB](MosaixSTFB.cxx) のファイル再生モードです。例として0番は `MosaixSTFB --fem-id 0 --mxcr-file /input/plane0.mxcr` を使用します。起動スクリプトが6台を登録するので、別のリプレイヤーやPython送信プログラムを起動する必要はありません。RUNごとに先頭から再生します。6面でTRIGGERがそろうファイルを使ってください。

### どのEICreconを使うか

熊岡さんの [MOSAIX Beam Test手順書](https://docs.google.com/document/d/15EEeyG1HfL8JujpLnzjQhbRwRAMpibMvcaGkm2IRX5E/edit) の受信準備・RUN・EOS確認の流れを、[公開コミット 2a58000](https://github.com/11kumaoka/EICTelescopeOnlineAlignment/commit/2a58000f4da4ee95888d7214e62dd51a9fb62be0) に合わせました。Git bundleは不要です。[eicrecon.sh](eicrecon.sh) が公開ソースを取得し、作業用コピーに [MXTF互換処理](convert.h) を加え、TelescopeStreamingとMosaixParentAuditをビルドします。元のチェックアウトは変更しません。

ここで確認するのは **RawTrackerHitの生成** までです。互換版は `mosaix-tf-ack`、50 µs/window、10 windows/TF、仮のrun番号0・電荷1を使います。手順書の50313e6版が使う `mosaix-mxtf-ack` や `active_layer_mask` を前提にしません。8080番はNestDAQ操作用です。8081番のHit Monitoring、monitoring.root、Trackingは含みません。

**MacはA、LinuxはBに進んでください。** 既定値は10 windows/TFの合成境界試験用です。

## A · Mac (macOS) + Docker Desktop · 手動起動

Docker DesktopとXQuartzをインストール済みのMacで実行します。XQuartzの初回インストール後にDISPLAYが未設定なら再ログインしてください。Apple Siliconでもlinux/amd64を指定します。Dockerが起動し、XQuartzが利用できることを確認してからビルドします。
```bash
open -a Docker
open -a XQuartz
export PATH="/opt/X11/bin:$PATH"
docker info >/dev/null
xdpyinfo >/dev/null
command -v xterm curl
bash mosaix/pull-images.sh "$SPADI_IMAGE" "$EIC_IMAGE"
bash mosaix/build-spadi.sh
DAQ_NAME=mosaix-daq DAQ_PORT=8080 bash mosaix/start-web.sh "$INPUT"
docker exec mosaix-daq valkey-cli keys '*:fair-mq-state'
```

Macで9枚のxtermと[Web Controller](http://127.0.0.1:8080/) が開きます。

### Mac · Docker · EICrecon

上の起動後、同じ端末で実行します。初回だけbuildを実行します。次回からはRUNごとにreceiveだけを実行してください。受信中は端末を開いたままにします。

```bash
docker exec mosaix-daq ls /tmp/MosaixReplayer-0.log
bash mosaix/eicrecon.sh build docker
bash mosaix/eicrecon.sh receive docker
```

別の端末でリポジトリ直下に移動し、下記を実行します。表示されたOUTが受信端末の `Output:` と一致し、ready.jsonが読めたら、[操作](#操作) の順に進みます。

```bash
OUT=$(ls -td ../mosaix-eic-docker/run.*/ | head -1)
echo "$OUT"
cat "$OUT/ready.json"
```

RUN中は下記の1行目で受信TF数を確認します。6面のEOFと予定TF数を確認してSTOPを押します。受信端末が正常終了したら2行目以降でEOSとヒット数を確認します。最後にRESET TASK、RESET DEVICE、END PROCESSの後、最初の端末で終了コマンドを実行します。

```bash
wc -l "$OUT/received.jsonl"
```

**STOP後**、受信側が終了してから実行します。

```bash
cat "$OUT/eos.json"
python3 -c 'import json,sys; print(sum(len(json.loads(line)[4]) for line in open(sys.argv[1])))' "$OUT/received.jsonl"
```

終了コマンド

```bash
bash mosaix/start-web.sh --down
```

## B · Linux x86_64 + Apptainer · 手動起動

LinuxではApptainerを使用します。SIFでの実行は未検証です。ホストのネットワークを共有するため、6379、5901、5902、8080、5569番を空けてください。

```bash
apptainer version
export SIF="$PWD/../kek-pf-ar-202612-sif"
mkdir -p "$SIF" mosaix/build-sif
export BUILD="$PWD/mosaix/build-sif"
export APPTAINERENV_WINDOWS=10
export APPTAINERENV_ORIGINS=0,0,0,0,0,0
export LOGS=$(mktemp -d "$PWD/../daq.XXXXXX")
test -s "$SIF/spadi-devel-full.sif" || apptainer pull "$SIF/spadi-devel-full.sif" "docker://$SPADI_IMAGE"
test -s "$SIF/eic_xl.sif" || apptainer pull "$SIF/eic_xl.sif" "docker://$EIC_IMAGE"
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
for id in web MXTFB-0 TFB-0 MosaixReplayer-{0..5}; do
  xterm -T "$id" -e tail -n 80 -F "$LOGS/$id.log" &
done
xdg-open http://127.0.0.1:8080/
```

### Linux · Apptainer · EICrecon

上の起動後、同じ端末で実行します。初回だけbuildを実行します。次回からはRUNごとにreceiveだけを実行してください。受信中は端末を開いたままにします。

```bash
ls "$LOGS/MosaixReplayer-0.log"
bash mosaix/eicrecon.sh build apptainer
bash mosaix/eicrecon.sh receive apptainer
```

別の端末でリポジトリ直下に移動し、下記を実行します。表示されたOUTが受信端末の `Output:` と一致し、ready.jsonが読めたら、[操作](#操作) の順に進みます。

```bash
OUT=$(ls -td ../mosaix-eic-apptainer/run.*/ | head -1)
echo "$OUT"
cat "$OUT/ready.json"
```

RUN中は下記の1行目で受信TF数を確認します。6面のEOFと予定TF数を確認してSTOPを押します。受信端末が正常終了したら2行目以降でEOSとヒット数を確認します。最後にRESET TASK、RESET DEVICE、END PROCESSの後、最初の端末で終了コマンドを実行します。

```bash
wc -l "$OUT/received.jsonl"
```

**STOP後**、受信側が終了してから実行します。

```bash
cat "$OUT/eos.json"
python3 -c 'import json,sys; print(sum(len(json.loads(line)[4]) for line in open(sys.argv[1])))' "$OUT/received.jsonl"
```

終了コマンド

```bash
kill -TERM "$DAQ_PID"
wait "$DAQ_PID" || true
```

[Apptainer pull](https://apptainer.org/docs/user/latest/cli/apptainer_pull.html) · [Apptainer exec](https://apptainer.org/docs/user/latest/cli/apptainer_exec.html)

## 受信結果の見方

**今回のDriveサンプルは100 TF・4,616ヒット**です。別の12月17日の合成TRIGGER試験例では、received.jsonlが100行、eos.jsonのdata_messages_emittedとeos_sequenceが両方100、合計4,086ヒットです。別データでは各面のSTF数と比較します。ready.jsonがなければRUNせず、受信端末とeicrecon.logを確認します。5569番で既存の受信側が待機中なら二重起動しません。STOPでEOSが送られるまでEICreconを終了しないでください。

## 標準TimeFrameBuilderの適用条件

標準TFBのまま使える条件は、INIT TASK時に6台が接続済みで、各面が各IDにつき1本のSTFを同じID順に出し、タイムアウトまでに6本すべてが到着することです。MOSAIXでは標準TDC用の区切り検査を `--enable-check-hbf false` で無効化し、MXTFBが末尾のTRIGGERを照合します。

Macでは、独立したDockerコンテナで `bash mosaix/test-tfb.sh` を実行すると、合成STFで次の動作を再現できます。初回はホストのPython 3とpipでコンテナ用のpyzmqを取得します。テストは標準TFBのみを対象とし、EICreconは不要です。

| 入力 | 標準TFBで観測した出力 |
|---|---|
| 面の到着順が異なる | 6本目まで待って13パートのTFを出力 |
| FemIDが0,1,2,3,4,4 | 6本のためcomplete扱い。MXTFBでは重複を拒否 |
| 122の最後の1本より先に123が完成 | 123 → 122の順で出力。MXTFBは連番異常で停止 |
| 124の1面が欠落 | タイムアウト後に破棄。次の125は出力 |

テストのタイムアウトは500 ms、通常の起動時は10秒です。標準TFBは接続本数に基づいて判定します。欠落した最終TFは次のIDが来ないので、連番検査だけでは検出できません。各面のSTF数とMXTFBのEOS件数を照合してください。不完全TFを自動補完する機能はありません。

## 操作

1. Control Targets を all / all にし、State Summaryで MosaixReplayer 6、TFB 1、MXTFB 1 がIdleであることを確認します。RUN #を設定します。
2. **INIT DEVICE** → 全8台がD-R → **INIT TASK** → 全8台がRdy → **RUN** の順に操作します。接続完了を待ってからINIT TASKを押してください。標準TFBはこの時点で入力数を数えます。
3. 6面ともEOFになり、受信側で期待したTF数に達するまで待ちます。**STOP** でMXTFBがEOSを送り、ログに `MXTFB EOS ACK` と件数を出します。早いSTOPは未処理データを残すことがあります。ACKは再構成完了を意味しません。
4. **RESET TASK** → D-R → **RESET DEVICE** → Idle。次のRUNでは必要に応じて受信側を再起動します。終了時は **END PROCESS** の後に、使用した環境の終了手順を実行します。

## データ条件

各面のMXCR v2を順に読み、末尾のTRIGGERをそのSTFに含めます。オフセット4からのリトルエンディアン32ビットがtimeFrameIdで、FemIDは0～5です。最初のHBFだけに元のヘッダーを含め、パディングを追加しません。TRIGGERで閉じない末尾は送信しません。ファイル再生の代わりに、MosaixSTFBの `--mxcr-file` を省略し、FairMQのinチャネルに面ごとの連続したMXCRバイト列を渡せます。

MXTFBは13パートを検査し、送信連番を0から開始します。形式識別子はMXTF、通信はETZ1 v3 REQ/REPです。既定の `WINDOWS=10` と `ORIGINS=0,0,0,0,0,0` は合成境界試験用です。実機では1 TFの固定ウィンドウ数と各面の同期済み先頭カウンターを指定してください。同期は自動推定しません。欠番、重複、範囲外、ACK異常では処理を停止します。

Macの起動スクリプトでは、`DAQ_PORT` は既定8080、`DAQ_SEVERITY=debug` でTF別ACKを表示します。画面なしの試験だけ `XTERM=0 OPEN_BROWSER=0` が使えます。

## 別の6面RAWを調べる

リポジトリ直下から見て ../raw-run に同一収録の展開済み6ファイルを置きます。plane0_*.mxcr ～ plane5_*.mxcr の後半が共通のもの、または plane0.mxcr ～ plane5.mxcr が対象です。1行目は全レコードを読み取り専用で集計します。2行目は通信試験をする場合だけ実行します。

```bash
python3 mosaix/read_run.py ../raw-run
python3 mosaix/read_run.py ../raw-run --transport ../test-frames
```

TRIGGER件数、IDの不連続数、6面共通ID数（common_ids）を確認します。IDの一致だけでは時計の同期を保証できません。12月18日朝の共有リンクは確認時点で12月16日版と同一で、共通IDは0件でした。

--transport は新規ディレクトリに元ヘッダーと各面のローカル窓0～999（50 µs/窓）のDATAだけをコピーし、合成境界100個（ID 120～219）を追加します。DATAが疎な場合は区間終了を確認できる後続DATAが必要です。ビルド後の手動起動ではMacは `bash mosaix/start-web.sh "$PWD/../test-frames"`、LinuxはApptainerのDAQ起動用バインド直前に `INPUT="$(cd ../test-frames && pwd -P)"` を使います。一括起動とcheck_replay.pyは従来の固定サンプル専用です。合成時刻を使った飛跡の同定はできません。
