# MOSAIX｜MacでRAWを再生し、EICreconで監視する

環境　Mac（macOS）＋ Docker Desktop

端末AはNestDAQとReplayer、端末BはEICreconです。コマンドは1行ずつ実行します。

## 1　端末Aで準備する

Docker Desktopを起動します。Git、Python 3.9以上、Xcode Command Line Toolsを使います。既定のDrive再生にはMacの `zstd` も必要です（Homebrewでは `brew install zstd`）。初回は次のコマンドで取得します。

```bash
git clone -b feature/mosaix-mac-replay --single-branch https://github.com/nobukoba/nestdaq-user-impl.git ~/mosaix-replay
cd ~/mosaix-replay/mosaix/mac
open -e settings.sh
```

[settings.sh](mosaix/mac/settings.sh) の `RUN` を指定して保存します。既定は配布ZIPからRun 60を読みます（約3.56 GB）。短い確認には `RUN=86`（約17 MB）が使えます。5面で再生する場合や、各 .mxcr または読み込み先を指定する場合は、[APPENDIX A](mosaix/mac/APPENDIX.md)を参照してください。

```bash
./check.sh
```

5面または6面の番号、パス、CHECK OK を確認します。

## 2　端末BでEICreconを起動する

新しい端末を開き、次の2行を実行します。

```bash
cd ~/mosaix-replay/mosaix/mac
./eic.sh
```

EICrecon READY とRun番号を確認し、次のURLを開きます。端末Bは開いたままにします。

EICrecon Webモニター　<http://127.0.0.1:8081/>

## 3　端末AでSPADI Alliance版のNestDAQを起動する

初回は [SPADI Alliance](https://github.com/spadi-alliance/spadi-container) の `spadi-devel-daq` を自動取得し、Dockerに取り込みます。

```bash
./container.sh
```

PONG と Docker READY が出たら、同じMacの端末Aで次を実行します。

```bash
./init.sh
```

DAQ操作画面　<http://127.0.0.1:18083/>

上のURLを開きます。機器の一覧はまだ空で構いません。

## 4　端末AでReplayerを起動する

```bash
./run-replay.sh
```

READY が出たら、DAQ操作画面の Services と Instances を両方 all にします。5面なら計7台、6面なら計8台（各面のReplayerとTFB、MXTFB）がすべて Idle になるまで待ちます。

## 5　DAQ操作画面で再生する

① INIT DEVICE を押し、全台が D-R（Device Ready）になるまで待ちます。

② INIT TASK を押し、全台が Rdy（Ready）になるまで待ちます。

③ RUN を1回押し、EICrecon Webモニターで選んだ面のヒット分布が更新されることを確認します。

## 6　全区間の受信を確認して終了する

① 端末Aに TF received と出たら、DAQ操作画面で STOP を1回押します。

② 端末Aに PASS とTF数、ヒット数が表示されるまで待ちます。

③ RESET TASK → 全台 D-R → RESET DEVICE → 全台 Idle → END PROCESS の順に操作します。

④ 端末Aで Enter を押します。EICrecon Webモニターを見終えたら端末Bでも Enter を押します。次のRunは手順1の設定変更から始めます。

## APPENDIX

[Dockerの使い方とAIへの依頼例](mosaix/mac/APPENDIX.md) ｜ [AIへの指示書](AGENTS.md)

[RAWの配置・区間指定・EICreconの切り替え](mosaix/mac/APPENDIX.md) ｜ [DAQ PCでの運用](mosaix/kek-daq/README.md) ｜ [NestDAQの従来のビルド](README.nestdaq.md)
