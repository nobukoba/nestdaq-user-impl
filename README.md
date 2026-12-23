# MOSAIX｜MacでNestDAQを再生する

KEK PF-AR 2026年12月の6面MXCRを、MacのDocker Desktopで再生します。標準は熊岡さんのEICrecon Webモニターです。Git、Python 3.9以上、curl、起動済みのDocker Desktop（linux/amd64対応）が必要です。

## 1　起動

```bash
git clone -b feature/mosaix-mac-replay --single-branch https://github.com/nobukoba/nestdaq-user-impl.git ~/mosaix-replay
cd ~/mosaix-replay
bash mosaix/mac/replay.sh
```

初回は12月17日の実測RAWと固定版のイメージを取得し、プラグインをビルドします。2回目からは最後の2行だけです。

## 2　再生

端末に **READY** と出たら [DAQ Controller](http://127.0.0.1:18083/) と [Webモニター](http://127.0.0.1:8081/) を開きます。Service と Instance は all にします。

1. 8台が Idle → **Init Device and Connection** → 全台 Device Ready
2. **Init Task** → 全台 Ready → **Run**。モニターで各面の分布を確認します。
3. 端末に `9500 TF received` → **Stop** → `PASS: 9500 TF, 499817 hits, EOS 9500`

## 3　終了

**Reset Task** → 全台 Device Ready → **Reset Device** → 全台 Idle → **End Process**。最後に端末で Enter を押します。

## APPENDIX

- [Run 60、RAW保存場所の変更、EICreconの切り替え、エラー対処](mosaix/mac/APPENDIX.md)
- [DAQ PCでの実機収集・再生手順](mosaix/kek-daq/README.md)
- [NestDAQ本体の従来のビルド手順](README.nestdaq.md)
