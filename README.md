# nestdaq-user-impl

## MOSAIX · ARTEMIS + JSROOT

**[引き継ぎと再現手順（日本語）](mosaix/tanaka/README.ja.md)** · [English handoff](mosaix/tanaka/README.md)

FileSink DQM → ARTEMIS → JSROOT で6面と3D飛跡候補を表示します。Mac + Docker Desktop で実行でき、XQuartz は不要です。以下の旧デモとは起動方法が異なります。

### 初回実行と録画用リプレイ（コピペ1回）

Mac で Docker Desktop を起動し、新しい作業フォルダで以下のブロック全体を一度だけターミナルに貼り付けてください。Git、patch、Python 3.9 以上と pip、curl、shasum、RAW 共有元へのアクセスが必要です。

```bash
(
  set -e
  docker info >/dev/null
  git clone --branch feature/mosaix-artemis-online --single-branch https://github.com/nobukoba/nestdaq-user-impl.git mosaix-online
  cd mosaix-online
  bash mosaix/tanaka/build.sh
  python3 mosaix/run9500.py ../raw-9500
  MOSAIX_RECORD=1 bash mosaix/tanaka/online.sh ../raw-9500
)
```

実RAW再生中は[統合画面](http://127.0.0.1:5958/tracks/monitor.html?view=tracks)、完了後は[繰り返し再生](http://127.0.0.1:5958/tracks/monitor.html?replay=1)を自動で開きます。開かない場合はリンクをクリックしてください。動画保存には画面収録を使います。初回実行はここまでです。

## 旧デモ · KEK PF-AR 2026-12 · MOSAIX replay

Language: [English](mosaix/README.md) | [日本語](mosaix/README.ja.md)

**Mac · Docker Desktop + XQuartz** — Start both applications first. Git, Python 3.9+ and curl are required. Run in a fresh directory.

MacではDocker DesktopとXQuartzを起動し、Git・Python 3.9以上・curlが使える端末で次を実行してください。

```bash
git clone --branch feature/mosaix-mxtf-kek-pf-ar-202612 --single-branch \
  https://github.com/nobukoba/nestdaq-user-impl.git nestdaq-kek-pf-ar-202612
cd nestdaq-kek-pf-ar-202612
bash mosaix/demo-mac.sh
```

The demo downloads six RAW files from [Google Drive](https://drive.google.com/file/d/1PH86zMENqidgD52rRgSfTCasSMS-81Sc/view) and replays real hits with synthetic triggers. Wait for READY, then use the [demo Web Controller](http://127.0.0.1:18080/).

Google Driveから6面のRAWを取得し、実ヒットに合成TRIGGERを加えて再生します。端末にREADYが出たら[デモ用Web Controller](http://127.0.0.1:18080/)を開きます。

1. **INIT DEVICE** → D-R × 8 → **INIT TASK** → Rdy × 8 → **RUN**
2. `100 TF received` → **STOP** → `PASS: 100 TF, 4616 hits, EOS 100`
3. Rdy × 8 → **RESET TASK** → D-R × 8 → **RESET DEVICE** → Idle × 8 → **END PROCESS**

```bash
bash mosaix/demo-mac.sh --down
```

### Linux x86_64 + Apptainer

[English](mosaix/README.md#linux-demo) | [日本語](mosaix/README.ja.md#linux-demo)

Install Git, Python 3.9+, curl, Apptainer, ss and setsid. SIF execution is unverified.
Linuxでは下記でRAW取得、SIF取得、ビルド、起動を行います。SIF実行は未検証です。

```bash
git clone --branch feature/mosaix-mxtf-kek-pf-ar-202612 --single-branch \
  https://github.com/nobukoba/nestdaq-user-impl.git nestdaq-kek-pf-ar-202612
cd nestdaq-kek-pf-ar-202612
bash mosaix/demo-apptainer.sh
```

1. READY → [Web Controller](http://127.0.0.1:18080/) → **INIT DEVICE** → D-R × 8 → **INIT TASK** → Rdy × 8 → **RUN**
2. `100 TF received` → **STOP** → `PASS: 100 TF, 4616 hits, EOS 100`
3. Rdy × 8 → **RESET TASK** → D-R × 8 → **RESET DEVICE** → Idle × 8 → **END PROCESS** → Enter in the launch terminal / 起動端末でEnter

---

## General NestDAQ installation

User implementation for	nestdaq	framework.
Process	including so called Sampler, Sink, Filter etc are prepared.

## Pre-requirement

Installation of	nestdaq	and its	dependent libraries is required.
In addition, a mini booking tool UHBOOK and CERN ROOT (newer versions v6.28.06 etc.) are also required.
Please refer to the [nestdaq repository](https://github.com/spadi-alliance/nestdaq) for the system	and dependencies requirement.

## Installation

In this instruction, we assume that the nestdaq is installed in the dierctory $HOME/nestdaq. The nestdaq-user-impl is also installed in the same directory.
```
cd $HOME/nestdaq/src
git clone https://github.com/spadi-alliance/uhbook
git clone https://github.com/spadi-alliance/nestdaq-user-impl
cd $HOME/nestdaq/src/nestdaq-user-impl
cmake  -DCMAKE_INSTALL_PREFIX=$HOME/nestdaq \
               -DCMAKE_PREFIX_PATH="$HOME/nestdaq;$HOME/nestdaq/src/uhbook"\
               -B ./build     -S .
cd build
make
make install
```
