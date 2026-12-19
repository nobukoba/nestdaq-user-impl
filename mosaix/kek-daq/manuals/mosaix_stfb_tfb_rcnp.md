> 公開版の daq-host、receiver-host、203.0.113.10、198.51.100.21 は現地のホスト名とアドレスに置き換える。

# 再生 06　保存した6面のデータを RCNP の EICrecon で監視

MXCR File → nc → MosaixBridgeSampler → STFB → TFB → MXTFB（ここまで daq-host）→ 専用ネットワーク → EICrecon（RCNP の receiver-host、TCP 20570）

DAQ PC に収集ファイルは残らない。KEK と RCNP の間の通信は未試験。初回は以下を実施する。

初回のみ　RCNP に受信環境を用意する

receiver-host に ~/rcnp06-six が設定済みなら手順1へ進む。初回は daq-host の通常の端末で次の3行を実行する。RCNP のユーザー名を入力し、2ファイルの転送が完了するまで待つ。

```bash
cd /home/spadi/kobayash/rcnp/releases/20261220-six-20570
read -rp "RCNP username > " U
scp rcnp06-six.tar rcnp06-six.tar.sha256 "$U@receiver-host:~/"
```

receiver-host の端末 B で次を実行する。Apptainer、Python 3、ss、tar のパスと IP 198.51.100.21 を確認する。展開用に約9 GB と解析結果用の空き容量が必要。

```bash
command -v apptainer python3 ss tar
ip -4 addr show
df -h ~
( set -e; umask 077; cd ~; sha256sum -c rcnp06-six.tar.sha256; mkdir rcnp06-six; cd rcnp06-six; tar -xf ~/rcnp06-six.tar; test -x eicrecon-rcnp.sh; test -s opt/eic.sif ) && echo RCNP-SETUP-OK
```

RCNP-SETUP-OK が出たら手順1へ進む。既存のディレクトリがある場合は上書きせず、使用中の版を担当者に確認する。



## 1　DAQ PC 上で端末を開く

この端末を A と呼ぶ。一括終了の手順まで端末 A は閉じない。まず次の2行を1行ずつ入力し、毎回 Enter を押す。ブラウザは DAQ PC 上で開く。証明書の警告が出たら操作を止め、シフト責任者に確認する。

```bash
cd /home/spadi/kobayash
./check.sh
```

daq-host と PORTS OK が出たら、以下の BUSY 対処用の3行は実行せず、「保存済みの6ファイルを使う」へ進む。Avail はディスクの空き容量。

起動前に BUSY が出たら、ポートが使用中。まず ./status.sh と Web 画面で状況を確認する。収集中・他の人が使用中・判断できない場合は終了せず、シフト責任者に確認する。

次の3行は BUSY が出て、自分の前回分だけが残っていると確認できた場合に限る。収集と書き込みが終わってから端末 A で実行する。

```bash
cd /home/spadi/kobayash
./shutdown-daq.sh
./check.sh
```

復旧後は SHUTDOWN OK と PORTS OK を確認する。まだ BUSY なら起動を中止し、表示されたアドレスとポートを責任者に伝える。起動後は Stop を押しても制御用ポートを使うため、BUSY だけを理由に終了しない。

保存済みの6ファイルを使う。次の合計が 237221524 バイトなら進む。

```bash
wc -c run/raw9500/plane{0..5}.mxcr
```

## 2　端末 A で再生の準備をする

端末 A で1行目を入力して Apptainer に入る。コマンドを入力できるようになったら、2行目の ./init.sh を実行する。

```bash
./container.sh
./init.sh
```

URL が表示されたら、すぐに次のページをブラウザで開く。

https://daq-host:18083/daq-webctl.html

まだ機器の一覧が空でもよい。Next が端末 A の Next Run と一致することを確認する。Auto increment at RUN-Stop にチェックを入れ、今回の Run 番号を記録する。番号は手動で変更しない。画面を開いたまま端末 A に戻り、次を入力する。

```bash
valkey-cli -p 16381 ping
```

## 3　RCNP の receiver-host で EICrecon を起動する

端末 A に PONG と表示されたら、receiver-host の端末 B で次の3行を実行する。2行目では DAQ PC の Web コントローラーに表示された Next の番号を入力し、Enter を押す。Valkey と Web コントローラーは daq-host だけで動かす。

```bash
cd ~/rcnp06-six
read -rp "Next Run > " N
./eicrecon-rcnp.sh replay "$N" 198.51.100.21 20570
```

端末 B に RCNP READY Run が出たら、番号が Next と一致し、受信先が tcp://198.51.100.21:20570 であることを確認する。直後に表示された ./rcnp-ready.sh replay で始まる1行を、番号を変えずに端末 A で実行する。DAQ PC では接続先に receiver-host を使う。RCNP selected と今回の番号が出たら次に進む。端末 B は開いたままにする。

## 4　端末 A で DAQ を起動し、Web で Run を開始する

```bash
export DAQ_CONFIG=mosaix_stfb_tfb_rcnp
./topology.sh
./mq-param.sh
./run-replay.sh
out=$(cat run/current-daq)
./status.sh
```

Web で Service と Instance を両方 all にし、Sampler 6、STFB 6、TFB 1、MXTFB 1 の計14台が Idle になるまで待つ。EICrecon は端末 B で管理する。

① Init Device and Connection を押す。全台が Device Ready になったら次へ。

② Init Task を押す。全台が Ready になったら次へ。

③ Run を1回押す。全14台が Running になったことを確認し、端末 A で次を実行する。

```bash
./status.sh
```

6面が待ち受けを始めると nc が自動でデータを送る。手動で nc を起動しない。

TFB の xterm で sources=6/6 と sent の増加を確認する。DAQ PC のブラウザで下のページを開く。RCNP の受信機上では http://127.0.0.1:8084/ でも確認できる。画面が開いても件数が増えなければ、MXTFB のログ と端末 B の受信ログを確認する。

http://receiver-host:8084/

Correlations で Adjacent と Window ±0 を選び、各面の対角線を確認する。Statistics で処理件数を確認する。MosaixMille が採用した飛跡 100 本ごとに RCNP の Run ディレクトリの mille/ にデータができる。Tracks は採用前の本数。

Tracks を押し、Run ID と Resolved tracks（採用飛跡数）を確認する。飛跡が採用されると、橙の点が測定位置、緑の線が ACTS のフィット位置として X・Y 別に表示される。Pause を押すと画面を固定できる。直近32本から飛跡を選び、Resume で自動更新に戻す。0本の場合は飛跡図が空でよい。

## 5　送信終了後に Web で Stop を押し、保存とモニターの状態を確認する

端末 A で ./status.sh を繰り返し、nc completed と guard TF 51836; accepted=9500 の両方を確認する。nc の送信終了後も RCNP の処理には時間がかかる。

Web で Stop を1回押す。全14台が Ready に戻ったら、端末 A で次を実行する。

```bash
./status.sh
```

MXTFB EOS ACK と端末 B の RCNP RESULTS を確認する。ACK 失敗時は次の Run に進まずログを確認する。再生サンプルの期待値は 9500 TF。

端末 B の RCNP RESULTS に表示される保存先を記録する。Run 44 の例は RCNP の ~/rcnp06-six/run/replay/run000044/。監視画面を確認し終えたら、端末 B で Enter を押して RCNP の監視を終了する。

## 6　同じ構成で次の Run を始める

Web の Next が前回より1増え、全14台が Ready であることを確認する。receiver-host の端末 B で次のコマンドを実行し、新しい Next の番号を入力する。

```bash
read -rp "Next Run > " N && ./eicrecon-rcnp.sh replay "$N" 198.51.100.21 20570
```

新しい RCNP READY Run の番号が Next と一致したら、今回表示された ./rcnp-ready.sh の1行を端末 A で実行する。RCNP selected を確認して手順4の③から繰り返す。端末 A の DAQ 起動と Init は初回だけ。

## 7　シフト終了時・構成変更時に一括終了する

手順5で Stop と結果の確認を終え、端末 B の監視を終了した後、端末 A で以下を1行ずつ実行する。SHUTDOWN OK を確認する。

```bash
exit
./shutdown-daq.sh
```
