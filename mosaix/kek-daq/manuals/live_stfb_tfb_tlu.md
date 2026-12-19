# 実機 07　MOSAIX 5面と TLU を同時に別ファイルへ保存

MOSAIX 5面 → Sampler → STFB → TFB → FileSink。TLU → TLUSampler → TLUFileSink。TLU は TFB に入らない。同じ Run 番号で保存するが、イベントごとの対応付けは行わない。（P0～P4 を使用。P5 は接続しない。）

初回は実機担当者と一緒に確認する。実機接続と連続 Run は未試験。TLU の 203.0.113.11 が TCP 24 で接続を受け付け、別の DAQ が使っていないことを担当者に確認する。Run を押すと DAQ PC から接続する。TLU の設定やトリガー発生の操作は担当者が行う。

## 1　DAQ PC 上で端末を開く

この端末を A と呼ぶ。一括終了の手順まで端末 A は閉じない。まず次の2行を1行ずつ入力し、毎回 Enter を押す。ブラウザは DAQ PC 上で開く。証明書の警告が出たら操作を止め、シフト責任者に確認する。

```bash
cd /home/spadi/kobayash
./check.sh
```

daq-host と PORTS OK が出たら、以下の BUSY 対処用の3行は実行せず、「実機からの送信はまだ始めない」へ進む。Avail はディスクの空き容量。

起動前に BUSY が出たら、ポートが使用中。まず ./status.sh と Web 画面で状況を確認する。収集中・他の人が使用中・判断できない場合は終了せず、シフト責任者に確認する。

次の3行は BUSY が出て、自分の前回分だけが残っていると確認できた場合に限る。収集と書き込みが終わってから端末 A で実行する。

```bash
cd /home/spadi/kobayash
./shutdown-daq.sh
./check.sh
```

復旧後は SHUTDOWN OK と PORTS OK を確認する。まだ BUSY なら起動を中止し、表示されたアドレスとポートを責任者に伝える。起動後は Stop を押しても制御用ポートを使うため、BUSY だけを理由に終了しない。

5面と TLU の担当者と開始・停止の合図を決める。送信はまだ始めない。

## 2　端末 A で収集の準備をする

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

PONG が出たら次を実行する。MOSAIX 5面は実機03と同じ構成でまとめ、TLU のデータは独立に保存する。

```bash
./run-hardware.sh mosaix_stfb_tfb_tlu
out=$(cat run/current-daq)
./status.sh
```

DATA は MOSAIX の保存先 /home/spadi/kobayash/data/00/、TLU DATA は /home/spadi/kobayash/data/01/。DAQ に表示されたログの場所と Run 番号を記録する。

機器の種類ごとにログ画面（xterm）が開く。Sampler の画面で Ctrl-b を押して離し、w → 上下キー → Enter で面を切り替える。画面が開かないときは端末 A で ./attach.sh Sampler を実行する。Ctrl-b の後に d で端末 A に戻れる。

## 3　ブラウザで Run を押す

先ほど開いた画面に機器が順に現れる。Service と Instance を両方 all にし、以下の台数がすべて Idle になってから操作する。

Sampler 5、STFB 5、TFB 1、FileSink 1、TLUSampler 1、TLUFileSink 1 の計14台。

① Init Device and Connection を押す。全台が Device Ready になったら次へ。

② Init Task を押す。全台が Ready になったら次へ。

③ Run を1回だけ押す。端末 A で以下を実行する。

```bash
./status.sh
```

全14台が Running になり、plane 0～4 が listening、TLUSampler が Client connected to 203.0.113.11:24 または転送済みになったことを確認する。接続エラーがあれば送信を始めず責任者に連絡する。

5面の担当者に 203.0.113.10 の TCP 18880～18884 へ面番号順に送信を依頼し、TLU 担当者に送信開始を依頼する。./status.sh で5面の受信と TLU の forwarded、saved が正の値になることを確認する。表示は最初の1件と以降100件ごとに更新される。

TFB のログ画面で sources=5/5 と sent の増加を確認する。表示は最初の32件と以降100件ごと。画面がなければ ./attach.sh TFB で開く。Ctrl-b の後に d で戻る。

## 4　送信を止め、Web で Stop を押す

担当者にトリガーとデータ送信の停止を依頼する。全5面と TLU の送信が終わり、./status.sh の転送量と下流の処理が落ち着くまで待つ。

Web コントローラー（18083）の Stop を1回押す。全台が Ready に戻るまで待つ。端末 A で次を実行し、記録した Run 番号のファイルだけを確認する。

```bash
./status.sh
ls -l data/00/run*.dat data/01/run*.mxcr
```

Run 44 の例では 00/run000044.dat が608バイトを超え、TFB END が failed=0、pending=0 であることを確認する。01/run000044.mxcr のサイズが0より大きく、TLUSampler の forwarded と TLUFileSink の saved の最終値の両方に一致することを確認する。拡張子 .mxcr は TLU の受信バイト列をそのまま保存したファイルを示す。欠落や不一致があれば次の Run を始めず責任者に連絡する。

## 5　同じ構成で次の Run を始める

全台が Ready になり、Next が前回より1増えたことを確認する。例として Run 44 の次は 45。番号が変わらなければ Get で再確認し、重複していたら Run は押さない。

そのまま Run を1回押す。Init、Reset、端末での再起動は不要。端末 A で次を実行する。

```bash
./status.sh
```

TLU は Run ごとに再接続する。手順3の Run を押した直後の確認に戻り、5面と TLU の接続を確認してから送信を依頼する。以後は手順4と5を繰り返す。

## 6　シフト終了時・構成変更時だけ一括終了する

手順4で Stop を押して保存を確認した後にだけ行う。次の Run を続ける場合は手順5へ戻る。端末 A で次を入力し、Apptainer から DAQ PC の通常の端末に戻る。

```bash
exit
```

通常は端末 A で次のコマンドを実行する。Web で終了する場合は、コマンドの代わりに Ready → Reset Task → Device Ready を確認 → Reset Device → Idle を確認 → End の順に操作する。

```bash
./shutdown-daq.sh
```

コマンドで終了した場合は SHUTDOWN OK を確認する。Web の End を使った場合は数秒待ち、端末 A で ./check.sh を実行して PORTS OK を確認する。BUSY が残ったら再起動せず、表示されたポートを責任者に伝える。構成を変更するときは、新しい構成の手順1から始める。
