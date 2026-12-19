# 実機 03　5面を時間ごとにまとめて保存

実機の5面 → MosaixBridgeSampler → STFB → TFB → FileSink（P0～P4 を使用。P5 は接続しない。）

実センサー接続は未確認。初回は実機担当者と一緒に受信と保存を確認する。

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

実機からの送信はまだ始めない。5面の送信担当者と開始・終了の合図を決める。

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

PONG が出たら次を実行する。STFB が各面のデータを区切り、TFB が同じ時刻の5面分を1つの時間フレーム（TF）にまとめる。

```bash
./run-hardware.sh mosaix_stfb_tfb_file
out=$(cat run/current-daq)
./status.sh
```

DATA は収集データの保存先 /home/spadi/kobayash/data/00/。この構成の 00 は5面分をまとめる保存先。1 Run につき1ファイルができる。DAQ は run/logs/ にある起動日時付きのログフォルダー。Run 番号と表示されたパスをシフト記録に残す。

機器の種類ごとにログ画面（xterm）が開く。Sampler の画面で Ctrl-b を押して離し、w → 上下キー → Enter で面を切り替える。画面が開かないときは端末 A で ./attach.sh Sampler を実行する。Ctrl-b の後に d で端末 A に戻れる。

## 3　ブラウザで Run を押す

先ほど開いた画面に機器が順に現れる。Service と Instance を両方 all にし、以下の台数がすべて Idle になってから操作する。

Sampler 5、STFB 5、TFB 1、FileSink 1

① Init Device and Connection を押す。全台が Device Ready になったら次へ。

② Init Task を押す。全台が Ready になったら次へ。

③ Run を1回だけ押す。端末 A で以下を実行する。

```bash
./status.sh
```

plane 0～4 の5行が listening になったら、実機担当者に送信開始を依頼する。送信先は 203.0.113.10、plane0～4 の順に TCP 18880～18884。手動で nc は使わない。

もう一度 ./status.sh を実行する。各行の右端は転送済みバイト数の概算。listening のままの面があれば、その面の送信先を確認する。

TFB のログ画面で sources=5/5 と sent の増加を確認する。表示は最初の32件と以降100件ごと。画面がなければ ./attach.sh TFB で開く。Ctrl-b の後に d で戻る。

## 4　送信を止め、Web で Stop を押す

実機担当者に送信停止を依頼する。全5面の送信終了を確認し、./status.sh で転送量と下流の処理が落ち着くまで待つ。

Web コントローラー（18083）の Stop を1回押す。全台が Ready に戻るまで待つ。端末 A で次を実行し、記録した Run 番号のファイルだけを確認する。

```bash
./status.sh
ls -lh data/00/run*.dat
```

例として Run 44 は run000044.dat に保存される。TFB END の failed=0、pending=0 を確認する。 ファイルがない、または 608 バイト以下なら次の Run を始めず責任者に連絡する。続けて収集する場合は手順5へ、終了または構成変更の場合は手順6へ進む。

## 5　同じ構成で次の Run を始める

全台が Ready になり、Next が前回より1増えたことを確認する。例として Run 44 の次は 45。番号が変わらなければ Get で再確認し、重複していたら Run は押さない。

そのまま Run を1回押す。Init、Reset、端末での再起動は不要。端末 A で次を実行する。

```bash
./status.sh
```

5面すべてが listening になったら、実機担当者に送信開始を依頼する。以後は手順4と5を繰り返す。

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
