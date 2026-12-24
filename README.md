# MOSAIX｜MacでRAWを再生し、EICreconで監視する

**Macに用意するもの　Docker Desktop と Git**

再生中は2つのコンテナを使います。端末AはSPADI（NestDAQ・Replayer）、端末BはEICrecon（再構成・Webモニター）です。コマンドは1行ずつ実行します。

## 1　端末Aで準備する

Docker Desktopを起動します。初回だけ次のコマンドで取得します。

```bash
git clone -b feature/mosaix-mac-replay --single-branch https://github.com/nobukoba/nestdaq-user-impl.git ~/mosaix-replay
```

```bash
cd ~/mosaix-replay/mosaix/mac
```

設定を変える場合はMacの端末AからSPADIに入ります。初回はイメージの準備に時間がかかります。

```bash
./prepare.sh
```

SPADIのシェルで次を入力します。

```bash
emacs -nw settings.sh
```

端末AのEmacsで [settings.sh](mosaix/mac/settings.sh) の2行目を確認します。

- **Run 60（約3.56 GB）** は `RUN=60` のままにします。
- **短い試験でRun 86（約17 MB）を使う場合** は、矢印キーで2行目に移動し、Ctrl+E で行末に進みます。Macの delete キーを2回押して `60` を消し、`86` と入力します。行全体が `RUN=86` になれば完了です。

**RAWデータの読み込み先を変える場合も、端末AのEmacsで `settings.sh` を編集します。** Google Driveの配布ZIPを使う場合は `INPUT=drive` のままにします。

例として、Macの「ダウンロード」内の `data` に `00`～`05` がある場合は、次の2行を書き換えます。

| 変更前 | 変更後 |
|---|---|
| `INPUT=drive` | `INPUT=run` |
| `RAW_DIR="$HOME/mosaix/data"` | `RAW_DIR="$HOME/Downloads/data"` |

ほかの保存先や5面での再生については [APPENDIX A](mosaix/mac/APPENDIX.md) を参照してください。

**Ctrl+X → Ctrl+S** で保存し、**Ctrl+X → Ctrl+C** でEmacsを終了します。

SPADIのシェルで次を入力してMacに戻ります。

```bash
exit
```

Macの端末Aで設定を確認します。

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
