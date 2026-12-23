# MOSAIX｜指定Runを最初から最後まで再生する

**実行環境　Mac（macOS）＋ Docker Desktop**（linux/amd64）。Git、Python 3.9以上、curl、Xcode Command Line Tools（clang++）を使います。

## 1　初回の準備

Docker Desktopを起動して実行します。2回目からは cd だけです。

```bash
git clone -b feature/mosaix-mac-replay --single-branch https://github.com/nobukoba/nestdaq-user-impl.git ~/mosaix-replay
cd ~/mosaix-replay
```

## 2　データを選んで1行だけ実行

60を再生したいRun番号に置き換えます。各スクリプトの冒頭に保存先とRun番号を直接書くこともできます。

| 入力 | コマンド |
|---|---|
| Mac内の `~/mosaix/data/00/run000060.mxcr` ～ `05/run000060.mxcr` | `RUN=60 bash mosaix/mac/local.sh` |
| Google Drive for desktop の共有ドライブ | `RUN=60 bash mosaix/mac/drive.sh` |
| 12月17日の確認用RAWを自動取得 | `bash mosaix/mac/replay.sh` |

RAW原本は共有ドライブの `SPADI Alliance/WG7/RawDataExample/KEK_PF_AR_MAPS_202612/daid-mini-01_home_spadi_kobayash/data` にあります。Drive版はこのフォルダーを読みながら再生します。6面すべてにデータがあるRunを選んでください。

## 3　READY が出たら2画面を開く

- DAQ操作画面　<http://127.0.0.1:18083/>
- Webモニター　<http://127.0.0.1:8081/>

Services と Instances を all にし、全8台が Idle になったら操作します。

1. **INIT DEVICE** → 全台 D-R → **INIT TASK** → 全台 Rdy → **RUN**
2. 端末に **TF received** と出たら **STOP** → **PASS** を確認
3. **RESET TASK** → 全台 D-R → **RESET DEVICE** → 全台 Idle → **END PROCESS** → 端末で Enter

## APPENDIX

[保存場所・区間指定・EICreconの切り替え](mosaix/mac/APPENDIX.md) ｜ [DAQ PCでの運用](mosaix/kek-daq/README.md) ｜ [NestDAQの従来のビルド](README.nestdaq.md)
