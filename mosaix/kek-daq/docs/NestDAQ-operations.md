# NestDAQ 運用手順書

**公開版**　Google ドキュメント「NestDAQ 運用手順書」から作成。実行前に `DAQ_HOST` を DAQ PC 名、`SENSOR_IP` を検出器側の DAQ PC のアドレス、`TLU_IP` を TLU のアドレス、`RCNP_HOST` と `RCNP_IP` を RCNP の受信ホスト名と待受アドレスに置き換える。

DAQ_HOST　／　MOSAIX 収集・再生・解析

## 実機 01　各面のデータを MXCR 形式で保存

実機の5面 → MosaixBridgeSampler → MxcrSink（P0～P4 を使用。P5 は接続しない。）

実センサー接続は未確認。初回は実機担当者と一緒に受信と保存を確認する。

### 1　DAQ PC 上で端末を開く

この端末を A と呼ぶ。一括終了の手順まで端末 A は閉じない。まず次の2行を1行ずつ入力し、毎回 Enter を押す。ブラウザは DAQ PC 上で開く。証明書の警告が出たら操作を止め、シフト責任者に確認する。

```bash
cd /home/spadi/kobayash
./check.sh
```

DAQ_HOST と PORTS OK が出たら、以下の BUSY 対処用の3行は実行せず、「実機からの送信はまだ始めない」へ進む。Avail はディスクの空き容量。

起動前に BUSY が出たら、ポートが使用中。まず ./status.sh と Web 画面で状況を確認する。収集中・他の人が使用中・判断できない場合は終了せず、シフト責任者に確認する。

次の3行は BUSY が出て、自分の前回分だけが残っていると確認できた場合に限る。収集と書き込みが終わってから端末 A で実行する。

```bash
cd /home/spadi/kobayash
./shutdown-daq.sh
./check.sh
```

復旧後は SHUTDOWN OK と PORTS OK を確認する。まだ BUSY なら起動を中止し、表示されたアドレスとポートを責任者に伝える。起動後は Stop を押しても制御用ポートを使うため、BUSY だけを理由に終了しない。

実機からの送信はまだ始めない。5面の送信担当者と開始・終了の合図を決める。

### 2　端末 A で収集の準備をする

端末 A で1行目を入力して Apptainer に入る。コマンドを入力できるようになったら、2行目の ./init.sh を実行する。

```bash
./container.sh
./init.sh
```

URL が表示されたら、すぐに次のページをブラウザで開く。

`https://DAQ_HOST:18083/daq-webctl.html`

まだ機器の一覧が空でもよい。Next が端末 A の Next Run と一致することを確認する。Auto increment at RUN-Stop にチェックを入れ、今回の Run 番号を記録する。番号は手動で変更しない。画面を開いたまま端末 A に戻り、次を入力する。

```bash
valkey-cli -p 16381 ping
```

PONG が出たら次を実行する。

```bash
./run-hardware.sh mosaix_mxcr
out=$(cat run/current-daq)
./status.sh
```

DATA は収集データの保存先 /home/spadi/kobayash/data/。00～04 は面番号。DAQ は run/logs/ にある起動日時付きのログフォルダー。Run 番号と表示されたパスをシフト記録に残す。

機器の種類ごとにログ画面（xterm）が開く。Sampler の画面で Ctrl-b を押して離し、w → 上下キー → Enter で面を切り替える。画面が開かないときは端末 A で ./attach.sh Sampler を実行する。Ctrl-b の後に d で端末 A に戻れる。

### 3　ブラウザで Run を押す

先ほど開いた画面に機器が順に現れる。Service と Instance を両方 all にし、以下の台数がすべて Idle になってから操作する。

Sampler 5、MxcrSink 5

① Init Device and Connection を押す。全台が Device Ready になったら次へ。

② Init Task を押す。全台が Ready になったら次へ。

③ Run を1回だけ押す。端末 A で以下を実行する。

```bash
./status.sh
```

plane 0～4 の5行が listening になったら、実機担当者に送信開始を依頼する。送信先は SENSOR_IP、plane0～4 の順に TCP 18880～18884。手動で nc は使わない。

もう一度 ./status.sh を実行する。各行の右端は転送済みバイト数の概算。listening のままの面があれば、その面の送信先を確認する。

### 4　送信を止め、Web で Stop を押す

実機担当者に送信停止を依頼する。全5面の送信終了を確認し、./status.sh で転送量と下流の処理が落ち着くまで待つ。

Web コントローラー（18083）の Stop を1回押す。全台が Ready に戻るまで待つ。端末 A で次を実行し、記録した Run 番号のファイルだけを確認する。

```bash
./status.sh
ls -lh data/0[0-5]/run*.mxcr
```

例として Run 44 は 00～04 の各フォルダーに run000044.mxcr として保存される。5ファイルすべてにデータがあることを確認する。 ファイルがない、または 0 バイトなら次の Run を始めず責任者に連絡する。続けて収集する場合は手順5へ、終了または構成変更の場合は手順6へ進む。

### 5　同じ構成で次の Run を始める

全台が Ready になり、Next が前回より1増えたことを確認する。例として Run 44 の次は 45。番号が変わらなければ Get で再確認し、重複していたら Run は押さない。

そのまま Run を1回押す。Init、Reset、端末での再起動は不要。端末 A で次を実行する。

```bash
./status.sh
```

5面すべてが listening になったら、実機担当者に送信開始を依頼する。以後は手順4と5を繰り返す。

### 6　シフト終了時・構成変更時だけ一括終了する

手順4で Stop を押して保存を確認した後にだけ行う。次の Run を続ける場合は手順5へ戻る。端末 A で次を入力し、Apptainer から DAQ PC の通常の端末に戻る。

```bash
exit
```

通常は端末 A で次のコマンドを実行する。Web で終了する場合は、コマンドの代わりに Ready → Reset Task → Device Ready を確認 → Reset Device → Idle を確認 → End の順に操作する。

```bash
./shutdown-daq.sh
```

コマンドで終了した場合は SHUTDOWN OK を確認する。Web の End を使った場合は数秒待ち、端末 A で ./check.sh を実行して PORTS OK を確認する。BUSY が残ったら再起動せず、表示されたポートを責任者に伝える。構成を変更するときは、新しい構成の手順1から始める。

## 実機 02　各面のデータを FileSink 形式で保存

実機の5面 → MosaixBridgeSampler → FileSink（P0～P4 を使用。P5 は接続しない。）

実センサー接続は未確認。初回は実機担当者と一緒に受信と保存を確認する。

### 1　DAQ PC 上で端末を開く

この端末を A と呼ぶ。一括終了の手順まで端末 A は閉じない。まず次の2行を1行ずつ入力し、毎回 Enter を押す。ブラウザは DAQ PC 上で開く。証明書の警告が出たら操作を止め、シフト責任者に確認する。

```bash
cd /home/spadi/kobayash
./check.sh
```

DAQ_HOST と PORTS OK が出たら、以下の BUSY 対処用の3行は実行せず、「実機からの送信はまだ始めない」へ進む。Avail はディスクの空き容量。

起動前に BUSY が出たら、ポートが使用中。まず ./status.sh と Web 画面で状況を確認する。収集中・他の人が使用中・判断できない場合は終了せず、シフト責任者に確認する。

次の3行は BUSY が出て、自分の前回分だけが残っていると確認できた場合に限る。収集と書き込みが終わってから端末 A で実行する。

```bash
cd /home/spadi/kobayash
./shutdown-daq.sh
./check.sh
```

復旧後は SHUTDOWN OK と PORTS OK を確認する。まだ BUSY なら起動を中止し、表示されたアドレスとポートを責任者に伝える。起動後は Stop を押しても制御用ポートを使うため、BUSY だけを理由に終了しない。

実機からの送信はまだ始めない。5面の送信担当者と開始・終了の合図を決める。

### 2　端末 A で収集の準備をする

端末 A で1行目を入力して Apptainer に入る。コマンドを入力できるようになったら、2行目の ./init.sh を実行する。

```bash
./container.sh
./init.sh
```

URL が表示されたら、すぐに次のページをブラウザで開く。

`https://DAQ_HOST:18083/daq-webctl.html`

まだ機器の一覧が空でもよい。Next が端末 A の Next Run と一致することを確認する。Auto increment at RUN-Stop にチェックを入れ、今回の Run 番号を記録する。番号は手動で変更しない。画面を開いたまま端末 A に戻り、次を入力する。

```bash
valkey-cli -p 16381 ping
```

PONG が出たら次を実行する。

```bash
./run-hardware.sh mosaix_file
out=$(cat run/current-daq)
./status.sh
```

DATA は収集データの保存先 /home/spadi/kobayash/data/。00～04 は面番号。DAQ は run/logs/ にある起動日時付きのログフォルダー。Run 番号と表示されたパスをシフト記録に残す。

機器の種類ごとにログ画面（xterm）が開く。Sampler の画面で Ctrl-b を押して離し、w → 上下キー → Enter で面を切り替える。画面が開かないときは端末 A で ./attach.sh Sampler を実行する。Ctrl-b の後に d で端末 A に戻れる。

### 3　ブラウザで Run を押す

先ほど開いた画面に機器が順に現れる。Service と Instance を両方 all にし、以下の台数がすべて Idle になってから操作する。

Sampler 5、FileSink 5

① Init Device and Connection を押す。全台が Device Ready になったら次へ。

② Init Task を押す。全台が Ready になったら次へ。

③ Run を1回だけ押す。端末 A で以下を実行する。

```bash
./status.sh
```

plane 0～4 の5行が listening になったら、実機担当者に送信開始を依頼する。送信先は SENSOR_IP、plane0～4 の順に TCP 18880～18884。手動で nc は使わない。

もう一度 ./status.sh を実行する。各行の右端は転送済みバイト数の概算。listening のままの面があれば、その面の送信先を確認する。

### 4　送信を止め、Web で Stop を押す

実機担当者に送信停止を依頼する。全5面の送信終了を確認し、./status.sh で転送量と下流の処理が落ち着くまで待つ。

Web コントローラー（18083）の Stop を1回押す。全台が Ready に戻るまで待つ。端末 A で次を実行し、記録した Run 番号のファイルだけを確認する。

```bash
./status.sh
ls -lh data/0[0-5]/run*.dat
```

例として Run 44 は 00～04 の各フォルダーに run000044.dat として保存される。5ファイルすべてにデータがあることを確認する。 ファイルがない、または 0 バイトなら次の Run を始めず責任者に連絡する。続けて収集する場合は手順5へ、終了または構成変更の場合は手順6へ進む。

### 5　同じ構成で次の Run を始める

全台が Ready になり、Next が前回より1増えたことを確認する。例として Run 44 の次は 45。番号が変わらなければ Get で再確認し、重複していたら Run は押さない。

そのまま Run を1回押す。Init、Reset、端末での再起動は不要。端末 A で次を実行する。

```bash
./status.sh
```

5面すべてが listening になったら、実機担当者に送信開始を依頼する。以後は手順4と5を繰り返す。

### 6　シフト終了時・構成変更時だけ一括終了する

手順4で Stop を押して保存を確認した後にだけ行う。次の Run を続ける場合は手順5へ戻る。端末 A で次を入力し、Apptainer から DAQ PC の通常の端末に戻る。

```bash
exit
```

通常は端末 A で次のコマンドを実行する。Web で終了する場合は、コマンドの代わりに Ready → Reset Task → Device Ready を確認 → Reset Device → Idle を確認 → End の順に操作する。

```bash
./shutdown-daq.sh
```

コマンドで終了した場合は SHUTDOWN OK を確認する。Web の End を使った場合は数秒待ち、端末 A で ./check.sh を実行して PORTS OK を確認する。BUSY が残ったら再起動せず、表示されたポートを責任者に伝える。構成を変更するときは、新しい構成の手順1から始める。

## 実機 03　5面を時間ごとにまとめて保存

実機の5面 → MosaixBridgeSampler → STFB → TFB → FileSink（P0～P4 を使用。P5 は接続しない。）

実センサー接続は未確認。初回は実機担当者と一緒に受信と保存を確認する。

### 1　DAQ PC 上で端末を開く

この端末を A と呼ぶ。一括終了の手順まで端末 A は閉じない。まず次の2行を1行ずつ入力し、毎回 Enter を押す。ブラウザは DAQ PC 上で開く。証明書の警告が出たら操作を止め、シフト責任者に確認する。

```bash
cd /home/spadi/kobayash
./check.sh
```

DAQ_HOST と PORTS OK が出たら、以下の BUSY 対処用の3行は実行せず、「実機からの送信はまだ始めない」へ進む。Avail はディスクの空き容量。

起動前に BUSY が出たら、ポートが使用中。まず ./status.sh と Web 画面で状況を確認する。収集中・他の人が使用中・判断できない場合は終了せず、シフト責任者に確認する。

次の3行は BUSY が出て、自分の前回分だけが残っていると確認できた場合に限る。収集と書き込みが終わってから端末 A で実行する。

```bash
cd /home/spadi/kobayash
./shutdown-daq.sh
./check.sh
```

復旧後は SHUTDOWN OK と PORTS OK を確認する。まだ BUSY なら起動を中止し、表示されたアドレスとポートを責任者に伝える。起動後は Stop を押しても制御用ポートを使うため、BUSY だけを理由に終了しない。

実機からの送信はまだ始めない。5面の送信担当者と開始・終了の合図を決める。

### 2　端末 A で収集の準備をする

端末 A で1行目を入力して Apptainer に入る。コマンドを入力できるようになったら、2行目の ./init.sh を実行する。

```bash
./container.sh
./init.sh
```

URL が表示されたら、すぐに次のページをブラウザで開く。

`https://DAQ_HOST:18083/daq-webctl.html`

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

### 3　ブラウザで Run を押す

先ほど開いた画面に機器が順に現れる。Service と Instance を両方 all にし、以下の台数がすべて Idle になってから操作する。

Sampler 5、STFB 5、TFB 1、FileSink 1

① Init Device and Connection を押す。全台が Device Ready になったら次へ。

② Init Task を押す。全台が Ready になったら次へ。

③ Run を1回だけ押す。端末 A で以下を実行する。

```bash
./status.sh
```

plane 0～4 の5行が listening になったら、実機担当者に送信開始を依頼する。送信先は SENSOR_IP、plane0～4 の順に TCP 18880～18884。手動で nc は使わない。

もう一度 ./status.sh を実行する。各行の右端は転送済みバイト数の概算。listening のままの面があれば、その面の送信先を確認する。

TFB のログ画面で sources=5/5 と sent の増加を確認する。表示は最初の32件と以降100件ごと。画面がなければ ./attach.sh TFB で開く。Ctrl-b の後に d で戻る。

### 4　送信を止め、Web で Stop を押す

実機担当者に送信停止を依頼する。全5面の送信終了を確認し、./status.sh で転送量と下流の処理が落ち着くまで待つ。

Web コントローラー（18083）の Stop を1回押す。全台が Ready に戻るまで待つ。端末 A で次を実行し、記録した Run 番号のファイルだけを確認する。

```bash
./status.sh
ls -lh data/00/run*.dat
```

例として Run 44 は run000044.dat に保存される。TFB END の failed=0、pending=0 を確認する。 ファイルがない、または 608 バイト以下なら次の Run を始めず責任者に連絡する。続けて収集する場合は手順5へ、終了または構成変更の場合は手順6へ進む。

### 5　同じ構成で次の Run を始める

全台が Ready になり、Next が前回より1増えたことを確認する。例として Run 44 の次は 45。番号が変わらなければ Get で再確認し、重複していたら Run は押さない。

そのまま Run を1回押す。Init、Reset、端末での再起動は不要。端末 A で次を実行する。

```bash
./status.sh
```

5面すべてが listening になったら、実機担当者に送信開始を依頼する。以後は手順4と5を繰り返す。

### 6　シフト終了時・構成変更時だけ一括終了する

手順4で Stop を押して保存を確認した後にだけ行う。次の Run を続ける場合は手順5へ戻る。端末 A で次を入力し、Apptainer から DAQ PC の通常の端末に戻る。

```bash
exit
```

通常は端末 A で次のコマンドを実行する。Web で終了する場合は、コマンドの代わりに Ready → Reset Task → Device Ready を確認 → Reset Device → Idle を確認 → End の順に操作する。

```bash
./shutdown-daq.sh
```

コマンドで終了した場合は SHUTDOWN OK を確認する。Web の End を使った場合は数秒待ち、端末 A で ./check.sh を実行して PORTS OK を確認する。BUSY が残ったら再起動せず、表示されたポートを責任者に伝える。構成を変更するときは、新しい構成の手順1から始める。

## 実機 04　EICrecon で監視し、6面の MXCR を保存

P0～P5 → Sampler → STFB → TFB → MXTFB → EICrecon。各 Sampler は同じ受信データを STFB と MxcrSink の2系統へ転送する。各面の MXCR ファイルは MxcrSink だけが書き込む。6番目の入力は設定した FEM ID を TFB まで保持し、MXTFB が L5 に対応付ける。 6番目の設定は TCP 18886、FEM ID 6、表示 L5、保存先 data/05。

最初に新しい設定で DAQ を起動する。Web には Sampler 6台、MxcrSink 6台、STFB 6台、TFB 1台、MXTFB 1台が表示される。FileSink は使わない。旧構成が動いていた場合は、送信を止めて Web で Stop を押し、Ready を確認してから手順7で一括終了し、手順1から起動し直す。初回は短い Run で6ファイルと監視画面の更新を確認する。

### 1　DAQ PC 上で端末を開く

この端末を A と呼ぶ。一括終了の手順まで端末 A は閉じない。まず次の2行を1行ずつ入力し、毎回 Enter を押す。操作用のブラウザは DAQ PC 上で開く。証明書の警告が出たら操作を止め、シフト責任者に確認する。

```bash
cd /home/spadi/kobayash
./check.sh
```

DAQ_HOST と PORTS OK が出たら、以下の BUSY 対処用の3行は実行せず、「実機からの送信はまだ始めない」へ進む。Avail はディスクの空き容量。

起動前に BUSY が出たら、ポートが使用中。まず ./status.sh と Web 画面で状況を確認する。収集中・他の人が使用中・判断できない場合は終了せず、シフト責任者に確認する。

次の3行は BUSY が出て、自分の前回分だけが残っていると確認できた場合に限る。収集と書き込みが終わってから端末 A で実行する。

```bash
cd /home/spadi/kobayash
./shutdown-daq.sh
./check.sh
```

復旧後は SHUTDOWN OK と PORTS OK を確認する。まだ BUSY なら起動を中止し、表示されたアドレスとポートを責任者に伝える。起動後は Stop を押しても制御用ポートを使うため、BUSY だけを理由に終了しない。

実機からの送信はまだ始めない。6面の送信担当者と開始・終了の合図を決める。この構成は1区間が 50 µs × 12 窓のときに使う。条件が違う場合は責任者に確認する。

### 2　監視用の端末を別に開く

DAQ PC 上で端末 B を開き、次の2行を実行する。実機04で /home/spadi/eic のプラグインを使う手順。すでに監視が動いている場合は二重に起動しない。版を替えるときは手順7で一括終了してから手順1に戻る。

```bash
cd /home/spadi/kobayash
./eic.sh --live04
```

--live は --live04 と同じ外部版を起動する。端末 B に Live 04 EICrecon plugins と /home/spadi/eic/EICTelescopeOnlineAlignment/build/step1 が表示されることを確認する。Run 60 XY offsets と Opened JEventSource が出たら端末 B は開いたままにする。次の Run への自動切替でも同じ版を使う。 外部版では Statistics で受信数と処理数を確認する。開始前の Waiting for run statistics は正常。古い画面が残った場合は Ctrl + F5 で再読み込みする。

監視担当者は KEK 内の別 PC（監視が許可されたネットワーク）か DAQ PC のブラウザで次を開く。端末 B は DAQ PC 上で動かしたままにする。収集前はヒット分布が空でよい。

`http://DAQ_HOST:18084/`

### 3　端末 A で収集の準備をする

端末 A で1行目を入力して Apptainer に入る。コマンドを入力できるようになったら、2行目の ./init.sh を実行する。

```bash
./container.sh
./init.sh
```

URL が表示されたら、すぐに次のページをブラウザで開く。

`https://DAQ_HOST:18083/daq-webctl.html`

まだ機器の一覧が空でもよい。Next が端末 A の Next Run と一致することを確認する。Auto increment at RUN-Stop にチェックを入れ、今回の Run 番号を記録する。番号は手動で変更しない。端末 B の EIC Run とも一致しなければ、先に進まず責任者に連絡する。画面を開いたまま端末 A に戻り、次を入力する。

```bash
valkey-cli -p 16381 ping
```

PONG が出たら次を実行する。STFB が各面のデータを区切り、TFB が同じ Trigger ID の6面分を1つの時間フレーム（TF）にまとめる。

```bash
./run-hardware.sh mosaix_stfb_tfb_mxtfb_eicrecon
out=$(cat run/current-daq)
./status.sh
```

DATA は /home/spadi/kobayash/data。面番号 P0～P5 に対応する 00～05 の下に、Run ごとに1ファイルずつ保存する。例として Run 71 の P0 は data/00/run000071.mxcr。DAQ はログ、EIC は監視結果の場所。今回の Run 番号と各パスを記録する。

機器の種類ごとにログ画面（xterm）が開く。Sampler の画面で Ctrl-b を押して離し、w → 上下キー → Enter で面を切り替える。画面が開かないときは端末 A で ./attach.sh Sampler を実行する。Ctrl-b の後に d で端末 A に戻れる。保存状況を確認するときは ./attach.sh MxcrSink を実行する。

### 4　ブラウザで Run を押す

先ほど開いた画面に機器が順に現れる。Service と Instance を両方 all にし、以下の台数がすべて Idle になってから操作する。

Sampler 6、MxcrSink 6、STFB 6、TFB 1、MXTFB 1

① Init Device and Connection を押す。全台が Device Ready になったら次へ。

② Init Task を押す。全台が Ready になったら次へ。

③ Run を1回だけ押す。端末 A で以下を実行する。

```bash
./status.sh
```

plane 0～5 の6行が listening になったら、実機担当者に送信開始を依頼する。送信先は SENSOR_IP、plane0～4 の順に TCP 18880～18884。6番目は TCP 18886（FEM ID 6、表示は L5）に送る。18885 は使用しない。手動で nc は使わない。

端末 A で ./status.sh をもう一度実行する。今回の Run の .mxcr が 00～05 の6か所にあり、送信中に各ファイルのバイト数が増えることを確認する。listening のままの面や、0バイトの面があれば、送信担当者に面番号と送信先を伝える。

TFB のログ画面で sources=6/6 と sent の増加を確認する。表示は最初の32件と以降100件ごと。画面がなければ ./attach.sh TFB で開く。Ctrl-b の後に d で戻る。

18084 のタブで6面のヒット分布が更新されることを確認する。分布が変わらなければ、端末 A の ./status.sh と端末 B のエラーを確認する。

Run 中に Correlations を押す。外部版（--live04）では L0 と L1～L5 の相関を X・Y 別に確認できる。L5 が Inactive のままなら6番目の入力を確認する。L3 × L4 を含む全15組が必要なら、手順2の起動コマンドを ./eic.sh --live-local に替えて従来版を使う。

Tracks を押し、Run ID と Resolved tracks（採用飛跡数）を確認する。外部版には飛跡数や残差の分布が表示される。直近32本の個別の飛跡図は従来版でのみ表示される。

Track monitoring disabled と出たら、その画面のデータには飛跡情報がない。今回の Run ID と端末 B の表示を確認する。古い画面なら再読み込みする。収集中に監視端末を閉じない。

### 5　送信を止め、Web で Stop を押す

実機担当者に送信停止を依頼する。全6面の送信終了を確認し、./status.sh で転送量と下流の処理が落ち着くまで待つ。

Web コントローラーで Stop を1回押し、全台が Ready に戻るまで待つ。端末 B で MXCR MATCH が6面分出てから、LIVE MATCH と VERIFIED Run が出ることを確認する。MXCR MATCH は Sampler の受信量、両系統への転送量、MxcrSink の書き込み量、ファイルサイズの一致を示す。端末 A で次を実行する。

```bash
./status.sh
```

VERIFIED Run の番号と TFB END の failed=0、pending=0 を確認する。WITH DATA LOSS は欠番を検出した状態。failed は破棄、pending は停止時点で揃わなかった TF の件数。omitted は MXTFB が検出した欠番数。欠番数と Run 番号を記録し、完全なデータとして扱わない。6面のファイルサイズと EIC の保存先を記録する。EIC の receiver/reco.jsonl に解析結果がある。1つ目の URL で面どうしの相関を確認する。2つ目は数値を保存するための CSV ファイル。

`http://DAQ_HOST:18084/beam.html`

`http://DAQ_HOST:18084/tiles.csv`

### 6　同じ構成で次の Run を始める

ここで終了する場合は手順7へ進む。続ける場合は端末 A・B を開いたままにする。前の Run の画面を確認し、必要な結果を保存する。受信が空、照合エラー、または VERIFIED Run が出ない場合は次の Run を押さず、責任者に連絡する。

全台が Ready で、Next が前回の番号より1増えたことを確認する。例として Run 53 の次は 54。Service と Instance を両方 all にして Run を1回押す。Init、Reset、端末での再起動は不要。EICrecon の切り替え中はもう一度押さない。端末 A で次を実行する。

```bash
./status.sh
```

Web で全台の Running と、端末 A で新しい Run 番号と plane 0～5 の listening を確認する。確認後に実機担当者へ送信開始を依頼し、監視ページを再読み込みする。新しい EIC のパスを記録する。以後は手順5と6を繰り返す。切り替えエラーが出た場合は送信を始めず、端末 B の表示を責任者に伝える。

### 7　シフト終了時・構成変更時だけ一括終了する

手順5で Stop を押し、照合と監視結果の記録を終えたら、端末 A で次を実行して Apptainer から DAQ PC の通常の端末に戻る。

```bash
exit
```

確認できない項目があれば、エラーとログの場所を記録し、責任者に伝える。監視結果を記録したら、通常は端末 A で次のコマンドを実行する。監視も一緒に終了する。Web で終了する場合は、コマンドの代わりに Ready → Reset Task → Device Ready を確認 → Reset Device → Idle を確認 → End の順に操作する。

```bash
./shutdown-daq.sh
```

コマンドで終了した場合は SHUTDOWN OK を確認する。Web の End を使った場合は数秒待ち、端末 A で ./check.sh を実行して PORTS OK を確認する。BUSY が残ったら再起動せず、表示されたポートを責任者に伝える。一括終了後に立ち上げ直す場合は手順1から始める。

## 実機 05　ARTEMIS と EICrecon で監視・保存

実機の5面 → MosaixBridgeSampler → STFB → TFB → FileSink → ARTEMIS（P0～P4 を使用。P5 は接続しない。）

実機の連続 Run は実装後の静的確認まで。実センサーでの動作は未確認。初回は担当者と一緒に2回の Run で受信・監視・保存を確認する。

同時に TFB → MXTFB → EICrecon にも送り、2つの画面で監視する。

### 1　DAQ PC 上で端末を開く

この端末を A と呼ぶ。一括終了の手順まで端末 A は閉じない。まず次の2行を1行ずつ入力し、毎回 Enter を押す。操作用のブラウザは DAQ PC 上で開く。証明書の警告が出たら操作を止め、シフト責任者に確認する。

```bash
cd /home/spadi/kobayash
./check.sh
```

DAQ_HOST と PORTS OK が出たら、以下の BUSY 対処用の3行は実行せず、「実機からの送信はまだ始めない」へ進む。Avail はディスクの空き容量。

起動前に BUSY が出たら、ポートが使用中。まず ./status.sh と Web 画面で状況を確認する。収集中・他の人が使用中・判断できない場合は終了せず、シフト責任者に確認する。

次の3行は BUSY が出て、自分の前回分だけが残っていると確認できた場合に限る。収集と書き込みが終わってから端末 A で実行する。

```bash
cd /home/spadi/kobayash
./shutdown-daq.sh
./check.sh
```

復旧後は SHUTDOWN OK と PORTS OK を確認する。まだ BUSY なら起動を中止し、表示されたアドレスとポートを責任者に伝える。起動後は Stop を押しても制御用ポートを使うため、BUSY だけを理由に終了しない。

実機からの送信はまだ始めない。5面の送信担当者と開始・終了の合図を決める。この構成は1区間が 50 µs × 12 窓のときに使う。条件が違う場合は責任者に確認する。

### 2　監視用の端末を別に開く

DAQ PC でもう1つ端末 B を開き、次を実行する。Opened JEventSource と表示されたら、この端末を開いたままにする。

```bash
cd /home/spadi/kobayash
./eic.sh --live05
```

端末 B に Live 05 EICrecon plugins と /home/spadi/eic/EICTelescopeOnlineAlignment/build/step1 が表示されることを確認する。従来版を使う場合は、上のコマンドを ./eic.sh --live05-local に替え、Local EICrecon plugins の表示を確認する。端末 C の ARTEMIS の起動手順は共通。端末 B に「EICrecon: Run 60 XY offsets」と出たら、Run 60 の位置補正が選ばれている。端末 C でも「ARTEMIS: Run 60 XY offsets」を確認する。 外部版では Statistics で受信数と処理数を確認する。開始前の Waiting for run statistics は正常。古い画面が残った場合は Ctrl + F5 で再読み込みする。

監視担当者は KEK 内の別 PC（監視が許可されたネットワーク）か DAQ PC のブラウザで次を開く。端末 B は DAQ PC 上で動かしたままにする。収集前はヒット分布が空でよい。

`http://DAQ_HOST:18084/`

さらに端末 C を開き、次を実行する。IsOnline=1 と HTTP server の表示を待つ。

```bash
cd /home/spadi/kobayash
./art-online.sh --live
```

監視用のブラウザで次を別タブに開く。端末 C は DAQ PC 上で動かしたままにする。Waiting はデータ待ち。

`http://DAQ_HOST:5957/tracks/monitor.html?view=tracks`

### 3　端末 A で収集の準備をする

端末 A で1行目を入力して Apptainer に入る。コマンドを入力できるようになったら、2行目の ./init.sh を実行する。

```bash
./container.sh
./init.sh
```

URL が表示されたら、すぐに次のページをブラウザで開く。

`https://DAQ_HOST:18083/daq-webctl.html`

まだ機器の一覧が空でもよい。Next が端末 A の Next Run と一致することを確認する。Auto increment at RUN-Stop にチェックを入れ、今回の Run 番号を記録する。番号は手動で変更しない。端末 B の EIC Run とも一致しなければ、先に進まず責任者に連絡する。画面を開いたまま端末 A に戻り、次を入力する。

```bash
valkey-cli -p 16381 ping
```

PONG が出たら次を実行する。STFB が各面のデータを区切り、TFB が同じ時刻の5面分を1つの時間フレーム（TF）にまとめる。

```bash
./run-hardware.sh mosaix_stfb_tfb_artemis
out=$(cat run/current-daq)
./status.sh
```

DATA は収集データの保存先 /home/spadi/kobayash/data/00/。この構成の 00 は5面分をまとめる保存先。1 Run につき1ファイルができる。DAQ は run/logs/ にある起動日時付きのログフォルダー。監視結果は run/monitor/live/ 以下にある。EIC と ART のパスも確認する。Run 番号と表示されたパスをシフト記録に残す。

機器の種類ごとにログ画面（xterm）が開く。Sampler の画面で Ctrl-b を押して離し、w → 上下キー → Enter で面を切り替える。画面が開かないときは端末 A で ./attach.sh Sampler を実行する。Ctrl-b の後に d で端末 A に戻れる。

### 4　ブラウザで Run を押す

先ほど開いた画面に機器が順に現れる。Service と Instance を両方 all にし、以下の台数がすべて Idle になってから操作する。

Sampler 5、STFB 5、TFB 1、MXTFB 1、FileSink 1

① Init Device and Connection を押す。全台が Device Ready になったら次へ。

② Init Task を押す。全台が Ready になったら次へ。

③ Run を1回だけ押す。端末 A で以下を実行する。

```bash
./status.sh
```

plane 0～4 の5行が listening になったら、実機担当者に送信開始を依頼する。送信先は SENSOR_IP、plane0～4 の順に TCP 18880～18884。手動で nc は使わない。

もう一度 ./status.sh を実行する。各行の右端は転送済みバイト数の概算。listening のままの面があれば、その面の送信先を確認する。

TFB のログ画面で sources=5/5 と sent の増加を確認する。表示は最初の32件と以降100件ごと。画面がなければ ./attach.sh TFB で開く。Ctrl-b の後に d で戻る。

18084 のタブで5面のヒット分布が更新されることを確認する。5957 のタブで面ごとの分布と3次元の飛跡候補も確認する。分布が変わらなければ、端末 A の ./status.sh と端末 B・C のエラーを確認する。 ARTEMIS は5面すべてを通る直線候補を表示する。

Run 中に Correlations を押す。外部版（--live05）では L0 と L1～L4 の相関を X・Y 別に確認できる。L5 の Inactive は正常。L3 × L4 を含む全10組が必要なら、手順2の起動コマンドを ./eic.sh --live05-local に替えて従来版を使う。

Tracks を押し、Run ID と Resolved tracks（採用飛跡数）を確認する。外部版には飛跡数や残差の分布が表示される。直近32本の個別の飛跡図は従来版でのみ表示される。

Track monitoring disabled と出たら、その画面のデータには飛跡情報がない。今回の Run ID と端末 B の表示を確認する。古い画面なら再読み込みする。収集中に監視端末を閉じない。

### 5　送信を止め、Web で Stop を押す

実機担当者に送信停止を依頼する。全5面の送信終了を確認し、./status.sh で転送量と下流の処理が落ち着くまで待つ。

Web コントローラーの Stop を1回押し、全台が Ready に戻るまで待つ。端末 B で自動照合が始まる。LIVE MATCH と FileSink / DQM MATCH に続いて VERIFIED Run と今回の番号が表示されることを確認する。端末 A で次を実行する。

```bash
./status.sh
```

VERIFIED Run の番号と、TFB END の failed=0 と pending=0 を確認する。EIC の保存先には receiver/reco.jsonl がある。Run 44 の例では data/00/run000044.dat が収集データで、ART の stream.tf は監視用の照合データ。今回の Run 番号と表示されたパスを記録する。1つ目の URL で面どうしの相関を確認する。2つ目は数値を保存するための CSV ファイル。

`http://DAQ_HOST:18084/beam.html`

`http://DAQ_HOST:18084/tiles.csv`

### 6　同じ構成で次の Run を始める

ここで終了する場合は手順7へ進む。続ける場合は端末 A・B・C を開いたままにする。前の Run の画面を確認し、必要な結果を保存する。受信が空、照合エラー、または VERIFIED Run が出ない場合は次の Run を押さず、責任者に連絡する。

全台が Ready で、Next が前回の番号より1増えたことを確認する。例として Run 53 の次は 54。Service と Instance を両方 all にして Run を1回押す。Init、Reset、端末での再起動は不要。EICrecon と ARTEMIS の切り替え中はもう一度押さない。端末 A で次を実行する。

```bash
./status.sh
```

Web で全台の Running と、端末 A で新しい Run 番号と plane 0～4 の listening を確認する。確認後に実機担当者へ送信開始を依頼し、監視ページを再読み込みする。新しい EIC と ART のパスを記録する。以後は手順5と6を繰り返す。切り替えエラーが出た場合は送信を始めず、端末 B・C の表示を責任者に伝える。

### 7　シフト終了時・構成変更時だけ一括終了する

手順5で Stop を押し、照合と監視結果の記録を終えたら、端末 A で次を実行して Apptainer から DAQ PC の通常の端末に戻る。

```bash
exit
```

確認できない項目があれば、エラーとログの場所を記録し、責任者に伝える。監視結果を記録したら、通常は端末 A で次のコマンドを実行する。監視も一緒に終了する。Web で終了する場合は、コマンドの代わりに Ready → Reset Task → Device Ready を確認 → Reset Device → Idle を確認 → End の順に操作する。

```bash
./shutdown-daq.sh
```

コマンドで終了した場合は SHUTDOWN OK を確認する。Web の End を使った場合は数秒待ち、端末 A で ./check.sh を実行して PORTS OK を確認する。BUSY が残ったら再起動せず、表示されたポートを責任者に伝える。一括終了後に立ち上げ直す場合は手順1から始める。

## 実機 06　5面の実機データを RCNP の EICrecon で監視

実機5面 → MosaixBridgeSampler → STFB → TFB → MXTFB（ここまで DAQ_HOST）→ 専用ネットワーク → EICrecon（RCNP の RCNP_HOST、TCP 20570）（P0～P4 を使用。P5 は接続しない。）

DAQ PC に収集ファイルは残らない。KEK と RCNP の間の通信は未試験。初回は下の準備を済ませ、再生 06 で受信を確認する。

初回のみ　RCNP に受信環境を用意する

RCNP_HOST に ~/mosaix-rcnp-06 が設定済みなら手順1へ進む。初回は DAQ_HOST の通常の端末で次の3行を実行する。RCNP のユーザー名を入力し、2ファイルの転送が完了するまで待つ。

```bash
cd /home/spadi/kobayash/rcnp/releases/20261219-20570
read -rp "RCNP username > " U
scp mosaix-rcnp-06.tar mosaix-rcnp-06.tar.sha256 "$U@RCNP_HOST:~/"
```

RCNP_HOST の端末 B で次を実行する。Apptainer、Python 3、ss、tar のパスと IP RCNP_IP を確認する。展開用に約5 GB と解析結果用の空き容量が必要。

```bash
command -v apptainer python3 ss tar
ip -4 addr show
df -h ~
( set -e; umask 077; cd ~; sha256sum -c mosaix-rcnp-06.tar.sha256; mkdir mosaix-rcnp-06; cd mosaix-rcnp-06; tar -xf ~/mosaix-rcnp-06.tar; test -x eicrecon-rcnp.sh; test -s opt/eic.sif ) && echo RCNP-SETUP-OK
```

RCNP-SETUP-OK が出たら手順1へ進む。既存のディレクトリがある場合は上書きせず、使用中の版を担当者に確認する。

### 1　DAQ PC 上で端末を開く

この端末を A と呼ぶ。一括終了の手順まで端末 A は閉じない。まず次の2行を1行ずつ入力し、毎回 Enter を押す。ブラウザは DAQ PC 上で開く。証明書の警告が出たら操作を止め、シフト責任者に確認する。

```bash
cd /home/spadi/kobayash
./check.sh
```

DAQ_HOST と PORTS OK が出たら、以下の BUSY 対処用の3行は実行せず、「実機からの送信はまだ始めない」へ進む。Avail はディスクの空き容量。

起動前に BUSY が出たら、ポートが使用中。まず ./status.sh と Web 画面で状況を確認する。収集中・他の人が使用中・判断できない場合は終了せず、シフト責任者に確認する。

次の3行は BUSY が出て、自分の前回分だけが残っていると確認できた場合に限る。収集と書き込みが終わってから端末 A で実行する。

```bash
cd /home/spadi/kobayash
./shutdown-daq.sh
./check.sh
```

復旧後は SHUTDOWN OK と PORTS OK を確認する。まだ BUSY なら起動を中止し、表示されたアドレスとポートを責任者に伝える。起動後は Stop を押しても制御用ポートを使うため、BUSY だけを理由に終了しない。

実機からの送信はまだ始めない。5面の送信担当者と開始・終了の合図を決める。

### 2　端末 A で収集の準備をする

端末 A で1行目を入力して Apptainer に入る。コマンドを入力できるようになったら、2行目の ./init.sh を実行する。

```bash
./container.sh
./init.sh
```

URL が表示されたら、すぐに次のページをブラウザで開く。

`https://DAQ_HOST:18083/daq-webctl.html`

まだ機器の一覧が空でもよい。Next が端末 A の Next Run と一致することを確認する。Auto increment at RUN-Stop にチェックを入れ、今回の Run 番号を記録する。番号は手動で変更しない。画面を開いたまま端末 A に戻り、次を入力する。

```bash
valkey-cli -p 16381 ping
```

### 3　RCNP の RCNP_HOST で EICrecon を起動する

端末 A に PONG と表示されたら、RCNP_HOST の端末 B で次の3行を実行する。2行目では DAQ PC の Web コントローラーに表示された Next の番号を入力し、Enter を押す。Valkey と Web コントローラーは DAQ_HOST だけで動かす。

```bash
cd ~/mosaix-rcnp-06
read -rp "Next Run > " N
./eicrecon-rcnp.sh live "$N" RCNP_IP 20570
```

端末 B に RCNP READY Run が出たら、番号が Next と一致し、受信先が tcp://RCNP_IP:20570 であることを確認する。直後に表示された ./rcnp-ready.sh live で始まる1行を、番号を変えずに端末 A で実行する。DAQ PC では接続先に RCNP_HOST を使う。RCNP selected と今回の番号が出たら次に進む。端末 B は開いたままにする。

### 4　端末 A で DAQ を起動し、Web で Run を開始する

```bash
./run-hardware.sh mosaix_stfb_tfb_rcnp
out=$(cat run/current-daq)
./status.sh
```

Web で Service と Instance を両方 all にし、Sampler 5、STFB 5、TFB 1、MXTFB 1 の計12台が Idle になるまで待つ。EICrecon は端末 B で管理する。

① Init Device and Connection を押す。全台が Device Ready になったら次へ。

② Init Task を押す。全台が Ready になったら次へ。

③ Run を1回押す。全12台が Running になったことを確認し、端末 A で次を実行する。

```bash
./status.sh
```

plane 0～4 がすべて listening になったら送信を依頼する。送信先は SENSOR_IP の TCP 18880～18884。5面の受信と Live accepted の増加を確認する。

TFB の xterm で sources=5/5 と sent の増加を確認する。DAQ PC のブラウザで下のページを開く。RCNP の受信機上では http://localhost:8084/ でも確認できる。画面が開いても件数が増えなければ、MXTFB の Live accepted と端末 B の受信ログを確認する。

`http://RCNP_HOST:8084/`

RCNP に更新版の受信パッケージを展開してから使う。Run 中は Correlations を押す。L0～L4 の全10組、計20枚が並ぶ。L5 の Inactive は正常。各組の左が X、右が Y の相関。L3 と L4 を見るときは L3 × L4 までスクロールし、図を押して拡大する。

Tracks を押し、Run ID と Resolved tracks（採用飛跡数）を確認する。飛跡が採用されると、橙の点が測定位置、緑の線が ACTS のフィット位置として X・Y 別に表示される。Pause を押すと画面を固定できる。直近32本から飛跡を選び、Resume で自動更新に戻す。0本の場合は飛跡図が空でよい。

### 5　送信終了後に Web で Stop を押し、両方の結果を照合する

実機担当者に送信停止を依頼する。5面すべての送信が終わり、TFB と MXTFB の処理が追いついたことを確認する。RCNP の応答が遅いときは送信を止めて待つ。

Web で Stop を1回押す。全12台が Ready に戻ったら、端末 A で次を実行する。

```bash
./status.sh
```

TFB END の failed=0、pending=0 を確認する。MXTFB EOS ACK TF の件数と、端末 B の RCNP VERIFIED Run に続く Run 番号・TF 件数を照合する。TF 件数は1以上で、TFB の sent より1少ない。一致しない場合や ACK のタイムアウト時は次の Run に進まず、両端のログを責任者に伝える。

端末 B の RCNP RESULTS に表示される保存先を記録する。Run 44 の例は RCNP の ~/mosaix-rcnp-06/run/live/run000044/。監視画面を確認し終えたら、端末 B で Enter を押して RCNP の監視を終了する。

### 6　同じ構成で次の Run を始める

Web の Next が前回より1増え、全12台が Ready であることを確認する。RCNP_HOST の端末 B で次のコマンドを実行し、新しい Next の番号を入力する。

```bash
read -rp "Next Run > " N && ./eicrecon-rcnp.sh live "$N" RCNP_IP 20570
```

新しい RCNP READY Run の番号が Next と一致したら、今回表示された ./rcnp-ready.sh の1行を端末 A で実行する。RCNP selected を確認して手順4の③から繰り返す。端末 A の DAQ 起動と Init は初回だけ。

### 7　シフト終了時・構成変更時に一括終了する

手順5で Stop と照合を終え、端末 B の監視を終了した後、端末 A で以下を1行ずつ実行する。SHUTDOWN OK を確認する。

```bash
exit
./shutdown-daq.sh
```

## 実機 07　MOSAIX 5面と TLU を同時に別ファイルへ保存

MOSAIX 5面 → Sampler → STFB → TFB → FileSink。TLU → TLUSampler → TLUFileSink。TLU は TFB に入らない。同じ Run 番号で保存するが、イベントごとの対応付けは行わない。（P0～P4 を使用。P5 は接続しない。）

初回は実機担当者と一緒に確認する。実機接続と連続 Run は未試験。TLU の TLU_IP が TCP 24 で接続を受け付け、別の DAQ が使っていないことを担当者に確認する。Run を押すと DAQ PC から接続する。TLU の設定やトリガー発生の操作は担当者が行う。

### 1　DAQ PC 上で端末を開く

この端末を A と呼ぶ。一括終了の手順まで端末 A は閉じない。まず次の2行を1行ずつ入力し、毎回 Enter を押す。ブラウザは DAQ PC 上で開く。証明書の警告が出たら操作を止め、シフト責任者に確認する。

```bash
cd /home/spadi/kobayash
./check.sh
```

DAQ_HOST と PORTS OK が出たら、以下の BUSY 対処用の3行は実行せず、「実機からの送信はまだ始めない」へ進む。Avail はディスクの空き容量。

起動前に BUSY が出たら、ポートが使用中。まず ./status.sh と Web 画面で状況を確認する。収集中・他の人が使用中・判断できない場合は終了せず、シフト責任者に確認する。

次の3行は BUSY が出て、自分の前回分だけが残っていると確認できた場合に限る。収集と書き込みが終わってから端末 A で実行する。

```bash
cd /home/spadi/kobayash
./shutdown-daq.sh
./check.sh
```

復旧後は SHUTDOWN OK と PORTS OK を確認する。まだ BUSY なら起動を中止し、表示されたアドレスとポートを責任者に伝える。起動後は Stop を押しても制御用ポートを使うため、BUSY だけを理由に終了しない。

5面と TLU の担当者と開始・停止の合図を決める。送信はまだ始めない。

### 2　端末 A で収集の準備をする

端末 A で1行目を入力して Apptainer に入る。コマンドを入力できるようになったら、2行目の ./init.sh を実行する。

```bash
./container.sh
./init.sh
```

URL が表示されたら、すぐに次のページをブラウザで開く。

`https://DAQ_HOST:18083/daq-webctl.html`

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

### 3　ブラウザで Run を押す

先ほど開いた画面に機器が順に現れる。Service と Instance を両方 all にし、以下の台数がすべて Idle になってから操作する。

Sampler 5、STFB 5、TFB 1、FileSink 1、TLUSampler 1、TLUFileSink 1 の計14台。

① Init Device and Connection を押す。全台が Device Ready になったら次へ。

② Init Task を押す。全台が Ready になったら次へ。

③ Run を1回だけ押す。端末 A で以下を実行する。

```bash
./status.sh
```

全14台が Running になり、plane 0～4 が listening、TLUSampler が Client connected to TLU_IP:24 または転送済みになったことを確認する。接続エラーがあれば送信を始めず責任者に連絡する。

5面の担当者に SENSOR_IP の TCP 18880～18884 へ面番号順に送信を依頼し、TLU 担当者に送信開始を依頼する。./status.sh で5面の受信と TLU の forwarded、saved が正の値になることを確認する。表示は最初の1件と以降100件ごとに更新される。

TFB のログ画面で sources=5/5 と sent の増加を確認する。表示は最初の32件と以降100件ごと。画面がなければ ./attach.sh TFB で開く。Ctrl-b の後に d で戻る。

### 4　送信を止め、Web で Stop を押す

担当者にトリガーとデータ送信の停止を依頼する。全5面と TLU の送信が終わり、./status.sh の転送量と下流の処理が落ち着くまで待つ。

Web コントローラー（18083）の Stop を1回押す。全台が Ready に戻るまで待つ。端末 A で次を実行し、記録した Run 番号のファイルだけを確認する。

```bash
./status.sh
ls -l data/00/run*.dat data/01/run*.mxcr
```

Run 44 の例では 00/run000044.dat が608バイトを超え、TFB END が failed=0、pending=0 であることを確認する。01/run000044.mxcr のサイズが0より大きく、TLUSampler の forwarded と TLUFileSink の saved の最終値の両方に一致することを確認する。拡張子 .mxcr は TLU の受信バイト列をそのまま保存したファイルを示す。欠落や不一致があれば次の Run を始めず責任者に連絡する。

### 5　同じ構成で次の Run を始める

全台が Ready になり、Next が前回より1増えたことを確認する。例として Run 44 の次は 45。番号が変わらなければ Get で再確認し、重複していたら Run は押さない。

そのまま Run を1回押す。Init、Reset、端末での再起動は不要。端末 A で次を実行する。

```bash
./status.sh
```

TLU は Run ごとに再接続する。手順3の Run を押した直後の確認に戻り、5面と TLU の接続を確認してから送信を依頼する。以後は手順4と5を繰り返す。

### 6　シフト終了時・構成変更時だけ一括終了する

手順4で Stop を押して保存を確認した後にだけ行う。次の Run を続ける場合は手順5へ戻る。端末 A で次を入力し、Apptainer から DAQ PC の通常の端末に戻る。

```bash
exit
```

通常は端末 A で次のコマンドを実行する。Web で終了する場合は、コマンドの代わりに Ready → Reset Task → Device Ready を確認 → Reset Device → Idle を確認 → End の順に操作する。

```bash
./shutdown-daq.sh
```

コマンドで終了した場合は SHUTDOWN OK を確認する。Web の End を使った場合は数秒待ち、端末 A で ./check.sh を実行して PORTS OK を確認する。BUSY が残ったら再起動せず、表示されたポートを責任者に伝える。構成を変更するときは、新しい構成の手順1から始める。

## 再生 01　各面のデータを MXCR 形式で保存

MXCR File → nc → MosaixBridgeSampler → MxcrSink

### 1　DAQ PC 上で端末を開く

この端末を A と呼ぶ。一括終了の手順まで端末 A は閉じない。まず次の2行を1行ずつ入力し、毎回 Enter を押す。ブラウザは DAQ PC 上で開く。証明書の警告が出たら操作を止め、シフト責任者に確認する。

```bash
cd /home/spadi/kobayash
./check.sh
```

DAQ_HOST と PORTS OK が出たら、以下の BUSY 対処用の3行は実行せず、「保存済みの6ファイルを使う」へ進む。Avail はディスクの空き容量。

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

### 2　端末 A で再生の準備をする

端末 A で1行目を入力して Apptainer に入る。コマンドを入力できるようになったら、2行目の ./init.sh を実行する。

```bash
./container.sh
./init.sh
```

URL が表示されたら、すぐに次のページをブラウザで開く。

`https://DAQ_HOST:18083/daq-webctl.html`

まだ機器の一覧が空でもよい。Next が端末 A の Next Run と一致することを確認する。Auto increment at RUN-Stop にチェックを入れ、今回の Run 番号を記録する。番号は手動で変更しない。画面を開いたまま端末 A に戻り、次を入力する。

```bash
valkey-cli -p 16381 ping
```

PONG が出たら次を実行する。

```bash
export DAQ_CONFIG=mosaix_mxcr
./topology.sh
./mq-param.sh
./run-replay.sh
out=$(cat run/current-daq)
./status.sh
```

DATA は収集データの保存先 /home/spadi/kobayash/replay/data/。00～05 は面番号。DAQ は run/logs/ にある起動日時付きのログフォルダー。Run 番号と表示されたパスをシフト記録に残す。

機器の種類ごとにログ画面（xterm）が開く。Sampler の画面で Ctrl-b を押して離し、w → 上下キー → Enter で面を切り替える。画面が開かないときは端末 A で ./attach.sh Sampler を実行する。Ctrl-b の後に d で端末 A に戻れる。

### 3　ブラウザで Run を押す

先ほど開いた画面に機器が順に現れる。Service と Instance を両方 all にし、以下の台数がすべて Idle になってから操作する。

Sampler 6、MxcrSink 6

① Init Device and Connection を押す。全台が Device Ready になったら次へ。

② Init Task を押す。全台が Ready になったら次へ。

③ Run を1回押す。6台の Sampler が待ち受けを始めると、nc が保存済みの6ファイルを自動送信する。端末 A で次を実行する。

```bash
./status.sh
```

nc completed Run の後ろが今回の Run 番号であることを確認する。前回の番号が表示されていたら数秒後に ./status.sh を実行する。nc failed が出たら再送せず、端末 A で cat "$out/nc.log" を実行して責任者に伝える。

### 4　送信完了を確認し、Web で Stop を押す

端末 A で ./status.sh を数秒おきに実行する。今回の Run 番号で nc completed が出て、plane 0～5 の6行に転送バイト数が表示され、今回の出力サイズが増えなくなったら次へ進む。

Web コントローラー（18083）の Stop を1回押す。全台が Ready に戻るまで待つ。端末 A で次を実行し、記録した Run 番号のファイルだけを確認する。

```bash
./status.sh
ls -lh replay/data/0[0-5]/run*.mxcr
```

一覧には過去の Run も含まれる。今回の Run 番号で 00～05 に各1ファイルあることを確認し、次のコマンドで入力と照合する。

```bash
python3 verify6.py "$out" 1
```

Checking Run の番号が今回の Run と一致し、0～5 の6行に MATCH が出れば成功。結果を記録し、繰り返す場合は手順5へ、終了する場合は手順6へ進む。番号違い、エラー、欠けた行があれば次の Run は押さず、ログの場所と結果を責任者に伝える。

### 5　同じデータを次の Run で再生する

端末 A と Web 画面を開いたままにする。全台が Ready になり、Next が前回より1増えたことを確認する。例として Run 44 の次は 45。番号が変わらなければ Get で再確認し、変わらない場合は Run を押さない。

新しい番号を記録し、Web の Run を1回押す。同じ6ファイルが自動で送られ、新しい番号で保存される。Init、Reset、端末での再起動は不要。端末 A で ./status.sh を実行し、手順4に戻る。

### 6　再生を終了する場合だけ一括終了する

手順4で Stop を押し、照合を終えてから、端末 A で次を入力する。Apptainer を抜けて DAQ PC の通常の端末に戻る。

```bash
exit
```

通常は端末 A で次のコマンドを実行する。Web で終了する場合は、コマンドの代わりに Ready → Reset Task → Device Ready を確認 → Reset Device → Idle を確認 → End の順に操作する。

```bash
./shutdown-daq.sh
```

コマンドで終了した場合は SHUTDOWN OK を確認する。Web の End を使った場合は数秒待ち、端末 A で ./check.sh を実行して PORTS OK を確認する。BUSY が残ったら再起動せず、表示されたポートを責任者に伝える。一括終了した後に再び起動するときは手順1から始める。

## 再生 02　各面のデータを FileSink 形式で保存

MXCR File → nc → MosaixBridgeSampler → FileSink

### 1　DAQ PC 上で端末を開く

この端末を A と呼ぶ。一括終了の手順まで端末 A は閉じない。まず次の2行を1行ずつ入力し、毎回 Enter を押す。ブラウザは DAQ PC 上で開く。証明書の警告が出たら操作を止め、シフト責任者に確認する。

```bash
cd /home/spadi/kobayash
./check.sh
```

DAQ_HOST と PORTS OK が出たら、以下の BUSY 対処用の3行は実行せず、「保存済みの6ファイルを使う」へ進む。Avail はディスクの空き容量。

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

### 2　端末 A で再生の準備をする

端末 A で1行目を入力して Apptainer に入る。コマンドを入力できるようになったら、2行目の ./init.sh を実行する。

```bash
./container.sh
./init.sh
```

URL が表示されたら、すぐに次のページをブラウザで開く。

`https://DAQ_HOST:18083/daq-webctl.html`

まだ機器の一覧が空でもよい。Next が端末 A の Next Run と一致することを確認する。Auto increment at RUN-Stop にチェックを入れ、今回の Run 番号を記録する。番号は手動で変更しない。画面を開いたまま端末 A に戻り、次を入力する。

```bash
valkey-cli -p 16381 ping
```

PONG が出たら次を実行する。

```bash
export DAQ_CONFIG=mosaix_file
./topology.sh
./mq-param.sh
./run-replay.sh
out=$(cat run/current-daq)
./status.sh
```

DATA は収集データの保存先 /home/spadi/kobayash/replay/data/。00～05 は面番号。DAQ は run/logs/ にある起動日時付きのログフォルダー。Run 番号と表示されたパスをシフト記録に残す。

機器の種類ごとにログ画面（xterm）が開く。Sampler の画面で Ctrl-b を押して離し、w → 上下キー → Enter で面を切り替える。画面が開かないときは端末 A で ./attach.sh Sampler を実行する。Ctrl-b の後に d で端末 A に戻れる。

### 3　ブラウザで Run を押す

先ほど開いた画面に機器が順に現れる。Service と Instance を両方 all にし、以下の台数がすべて Idle になってから操作する。

Sampler 6、FileSink 6

① Init Device and Connection を押す。全台が Device Ready になったら次へ。

② Init Task を押す。全台が Ready になったら次へ。

③ Run を1回押す。6台の Sampler が待ち受けを始めると、nc が保存済みの6ファイルを自動送信する。端末 A で次を実行する。

```bash
./status.sh
```

nc completed Run の後ろが今回の Run 番号であることを確認する。前回の番号が表示されていたら数秒後に ./status.sh を実行する。nc failed が出たら再送せず、端末 A で cat "$out/nc.log" を実行して責任者に伝える。

### 4　送信完了を確認し、Web で Stop を押す

端末 A で ./status.sh を数秒おきに実行する。今回の Run 番号で nc completed が出て、plane 0～5 の6行に転送バイト数が表示され、今回の出力サイズが増えなくなったら次へ進む。

Web コントローラー（18083）の Stop を1回押す。全台が Ready に戻るまで待つ。端末 A で次を実行し、記録した Run 番号のファイルだけを確認する。

```bash
./status.sh
ls -lh replay/data/0[0-5]/run*.dat
```

一覧には過去の Run も含まれる。今回の Run 番号で 00～05 に各1ファイルあることを確認し、次のコマンドで入力と照合する。

```bash
python3 verify6.py "$out" 2
```

Checking Run の番号が今回の Run と一致し、0～5 の6行に MATCH が出れば成功。結果を記録し、繰り返す場合は手順5へ、終了する場合は手順6へ進む。番号違い、エラー、欠けた行があれば次の Run は押さず、ログの場所と結果を責任者に伝える。

### 5　同じデータを次の Run で再生する

端末 A と Web 画面を開いたままにする。全台が Ready になり、Next が前回より1増えたことを確認する。例として Run 44 の次は 45。番号が変わらなければ Get で再確認し、変わらない場合は Run を押さない。

新しい番号を記録し、Web の Run を1回押す。同じ6ファイルが自動で送られ、新しい番号で保存される。Init、Reset、端末での再起動は不要。端末 A で ./status.sh を実行し、手順4に戻る。

### 6　再生を終了する場合だけ一括終了する

手順4で Stop を押し、照合を終えてから、端末 A で次を入力する。Apptainer を抜けて DAQ PC の通常の端末に戻る。

```bash
exit
```

通常は端末 A で次のコマンドを実行する。Web で終了する場合は、コマンドの代わりに Ready → Reset Task → Device Ready を確認 → Reset Device → Idle を確認 → End の順に操作する。

```bash
./shutdown-daq.sh
```

コマンドで終了した場合は SHUTDOWN OK を確認する。Web の End を使った場合は数秒待ち、端末 A で ./check.sh を実行して PORTS OK を確認する。BUSY が残ったら再起動せず、表示されたポートを責任者に伝える。一括終了した後に再び起動するときは手順1から始める。

## 再生 03　6面を時間ごとにまとめて保存

MXCR File → nc → MosaixBridgeSampler → STFB → TFB → FileSink

### 1　DAQ PC 上で端末を開く

この端末を A と呼ぶ。一括終了の手順まで端末 A は閉じない。まず次の2行を1行ずつ入力し、毎回 Enter を押す。ブラウザは DAQ PC 上で開く。証明書の警告が出たら操作を止め、シフト責任者に確認する。

```bash
cd /home/spadi/kobayash
./check.sh
```

DAQ_HOST と PORTS OK が出たら、以下の BUSY 対処用の3行は実行せず、「保存済みの6ファイルを使う」へ進む。Avail はディスクの空き容量。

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

### 2　端末 A で再生の準備をする

端末 A で1行目を入力して Apptainer に入る。コマンドを入力できるようになったら、2行目の ./init.sh を実行する。

```bash
./container.sh
./init.sh
```

URL が表示されたら、すぐに次のページをブラウザで開く。

`https://DAQ_HOST:18083/daq-webctl.html`

まだ機器の一覧が空でもよい。Next が端末 A の Next Run と一致することを確認する。Auto increment at RUN-Stop にチェックを入れ、今回の Run 番号を記録する。番号は手動で変更しない。画面を開いたまま端末 A に戻り、次を入力する。

```bash
valkey-cli -p 16381 ping
```

PONG が出たら次を実行する。STFB が各面のデータを区切り、TFB が同じ時刻の6面分を1つの時間フレーム（TF）にまとめる。

```bash
export DAQ_CONFIG=mosaix_stfb_tfb_file
./topology.sh
./mq-param.sh
./run-replay.sh
out=$(cat run/current-daq)
./status.sh
```

DATA は収集データの保存先 /home/spadi/kobayash/replay/data/00/。この構成の 00 は6面分をまとめる保存先。1 Run につき1ファイルができる。DAQ は run/logs/ にある起動日時付きのログフォルダー。Run 番号と表示されたパスをシフト記録に残す。

機器の種類ごとにログ画面（xterm）が開く。Sampler の画面で Ctrl-b を押して離し、w → 上下キー → Enter で面を切り替える。画面が開かないときは端末 A で ./attach.sh Sampler を実行する。Ctrl-b の後に d で端末 A に戻れる。

### 3　ブラウザで Run を押す

先ほど開いた画面に機器が順に現れる。Service と Instance を両方 all にし、以下の台数がすべて Idle になってから操作する。

Sampler 6、STFB 6、TFB 1、FileSink 1

① Init Device and Connection を押す。全台が Device Ready になったら次へ。

② Init Task を押す。全台が Ready になったら次へ。

③ Run を1回押す。6台の Sampler が待ち受けを始めると、nc が保存済みの6ファイルを自動送信する。端末 A で次を実行する。

```bash
./status.sh
```

nc completed Run の後ろが今回の Run 番号であることを確認する。前回の番号が表示されていたら数秒後に ./status.sh を実行する。nc failed が出たら再送せず、端末 A で cat "$out/nc.log" を実行して責任者に伝える。

TFB のログ画面で sources=6/6 と sent の増加を確認する。表示は最初の32件と以降100件ごと。画面がなければ ./attach.sh TFB で開く。Ctrl-b の後に d で戻る。

### 4　送信完了を確認し、Web で Stop を押す

端末 A で ./status.sh を数秒おきに実行する。今回の Run 番号で nc completed が出て、plane 0～5 の6行に転送バイト数が表示され、TFB の送信数と今回の出力サイズが増えなくなったら次へ進む。

Web コントローラー（18083）の Stop を1回押す。全台が Ready に戻るまで待つ。端末 A で次を実行し、記録した Run 番号のファイルだけを確認する。

```bash
./status.sh
ls -lh replay/data/00/run*.dat
```

今回の Run 番号の .dat ファイルと、TFB END の failed=0、pending=0 を確認する。次のコマンドで6面分のデータを入力と照合する。

```bash
python3 verify6.py "$out" 3
```

Checking Run の番号が今回の Run と一致し、0～5 の6行に MATCH が出れば成功。結果を記録し、繰り返す場合は手順5へ、終了する場合は手順6へ進む。番号違い、エラー、欠けた行があれば次の Run は押さず、ログの場所と結果を責任者に伝える。

### 5　同じデータを次の Run で再生する

端末 A と Web 画面を開いたままにする。全台が Ready になり、Next が前回より1増えたことを確認する。例として Run 44 の次は 45。番号が変わらなければ Get で再確認し、変わらない場合は Run を押さない。

新しい番号を記録し、Web の Run を1回押す。同じ6ファイルが自動で送られ、新しい番号で保存される。Init、Reset、端末での再起動は不要。端末 A で ./status.sh を実行し、手順4に戻る。

### 6　再生を終了する場合だけ一括終了する

手順4で Stop を押し、照合を終えてから、端末 A で次を入力する。Apptainer を抜けて DAQ PC の通常の端末に戻る。

```bash
exit
```

通常は端末 A で次のコマンドを実行する。Web で終了する場合は、コマンドの代わりに Ready → Reset Task → Device Ready を確認 → Reset Device → Idle を確認 → End の順に操作する。

```bash
./shutdown-daq.sh
```

コマンドで終了した場合は SHUTDOWN OK を確認する。Web の End を使った場合は数秒待ち、端末 A で ./check.sh を実行して PORTS OK を確認する。BUSY が残ったら再起動せず、表示されたポートを責任者に伝える。一括終了した後に再び起動するときは手順1から始める。

## 再生 04　Run 60 のデータを EICrecon で監視する

Run 60 の MXCR → nc → MosaixBridgeSampler → STFB → TFB → MXTFB → EICrecon

### 1　DAQ PC 上で端末を開く

この端末を A と呼ぶ。一括終了の手順まで端末 A は閉じない。まず次の2行を1行ずつ入力し、毎回 Enter を押す。操作用のブラウザは DAQ PC 上で開く。証明書の警告が出たら操作を止め、シフト責任者に確認する。

```bash
cd /home/spadi/kobayash
./check.sh
```

DAQ_HOST と PORTS OK が出たら、以下の BUSY 対処用の3行は実行せず、「保存済みの6ファイルを使う」へ進む。Avail はディスクの空き容量。

起動前に BUSY が出たら、ポートが使用中。まず ./status.sh と Web 画面で状況を確認する。収集中・他の人が使用中・判断できない場合は終了せず、シフト責任者に確認する。

次の3行は BUSY が出て、自分の前回分だけが残っていると確認できた場合に限る。収集と書き込みが終わってから端末 A で実行する。

```bash
cd /home/spadi/kobayash
./shutdown-daq.sh
./check.sh
```

復旧後は SHUTDOWN OK と PORTS OK を確認する。まだ BUSY なら起動を中止し、表示されたアドレスとポートを責任者に伝える。起動後は Stop を押しても制御用ポートを使うため、BUSY だけを理由に終了しない。

実機 01 で保存した Run 60 の Trigger ID 25001～38000 を使い、13,000区間を再生する。Web の Next は今回の再生に使う新しい番号。60 に戻さない。次の合計が 324071394 バイトなら進む。

```bash
wc -c run/replay04-run000060-13000/plane{0..5}.mxcr
```

### 2　監視用の端末を別に開く

DAQ PC でもう1つ端末 B を開き、次を実行する。Opened JEventSource と表示されたら、この端末を開いたままにする。

```bash
cd /home/spadi/kobayash
./eic.sh
```

端末 B に「EICrecon: Run 60 XY offsets」と出たら、Run 60 の位置補正が選ばれている。

監視担当者は KEK 内の別 PC（監視が許可されたネットワーク）か DAQ PC のブラウザで次を開く。端末 B は DAQ PC 上で動かしたままにする。収集前はヒット分布が空でよい。

`http://DAQ_HOST:18084/`

### 3　端末 A で再生の準備をする

端末 A で1行目を入力して Apptainer に入る。コマンドを入力できるようになったら、2行目の ./init.sh を実行する。

```bash
./container.sh
./init.sh
```

URL が表示されたら、すぐに次のページをブラウザで開く。

`https://DAQ_HOST:18083/daq-webctl.html`

まだ機器の一覧が空でもよい。Next が端末 A の Next Run と一致することを確認する。Auto increment at RUN-Stop にチェックを入れ、今回の Run 番号を記録する。番号は手動で変更しない。端末 B の EIC Run とも一致しなければ、先に進まず責任者に連絡する。画面を開いたまま端末 A に戻り、次を入力する。

```bash
valkey-cli -p 16381 ping
```

PONG が出たら次を実行する。STFB が各面のデータを区切り、TFB が同じ時刻の6面分を1つの時間フレーム（TF）にまとめる。

```bash
export DAQ_CONFIG=mosaix_stfb_tfb_mxtfb_eicrecon
./topology.sh
./mq-param.sh
./run-replay.sh
out=$(cat run/current-daq)
./status.sh
```

04 は監視専用で、収集データは保存しない。DAQ は run/logs/ にある起動日時付きのログフォルダー。監視結果は run/monitor/replay/ 以下にある。EIC のパスも確認する。Run 番号と表示されたパスをシフト記録に残す。

機器の種類ごとにログ画面（xterm）が開く。Sampler の画面で Ctrl-b を押して離し、w → 上下キー → Enter で面を切り替える。画面が開かないときは端末 A で ./attach.sh Sampler を実行する。Ctrl-b の後に d で端末 A に戻れる。

### 4　ブラウザで Run を押す

先ほど開いた画面に機器が順に現れる。Service と Instance を両方 all にし、以下の台数がすべて Idle になってから操作する。

Sampler 6、STFB 6、TFB 1、MXTFB 1

① Init Device and Connection を押す。全台が Device Ready になったら次へ。

② Init Task を押す。全台が Ready になったら次へ。

③ Run を1回押す。6台の Sampler が待ち受けを始めると、nc が保存済みの6ファイルを Run ごとに1回送信する。端末 A で次を実行する。

```bash
./status.sh
```

nc completed と6面のバイト数を確認する。まだ表示されなければ数秒後に ./status.sh を再実行する。送信エラーが疑われる場合は端末 A で cat "$out/nc.log" を実行し、表示を責任者に伝える。送信を終えた Sampler は先に Ready に戻ることがある。

TFB のログ画面で sources=6/6 と sent の増加を確認する。表示は最初の32件と以降100件ごと。画面がなければ ./attach.sh TFB で開く。Ctrl-b の後に d で戻る。

18084 のタブで6面のヒット分布が更新されることを確認する。分布が変わらなければ、端末 A の ./status.sh と端末 B のエラーを確認する。

Run 中は Correlations を押す。L0～L5 の全15組、計30枚が並ぶ。各組の左が X、右が Y の相関。L3 と L4 を見るときは L3 × L4 までスクロールし、図を押して拡大する。

Tracks を押し、Run ID と Resolved tracks（採用飛跡数）を確認する。飛跡が採用されると、橙の点が測定位置、緑の線が ACTS のフィット位置として X・Y 別に表示される。Pause を押すと画面を固定できる。直近32本から飛跡を選び、Resume で自動更新に戻す。0本の場合は飛跡図が空でよい。

Track monitoring disabled と出たら、その画面のデータには飛跡情報がない。今回の Run ID と端末 B の表示を確認する。古い画面なら再読み込みする。収集中に監視端末を閉じない。

### 5　送信完了を確認し、Web で Stop を押す

端末 A で ./status.sh を数秒おきに実行する。「nc completed Run」に続く番号が今回の番号であり、「Live accepted=13000 hits=1014729」と表示されたことを確認してから Stop に進む。再生04でも MXTFB の表示は Live になる。

Web コントローラー（18083）の Stop を1回押す。全台が Ready に戻り、端末 B に MATCH 13000 Run 60、続いて VERIFIED Run と今回の番号が出るまで待つ。端末 A で次を実行する。

```bash
./status.sh
```

MXTFB EOS ACK TF=13000 hits=1014729 と TFB END sent=13001 failed=0 pending=0 を確認する。EIC の保存先には receiver/reco.jsonl がある。この構成では元の MXCR は新たに保存しない。1つ目の URL で面どうしの相関を確認する。2つ目の URL でタイルごとの相関係数を CSV で保存する。

`http://DAQ_HOST:18084/beam.html`

`http://DAQ_HOST:18084/tiles.csv`

### 6　同じ構成で次の Run を始める

終了する場合は手順7に進む。繰り返す場合は端末 A・B を開いたまま、前の結果を記録する。VERIFIED Run が出ない場合や照合失敗時は次に進まず、責任者に連絡する。

Web の Next が前回の番号＋1、全台が Ready、Service と Instance が両方 all であることを確認する。Init や Reset は押さず、Run を1回押す。監視の切り替え中は押し直さない。

端末 A で次を実行し、nc completed Run の番号が今回の番号になったことを確認する。監視画面にも新しい Run ID が出たら手順5に戻る。

```bash
./status.sh
```

### 7　再生と監視を終了する

端末 B は開いたままにする。端末 A で次を入力し、Apptainer から DAQ PC の通常の端末に戻る。

```bash
exit
```

確認できない項目があれば、エラーとログの場所を記録し、責任者に伝える。監視結果を記録したら、通常は端末 A で次のコマンドを実行する。監視も一緒に終了する。Web で終了する場合は、コマンドの代わりに Ready → Reset Task → Device Ready を確認 → Reset Device → Idle を確認 → End の順に操作する。

```bash
./shutdown-daq.sh
```

コマンドで終了した場合は SHUTDOWN OK を確認する。Web の End を使った場合は数秒待ち、端末 A で ./check.sh を実行して PORTS OK を確認する。BUSY が残ったら再起動せず、表示されたポートを責任者に伝える。

## 再生 05　ARTEMIS と EICrecon で監視・保存

MXCR File → nc → MosaixBridgeSampler → STFB → TFB → FileSink → ARTEMIS

同時に TFB → MXTFB → EICrecon にも送り、2つの画面で監視する。

### 1　DAQ PC 上で端末を開く

この端末を A と呼ぶ。一括終了の手順まで端末 A は閉じない。まず次の2行を1行ずつ入力し、毎回 Enter を押す。操作用のブラウザは DAQ PC 上で開く。証明書の警告が出たら操作を止め、シフト責任者に確認する。

```bash
cd /home/spadi/kobayash
./check.sh
```

DAQ_HOST と PORTS OK が出たら、以下の BUSY 対処用の3行は実行せず、「保存済みの6ファイルを使う」へ進む。Avail はディスクの空き容量。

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

### 2　監視用の端末を別に開く

DAQ PC でもう1つ端末 B を開き、次を実行する。Opened JEventSource と表示されたら、この端末を開いたままにする。

```bash
cd /home/spadi/kobayash
./eic.sh --replay05
```

再生05では --replay05 を必ず付ける。端末 B と C の両方で、この再生データ専用の従来補正を使う。

監視担当者は KEK 内の別 PC（監視が許可されたネットワーク）か DAQ PC のブラウザで次を開く。端末 B は DAQ PC 上で動かしたままにする。収集前はヒット分布が空でよい。

`http://DAQ_HOST:18084/`

さらに端末 C を開き、次を実行する。IsOnline=1 と HTTP server の表示を待つ。

```bash
cd /home/spadi/kobayash
./art-online.sh
```

監視用のブラウザで次を別タブに開く。端末 C は DAQ PC 上で動かしたままにする。Waiting はデータ待ち。10分以内に Run まで進む。

`http://DAQ_HOST:5957/tracks/monitor.html?view=tracks`

### 3　端末 A で再生の準備をする

端末 A で1行目を入力して Apptainer に入る。コマンドを入力できるようになったら、2行目の ./init.sh を実行する。

```bash
./container.sh
./init.sh
```

URL が表示されたら、すぐに次のページをブラウザで開く。

`https://DAQ_HOST:18083/daq-webctl.html`

まだ機器の一覧が空でもよい。Next が端末 A の Next Run と一致することを確認する。Auto increment at RUN-Stop にチェックを入れ、今回の Run 番号を記録する。番号は手動で変更しない。端末 B の EIC Run とも一致しなければ、先に進まず責任者に連絡する。画面を開いたまま端末 A に戻り、次を入力する。

```bash
valkey-cli -p 16381 ping
```

PONG が出たら次を実行する。STFB が各面のデータを区切り、TFB が同じ時刻の6面分を1つの時間フレーム（TF）にまとめる。

```bash
export DAQ_CONFIG=mosaix_stfb_tfb_artemis
./topology.sh
./mq-param.sh
./run-replay.sh
out=$(cat run/current-daq)
./status.sh
```

DATA は収集データの保存先 /home/spadi/kobayash/replay/data/00/。この構成の 00 は6面分をまとめる保存先。1 Run につき1ファイルができる。DAQ は run/logs/ にある起動日時付きのログフォルダー。監視結果は run/monitor/replay/ 以下にある。EIC と ART のパスも確認する。Run 番号と表示されたパスをシフト記録に残す。

機器の種類ごとにログ画面（xterm）が開く。Sampler の画面で Ctrl-b を押して離し、w → 上下キー → Enter で面を切り替える。画面が開かないときは端末 A で ./attach.sh Sampler を実行する。Ctrl-b の後に d で端末 A に戻れる。

### 4　ブラウザで Run を押す

先ほど開いた画面に機器が順に現れる。Service と Instance を両方 all にし、以下の台数がすべて Idle になってから操作する。

Sampler 6、STFB 6、TFB 1、MXTFB 1、FileSink 1

① Init Device and Connection を押す。全台が Device Ready になったら次へ。

② Init Task を押す。全台が Ready になったら次へ。

③ Run を1回押す。6台の Sampler が待ち受けを始めると、nc が保存済みの6ファイルを Run ごとに1回送信する。端末 A で次を実行する。

```bash
./status.sh
```

nc completed と6面のバイト数を確認する。まだ表示されなければ数秒後に ./status.sh を再実行する。送信エラーが疑われる場合は端末 A で cat "$out/nc.log" を実行し、表示を責任者に伝える。送信を終えた Sampler は先に Ready に戻ることがある。

TFB のログ画面で sources=6/6 と sent の増加を確認する。表示は最初の32件と以降100件ごと。画面がなければ ./attach.sh TFB で開く。Ctrl-b の後に d で戻る。

18084 のタブで6面のヒット分布が更新されることを確認する。5957 のタブで面ごとの分布と3次元の飛跡候補も確認する。分布が変わらなければ、端末 A の ./status.sh と端末 B・C のエラーを確認する。

Run 中は Correlations を押す。L0～L5 の全15組、計30枚が並ぶ。各組の左が X、右が Y の相関。L3 と L4 を見るときは L3 × L4 までスクロールし、図を押して拡大する。

Tracks を押し、Run ID と Resolved tracks（採用飛跡数）を確認する。飛跡が採用されると、橙の点が測定位置、緑の線が ACTS のフィット位置として X・Y 別に表示される。Pause を押すと画面を固定できる。直近32本から飛跡を選び、Resume で自動更新に戻す。0本の場合は飛跡図が空でよい。ARTEMIS の3次元候補とは判定条件が異なる。

Track monitoring disabled と出たら、その画面のデータには飛跡情報がない。今回の Run ID と端末 B の表示を確認する。古い画面なら再読み込みする。収集中に監視端末を閉じない。

### 5　送信完了を確認し、Web で Stop を押す

端末 A で ./status.sh を数秒おきに実行する。nc completed に加え、guard TF 51836; accepted=9500 hits=499817 または MXTFB EOS ACK TF=9500 hits=499817 を確認する。後者が出ていれば前者を待つ必要はない。

Web コントローラー（18083）の Stop を1回押す。全台が Ready に戻り、端末 B に MATCH 9500、ARTEMIS complete、FileSink / DQM MATCH、続いて VERIFIED Run と今回の番号が出るまで待つ。端末 A で次を実行する。

```bash
./status.sh
```

TFB END で failed=0 と pending=0 を確認する。EIC の保存先には receiver/reco.jsonl がある。Run 44 の例では replay/data/00/run000044.dat が収集データで、ART の stream.tf は監視用の照合データ。1つ目の URL で面どうしの相関を確認する。2つ目は数値を保存するための CSV ファイル。

`http://DAQ_HOST:18084/beam.html`

`http://DAQ_HOST:18084/tiles.csv`

### 6　同じ構成で次の Run を始める

終了する場合は手順7に進む。繰り返す場合は端末 A・B・C を開いたまま、前の結果を記録する。VERIFIED Run が出ない場合や照合失敗時は次に進まず、責任者に連絡する。

Web の Next が前回の番号＋1、全台が Ready、Service と Instance が両方 all であることを確認する。Init や Reset は押さず、Run を1回押す。監視の切り替え中は押し直さない。

端末 A で次を実行し、nc completed Run の番号が今回の番号になったことを確認する。監視画面にも新しい Run ID が出たら手順5に戻る。

```bash
./status.sh
```

### 7　再生結果を照合して全機器を終了する

端末 B・C は開いたままにする。端末 A で次を入力し、Apptainer から DAQ PC の通常の端末に戻る。

```bash
exit
```

端末 A で次を実行する。ARTEMIS complete と FileSink / DQM MATCH が出れば照合成功。

```bash
./verify-art.sh
```

確認できない項目があれば、エラーとログの場所を記録し、責任者に伝える。監視結果を記録したら、通常は端末 A で次のコマンドを実行する。監視も一緒に終了する。Web で終了する場合は、コマンドの代わりに Ready → Reset Task → Device Ready を確認 → Reset Device → Idle を確認 → End の順に操作する。

```bash
./shutdown-daq.sh
```

コマンドで終了した場合は SHUTDOWN OK を確認する。Web の End を使った場合は数秒待ち、端末 A で ./check.sh を実行して PORTS OK を確認する。BUSY が残ったら再起動せず、表示されたポートを責任者に伝える。

## 再生 06　保存した6面のデータを RCNP の EICrecon で監視

MXCR File → nc → MosaixBridgeSampler → STFB → TFB → MXTFB（ここまで DAQ_HOST）→ 専用ネットワーク → EICrecon（RCNP の RCNP_HOST、TCP 20570）

DAQ PC に収集ファイルは残らない。KEK と RCNP の間の通信は未試験。初回はAppendix「RCNP の初回準備」を済ませ、再生 06 で受信を確認する。

### 1　DAQ PC 上で端末を開く

この端末を A と呼ぶ。一括終了の手順まで端末 A は閉じない。まず次の2行を1行ずつ入力し、毎回 Enter を押す。ブラウザは DAQ PC 上で開く。証明書の警告が出たら操作を止め、シフト責任者に確認する。

```bash
cd /home/spadi/kobayash
./check.sh
```

DAQ_HOST と PORTS OK が出たら、以下の BUSY 対処用の3行は実行せず、「保存済みの6ファイルを使う」へ進む。Avail はディスクの空き容量。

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

### 2　端末 A で再生の準備をする

端末 A で1行目を入力して Apptainer に入る。コマンドを入力できるようになったら、2行目の ./init.sh を実行する。

```bash
./container.sh
./init.sh
```

URL が表示されたら、すぐに次のページをブラウザで開く。

`https://DAQ_HOST:18083/daq-webctl.html`

まだ機器の一覧が空でもよい。Next が端末 A の Next Run と一致することを確認する。Auto increment at RUN-Stop にチェックを入れ、今回の Run 番号を記録する。番号は手動で変更しない。画面を開いたまま端末 A に戻り、次を入力する。

```bash
valkey-cli -p 16381 ping
```

### 3　RCNP の RCNP_HOST で EICrecon を起動する

端末 A に PONG と表示されたら、RCNP_HOST の端末 B で次の3行を実行する。2行目では DAQ PC の Web コントローラーに表示された Next の番号を入力し、Enter を押す。Valkey と Web コントローラーは DAQ_HOST だけで動かす。

```bash
cd ~/mosaix-rcnp-06
read -rp "Next Run > " N
./eicrecon-rcnp.sh replay "$N" RCNP_IP 20570
```

端末 B に RCNP READY Run が出たら、番号が Next と一致し、受信先が tcp://RCNP_IP:20570 であることを確認する。直後に表示された ./rcnp-ready.sh replay で始まる1行を、番号を変えずに端末 A で実行する。DAQ PC では接続先に RCNP_HOST を使う。RCNP selected と今回の番号が出たら次に進む。端末 B は開いたままにする。

### 4　端末 A で DAQ を起動し、Web で Run を開始する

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

TFB の xterm で sources=6/6 と sent の増加を確認する。DAQ PC のブラウザで下のページを開く。RCNP の受信機上では http://localhost:8084/ でも確認できる。画面が開いても件数が増えなければ、MXTFB のログ と端末 B の受信ログを確認する。

`http://RCNP_HOST:8084/`

RCNP に更新版の受信パッケージを展開してから使う。Run 中は Correlations を押す。L0～L5 の全15組、計30枚が並ぶ。各組の左が X、右が Y の相関。L3 と L4 を見るときは L3 × L4 までスクロールし、図を押して拡大する。

Tracks を押し、Run ID と Resolved tracks（採用飛跡数）を確認する。飛跡が採用されると、橙の点が測定位置、緑の線が ACTS のフィット位置として X・Y 別に表示される。Pause を押すと画面を固定できる。直近32本から飛跡を選び、Resume で自動更新に戻す。0本の場合は飛跡図が空でよい。

### 5　送信終了後に Web で Stop を押し、両方の結果を照合する

端末 A で ./status.sh を繰り返し、nc completed と guard TF 51836; accepted=9500 の両方を確認する。nc の送信終了後も RCNP の処理には時間がかかる。

Web で Stop を1回押す。全14台が Ready に戻ったら、端末 A で次を実行する。

```bash
./status.sh
```

TFB END の failed=0、pending=0 を確認する。MXTFB EOS ACK TF の件数と、端末 B の RCNP VERIFIED Run に続く Run 番号・TF 件数を照合する。TF 件数は 9500、TFB の sent は 9502。一致しない場合や ACK のタイムアウト時は次の Run に進まず、両端のログを責任者に伝える。

端末 B の RCNP RESULTS に表示される保存先を記録する。Run 44 の例は RCNP の ~/mosaix-rcnp-06/run/replay/run000044/。監視画面を確認し終えたら、端末 B で Enter を押して RCNP の監視を終了する。

### 6　同じ構成で次の Run を始める

Web の Next が前回より1増え、全14台が Ready であることを確認する。RCNP_HOST の端末 B で次のコマンドを実行し、新しい Next の番号を入力する。

```bash
read -rp "Next Run > " N && ./eicrecon-rcnp.sh replay "$N" RCNP_IP 20570
```

新しい RCNP READY Run の番号が Next と一致したら、今回表示された ./rcnp-ready.sh の1行を端末 A で実行する。RCNP selected を確認して手順4の③から繰り返す。端末 A の DAQ 起動と Init は初回だけ。

### 7　シフト終了時・構成変更時に一括終了する

手順5で Stop と照合を終え、端末 B の監視を終了した後、端末 A で以下を1行ずつ実行する。SHUTDOWN OK を確認する。

```bash
exit
./shutdown-daq.sh
```

## Appendix　構成の選び方・試験結果・ファイルの場所

### 構成の選び方と過去の試験結果（P5 を外す前の6面試験）

実機04は TCP 18880～18884 と 18886 の6面。18885 は使わない。TFB の sources=6/6 を確認する。実機01～03・05～07 の MOSAIX 入力は5面、再生01～06は6面。

2026年12月19日、実機用5構成を DAQ PC 内のループバックで、再生5構成を保存ファイルの自動送信で検証した。10通りとも daq-webctl の WebSocket で Run・Stop を実行し、一括終了まで確認した。実センサーと遠隔画面でのボタン操作は未試験。

01　MXCR をそのまま保存する。6ファイルすべて入力とバイト単位で一致。

02　FileSink 形式で面ごとに保存する。6ファイルともヘッダーとトレーラーを除いた本体が入力と一致。

03　6面をまとめた時間フレームを保存する。9,502 TF から復元した6面のデータが入力と一致。

04　EICrecon で Web 監視　｜　9,500 Timeslice、499,817 ヒット。元の6面との照合に合格。実機04の MXCR 保存は独立した Web 制御環境で Run 68 の各面先頭約1.1 MB を2回送信し、5面で入力・保存・転送が一致した。実機と EICrecon を含む同時収集は未試験。 実機04の6面分離試験では Run 60 の抜粋から FEM ID 6 の Trigger 25031 を除き、25032 以降の処理継続と6ファイルの一致を確認した。EICrecon までの試験は99 TF、7,943ヒット、採用飛跡0本。停止時は TFB の pending=1。実機からの送信は未試験。 MxcrSink 分離後、テスト用 Web コントローラーで連続2 Run を実行し、6面×2回の全12ファイルが送信データと一致した。1回目は EICrecon まで99 TF、2回目はテスト用の応答先で99 TF を確認した。

05　ARTEMIS と EICrecon を同時監視。FileSink と DQM のデータが一致した。実機用の試験で 241,073,044 バイト、再生で 241,098,340 バイト。どちらも直線候補410本。

以下は再生04の入力を Run 60 に変更する前の試験記録。TFB の送信失敗と未処理はすべて0件。03 と再生 04・05 は9,502 TF。実機用 04・05 は最初の境界を含め9,501 TF を送信し、開始番号を0に変えて9,500区間を解析した。実機では6面の連続した共通トリガーと 50 µs × 12 窓を前提にする。マスク・位置補正は既存データに基づく参考値。

実機 06・再生 06　RCNP の EICrecon に転送する。DAQ PC 内の分離試験では TCP 20570 で Run 65 の256 TF（5,076ヒット）を処理し、Web の TCP 8084 で HTTP 200 を確認した。RCNP への転送、速度、連続 Run は未確認。

07（実機のみ）　MOSAIX 6面と TLU を別々に記録する。設定を展開し、TFB の入力が6面だけであることを確認した。上記の試験には含まれず、TLU への接続、保存、Web からの連続 Run は未試験。

監視は許可されたネットワークから利用する。Web 制御は TCP 18083、EICrecon は TCP 18084、ARTEMIS は TCP 5957。接続できない場合はホスト名、証明書とアクセス許可を管理者に確認する。

Web 制御画面に接続できる人は Run と Stop を操作できる。接続元を管理し、シフト内で操作担当者を決める。

自己署名証明書を使用する。警告は無視せず、管理者が DAQ PC 上の /home/spadi/kobayash/run/web-private/server.crt を確認する。秘密鍵は持ち出さない。

### A　DAQ PC の専用バイナリ

以下は試験に使用した実行ファイル。ホストの /home/spadi/kobayash はコンテナからも同じパスで参照する。

/home/spadi/kobayash/opt/bin/MosaixBridgeSampler

/home/spadi/kobayash/opt/bin/MxcrSink

/home/spadi/kobayash/opt/bin/FileSink

/home/spadi/kobayash/opt/bin/MosaixSTFB

/home/spadi/kobayash/opt/bin/MosaixSTFBReplayer（直接再生用に保存）

/home/spadi/kobayash/opt/bin/TimeFrameBuilder

/home/spadi/kobayash/opt/bin/MXTFB

/home/spadi/kobayash/opt/libMosaixStore.so

SPADI イメージとその内部のコマンド

現地で使用する spadi-devel-full.sif のパスは担当者に確認する。

/home/spadi/kobayash/opt/spadi-devel-full/

container.sh は上記 SIF を専用フォルダーに展開した Apptainer 環境を使う。実機 01 の初期化時に元のマウントが切れて FairMQ を読めなくなったため、展開版に切り替えた。旧環境の端末を再利用せず、新しい端末から開始する。

/opt/spadi/bin/daq-webctl

/opt/spadi/bin/artemis

/usr/bin/valkey-server

/usr/bin/valkey-cli

/usr/bin/nc

/usr/bin/xterm

EICrecon は DAQ とは別の Apptainer で起動。イメージは /home/spadi/kobayash/opt/eic.sif、内部の実行ファイルは /opt/local/bin/eicrecon。プラグインは次のホスト側ファイルを /work/build/daq-monitor にマウントする。

/home/spadi/kobayash/src/eic/build/daq-monitor/TelescopeStreaming.so

/home/spadi/kobayash/src/eic/build/daq-monitor/MosaixParentAudit.so

/home/spadi/kobayash/src/eic/build/daq-monitor/MosaixSplitting.so

/home/spadi/kobayash/src/eic/build/daq-monitor/MosaixMonitoring.so

### B　起動・停止スクリプト

/home/spadi/kobayash/container.sh

/home/spadi/kobayash/env.sh

/home/spadi/kobayash/init.sh

/home/spadi/kobayash/web-https.sh

/home/spadi/kobayash/web-https.py

/home/spadi/kobayash/topology.sh

/home/spadi/kobayash/mq-param.sh

/home/spadi/kobayash/run.sh

/home/spadi/kobayash/start_device.sh

/home/spadi/kobayash/run-replay.sh

/home/spadi/kobayash/run-hardware.sh

/home/spadi/kobayash/nc6.sh

/home/spadi/kobayash/shutdown-daq.sh

/home/spadi/kobayash/wait-end.sh

/home/spadi/kobayash/check.sh

/home/spadi/kobayash/status.sh

実機・再生の04と05は /home/spadi/kobayash/live-monitor.py と live_cycle.py が Run ごとに監視を切り替える。verify-monitor.py が Tracks と受信数を確認し、実機は verify-live.sh、再生05は verify-art.sh でも照合する。

exp-config の endpoint、link、param と5本の基本スクリプトを使用。DAQ_CONFIG を一度設定すると topology.sh、mq-param.sh、run-replay.sh は引数なしで実行できる。従来の引数指定も利用できる。専用 Valkey は DB 0 が登録、1 がメトリクス、2 がパラメーター、3 が DQM、4 がチャンネル設定。自動接続の待ち状態と数値型変換エラーを避けるため、start_device.sh が DB 2 と 4 を読み FairMQ に引数を渡す。専用ソケットは実行ごとの出力先にある daq.sock。tmux 3.2a は SPADI イメージ内の /usr/bin/tmux。接続用スクリプトは /home/spadi/kobayash/attach.sh。xterm を開かない場合は ./run-replay.sh の実行前に export DAQ_XTERM=0 を設定する。 TFB は通常 debug。全件表示が必要な場合はデバイス起動前に export TFB_LOG_LEVEL=debug4 を実行する。

各ディレクトリの topology.sh が接続、params.sh が値、start.sh が tmux 起動を担当する。

01　/home/spadi/kobayash/configs/mosaix_mxcr/

02　/home/spadi/kobayash/configs/mosaix_file/

03　/home/spadi/kobayash/configs/mosaix_stfb_tfb_file/

04　/home/spadi/kobayash/configs/mosaix_stfb_tfb_mxtfb_eicrecon/

05　/home/spadi/kobayash/configs/mosaix_stfb_tfb_artemis/

実機 06　/home/spadi/kobayash/configs/live_stfb_tfb_rcnp/

再生 06　/home/spadi/kobayash/configs/mosaix_stfb_tfb_rcnp/

実機 07　/home/spadi/kobayash/configs/live_stfb_tfb_tlu/

### C　監視・結果照合

/home/spadi/kobayash/eic.sh

/home/spadi/kobayash/monitor.sh

/home/spadi/kobayash/results.sh

/home/spadi/kobayash/art-online.sh

/home/spadi/kobayash/verify-art.sh

/home/spadi/kobayash/verify6.py

/home/spadi/kobayash/src/eic/visualization/mosaix/server.py

/home/spadi/kobayash/src/correlation/mosaix/correlation/render.py

/home/spadi/kobayash/src/correlation/mosaix/correlation/check_tiles.py

/home/spadi/kobayash/src/artemis/collect.py

/home/spadi/kobayash/src/artemis/ArtemisOnline.C

/home/spadi/kobayash/src/artemis/Store.cxx

/home/spadi/kobayash/src/artemis/tracks.py

/home/spadi/kobayash/src/artemis/verify.py

### D　データの保存先

手順書で選んだ「実機 01」「再生 02」などの構成名を探す。下の例は Run 44。ファイル名の 000044 を、記録した Run 番号の6桁表記に読み替える。

#### 実機　センサーから受け取ったデータ

「実機 01」の 01 は構成番号。たとえば実機 01 で面0を探すときは、フォルダー 00 を開く。

実機 01　各面のデータを MXCR 形式で保存（5ファイル）

面0～4のフォルダーは順に 00、01、02、03、04。各フォルダーに1ファイルずつ保存する。

面0の例　/home/spadi/kobayash/data/00/run000044.mxcr

実機 02　各面のデータを FileSink 形式で保存（5ファイル）

面0～4のフォルダーは順に 00、01、02、03、04。各フォルダーに1ファイルずつ保存する。

面0の例　/home/spadi/kobayash/data/00/run000044.dat

実機 03　5面を時間ごとにまとめて保存（1ファイル）

5面まとめて　/home/spadi/kobayash/data/00/run000044.dat

実機 04　EICrecon 監視と面別の MXCR 保存（6ファイル）

保存先は /home/spadi/kobayash/data/00/ ～ /home/spadi/kobayash/data/05/。6番目の入力は FEM ID 6 でも data/05/ に保存する。ファイル名は run と6桁の Run 番号に .mxcr を付けたもの。MxcrSink は各 Sampler から Empty を含む未加工の TCP 受信データを受け取り、STFB と並行して保存する。同名ファイルが1つでもある場合は開始しない。既存ファイルを削除せず Run 番号を確認する。

実機 05　ARTEMIS と EICrecon で監視・保存（1ファイル）

5面まとめて　/home/spadi/kobayash/data/00/run000044.dat

実機 06　RCNP の EICrecon で監視（DAQ PC に収集ファイルなし）

RCNP の ~/mosaix-rcnp-06/run/live/run000044/ に保存。receiver/ に解析結果とログ、snapshots/ に監視画面用のデータがある。

実機 07　MOSAIX 5面と TLU を同時に別ファイルへ保存（2ファイル）

MOSAIX 5面　/home/spadi/kobayash/data/00/run000044.dat

TLU　/home/spadi/kobayash/data/01/run000044.mxcr

この構成では 00 が MOSAIX、01 が TLU を表す。

#### 再生　保存済みの6ファイルを流した結果

再生結果は replay/data/ に保存する。再生に使う元ファイルの場所は「E　再生に使う入力データ」を参照。

再生 01　各面のデータを MXCR 形式で保存（6ファイル）

面0～5のフォルダーは順に 00、01、02、03、04、05。各フォルダーに1ファイルずつ保存する。

面0の例　/home/spadi/kobayash/replay/data/00/run000044.mxcr

再生 02　各面のデータを FileSink 形式で保存（6ファイル）

面0～5のフォルダーは順に 00、01、02、03、04、05。各フォルダーに1ファイルずつ保存する。

面0の例　/home/spadi/kobayash/replay/data/00/run000044.dat

再生 03　6面を時間ごとにまとめて保存（1ファイル）

6面まとめて　/home/spadi/kobayash/replay/data/00/run000044.dat

再生 04　Run 60 の13,000区間を EICrecon で監視（収集データの保存なし）

ヒット分布などの確認先は、下の「監視結果とログの場所」を参照。

再生 05　ARTEMIS と EICrecon で監視・保存（1ファイル）

6面まとめて　/home/spadi/kobayash/replay/data/00/run000044.dat

再生 06　RCNP の EICrecon で監視（DAQ PC に収集ファイルなし）

RCNP の ~/mosaix-rcnp-06/run/replay/run000044/ に保存。receiver/ に解析結果とログ、snapshots/ に監視画面用のデータがある。

#### 今回の Run の保存先を確認する

DAQ PC の端末で次の2行を実行する。DATA は収集データの保存先、DAQ はログの場所。実機 07 では TLU DATA も確認する。再生 04・実機 06・再生 06 は監視専用のため DATA は表示されない。

```bash
cd /home/spadi/kobayash
./status.sh
```

Stop 後に、記録した Run 番号とファイル数を確認する。ファイルが足りない、.mxcr が 0 バイト、または .dat が 608 バイト以下の場合は、次の Run を始めず責任者に伝える。旧設定で data/ 直下に保存したファイルは移動していない。

#### 監視結果とログの場所

04・05 の監視結果は ./status.sh の EIC、05 の ARTEMIS の結果は ART に表示される。実機は live、再生は replay の下に、起動日時ごとのフォルダーができる。

/home/spadi/kobayash/run/monitor/live/

/home/spadi/kobayash/run/monitor/replay/

EIC の receiver/reco.jsonl には再構成結果、snapshots/beam.html には面間相関が入る。ART の stream.tf は監視用の照合データ。05 で保存した収集データは上記の 00/run000044.dat に相当する。

機器のログは /home/spadi/kobayash/run/logs/daq-日時/ にある。Web と Valkey のログは同じ run/logs/ の daq-webctl.log と valkey.log。 実機04・05では、ログフォルダーの monitor-000053.txt などに各 Run の監視結果のパスが残る。

run/current-daq、run/current-eic、run/current-art は、それぞれ最後に起動したときのパスを記録するファイル。過去の Run を探すときはシフト記録の Run 番号とパスを使う。

#### Run 番号と上書き防止

Web の Auto increment at RUN-Stop で番号が進む。初期化だけでは進まない。次回起動時は保存した次番号と使用済み番号の次の値を比較して大きい方を使う。受信0件でも Run 開始済みなら番号を再利用しない。番号の引き継ぎには /home/spadi/kobayash/numbering.py と run/next-run-number を使う。

実機・再生の構成 02、03、05 と実機 07 の MOSAIX 側では、FileSink の openmode create で同名ファイルへの上書きを防ぐ。実機・再生の構成 01 と実機 07 の TLU 側では、MxcrSink が同名ファイルの有無を確認する。重複した場合は既存ファイルを削除せず、Stop 後に未使用の Run 番号を確認する。 実機04では MxcrSink が新規ファイルを排他的に作成し、同名の MXCR を上書きしない。

### E　再生に使う入力データ

再生 04 専用　/home/spadi/kobayash/run/replay04-run000060-13000/plane0.mxcr ～ plane5.mxcr。原本は data/00 ～ data/05 の run000060.mxcr。開始境界は ID 25000。時間窓で DATA を整理し、同じタイル・窓の重複は空レコードだけを除外した。欠けたデータは補っていない。照合は verify_long.py が行う。

再生 01・02・03・05・06 の入力は次の場所にある plane0.mxcr ～ plane5.mxcr。nc6.sh が6面分を送信する。再生結果は D の replay/data/ に保存する構成と、監視専用の再生 04・再生 06 がある。

/home/spadi/kobayash/run/raw9500/

/home/spadi/kobayash/nc6.sh

上記 raw9500 の元の6面データは以下のディレクトリの plane0_20261217_193254.mxcr ～ plane5_20261217_193254.mxcr。原本は変更していない。

元データの保管場所は担当者に確認する。

### F　試験記録

#### 実機・再生 04・05　Tracking と連続 Run の分離試験

/home/spadi/kobayash/kek_geometry.py が既存の mosaix/tanaka/tracks.py に合わせて面順 P1 → P0 → P2 → P3 → P4 → P5、上流からの距離 0、49、106、260、318、374 mm を設定する。ビーム方向は全体 X（原点から150 mmを加算）。画素ピッチは22.8 × 20.8 µm。タイル6～11は行方向を反転する。

実機04は6面で有効面マスクは 0x3F。実機05・06は /home/spadi/kobayash/opt/bin/MXTFB5 が有効面マスク 0x1F を送る。実機05では opt/libMosaixStore5.so と src/artemis5/tracks.py を使用し、P0 の前後1窓で5面直線を求める。最大残差は200 µm。再ビルドは spadi-devel-full 内で /home/spadi/kobayash/build-five.sh を実行する。

実機04の転送専用 Sampler と保存専用 MxcrSink は /home/spadi/kobayash/opt/bin/ の MosaixBridgeSampler04 と MxcrSink04。ソースは /home/spadi/kobayash/src/ の MosaixBridgeSampler04.cxx と MxcrSink04.cxx。再ビルドは spadi-devel-full 内で /home/spadi/kobayash/build-raw04.sh を実行する。 実機04の STFB と MXTFB は /home/spadi/kobayash/opt/bin/ の MosaixSTFB04 と MXTFB04。ソースは /home/spadi/kobayash/src/live04-six/。再ビルドは spadi-devel-full 内で /home/spadi/kobayash/build-live04-six.sh を実行する。

実機04の ./eic.sh --live04（--live も同じ）と実機05の ./eic.sh --live05 は Apptainer の opt/eic.sif から /home/spadi/eic/EICTelescopeOnlineAlignment/build/step1 を読み取り専用で参照する。TelescopeStreaming、MosaixParentAudit、MosaixSplitting、MosaixTracking、MosaixMonitoring の5プラグインを使用する。終了照合に必要な receiver/reco.jsonl は /home/spadi/kobayash/src/live04-reco/Live04Reco.so が作成する。分離試験では5面の13,000 TF、249,554ヒット、飛跡5本を確認した。実機入力での外部版の通し試験は未実施。

実機04～06と再生04は /home/spadi/kobayash/alignment/run60_mm.txt を使用する。Run 60 の Trigger ID 25001～31500 から求めた面ごとの平行移動量（mm）。回転補正は適用しない。実機05では EICrecon と ARTEMIS の飛跡・3Dタイル境界に同じ補正を適用する。再生05・06は別の入力データに合わせ、 src/artemis/offsets_mm.txt を使う。

再生04は Run 60 の Trigger ID 25001～38000。13,000 TF、1,014,729ヒット、3,576 PhysicsEvents、採用飛跡5本。再生05は従来の9,500 TF、499,817ヒット、4,343 PhysicsEvents、採用飛跡939本。いずれも Apptainer 内で MXTF を入力し、全ヒットと座標を照合した。 再生05の入力で Run 60 の補正に切り替えると、同じ9,500 TFで EICrecon の採用飛跡が939本から5本に減ることを2回確認した。

全ペア相関の分離試験では、Run 60 の P0～P4 を抽出して13,000 TFを処理した。L3 × L4 は X、Y 各12,642対。全10組の件数が再構成ヒットからの独立集計と一致した。6面の再生04・05も全15組が一致。5面の Run 60 では比較した2種類の位置補正で採用飛跡がいずれも5本だった。RCNP への展開と実機の通し試験は未確認。

再生04・05は試験用ポートで各2回、6面分の nc 送信を照合。4構成の Web Run の判定は模擬状態で確認。稼働中の DAQ では変更後の一貫試験を実施していない。

#### 再生01～03 の連続 Run 試験

隔離した試験環境で、再生01は Run 44・45、再生02は Run 46・47、再生03は Run 48・49 を使用した。各構成で初期化は1回。Web コントローラーの通信経由で Run と Stop を2回ずつ実行した。試験では Stop 前に次番号を1増やした。

6回とも送信は各 Run につき1回。毎回6面の入力と保存内容が一致した。再生03は2回とも TFB END の sent=9502、failed=0、pending=0 を確認した。

/home/spadi/kobayash/run/test-1797666581/run/logs/

#### 旧設定の試験記録

以下は保存先を変更する前の試験で使ったフォルダー名。/home/spadi/kobayash/run/data/ に残してある。実機欄の試験はすべてループバックで実施した。MxcrSink と FileSink について、同名の既存ファイル各6個の上書きが拒否され、全12個の内容が変わらないことを確認した。

01　実機 daq.BezfsKk7　再生 daq.rNjqhV3E

02　実機 daq.7SUR3u4P　再生 daq.EgG4ZEzu

03　実機 daq.C6mZwP0s　再生 daq.pR3OesYr

04　実機 daq.rdY5B4cb、eic.xkl9Bv7A

04　再生 daq.Tnew1Ikl、eic.ByQRP2YA

05　実機 daq.B0v5STTV、eic.xXHAUoQ5、art.0b6HRtJp

05　再生 daq.qOOlFX3Z、eic.TUjSOaaX、art.sz8ee4li

試験ログ　/home/spadi/kobayash/run/logs/alltests.pXxQYrGn

EICrecon の時刻は TF 内の相対窓で照合。今回の MXTF 受信では EventHeader の時刻は 0。面間相関は公称配置での検査であり、実機のタイル方向やアライメントを確定したものではない。

### G　ソースと再ビルド

/home/spadi/kobayash/build.sh

/home/spadi/kobayash/eic-build.sh

/home/spadi/kobayash/src/nestdaq-user-impl/

/home/spadi/kobayash/src/MosaixSTFB.cxx

/home/spadi/kobayash/src/MosaixSTFBReplayer.cxx

/home/spadi/kobayash/src/mxtf/mosaix/MXTFB.cxx

/home/spadi/kobayash/src/eic/

/home/spadi/kobayash/src/artemis/

稼働中に再ビルドしない。通常の再生試験ではビルド不要。専用コピーのベースは nestdaq-user-impl fc37cd7、ARTEMIS 7c141de、相関表示 0079ac1、EICTelescopeOnlineAlignment 06963e0。実機用・再生試験用の設定は別管理。直接ファイルを読む MosaixSTFBReplayer は保存のみで、通常の運用には使わない。 指定ブランチの MosaixSTFB.cxx からクラス名とヘッダー参照を変更したものが MosaixSTFBReplayer.cxx。受信用の MosaixSTFB.cxx は同じソースを基に送信待ちを120秒に延長した。ビルド対象は /home/spadi/kobayash/src/nestdaq-user-impl/ 内の同名ファイル。

### H　実機用スクリプトの試験範囲と設定の根拠

実機 01～05 は run-hardware.sh が実機の待受アドレスを設定する。ループバック試験では localhost の 19880～19885 を使用した。実機 04・05 は最初のトリガーを開始境界とし、以降は各トリガーで閉じた区間を解析する。新しいランに固定の終了番号は設けない。 実機05の連続 Run と03・05の 00 への保存変更は静的確認まで。過去の試験記録は変更前のもの。

実機用の設定は /home/spadi/kobayash/configs/ 以下の live_mxcr、live_file、live_stfb_tfb_file、live_stfb_tfb_mxtfb_eicrecon、live_stfb_tfb_artemis。起動は /home/spadi/kobayash/run-hardware.sh。既存の start_6samplers.sh、start_6sinks.sh と接続・保存ログを参照した。待受は専用 NIC に限定した。

実機07 は /home/spadi/kobayash/configs/live_stfb_tfb_tlu/ から実機03の設定を読み込む。Web の TLUSampler は /home/spadi/kobayash/opt/bin/MosaixBridgeSampler、TLUFileSink は /home/spadi/kobayash/opt/bin/MxcrSink。Run ごとに TCP クライアントとして TLU_IP:24 に接続する。

#### RCNP の初回準備（実機 06・再生 06 共通）

RCNP_HOST で Apptainer、Python 3、ss、tar と IP RCNP_IP を確認する。配布ファイルと展開先に約9 GB と解析結果用の空き容量が必要。旧版の ~/mosaix-rcnp は残す。

DAQ_HOST の通常の端末で次のコマンドを実行し、RCNP のユーザー名を入力する。配布物は EICrecon の Apptainer イメージ、プラグイン、ジオメトリ、監視・解析用ファイルを含む。

```bash
cd /home/spadi/kobayash/rcnp/releases/20261219-20570
read -rp "RCNP username > " U && scp mosaix-rcnp-06.tar mosaix-rcnp-06.tar.sha256 "$U@RCNP_HOST:~/"
```

2ファイルの転送完了後、RCNP_HOST の端末で次の1行を実行する。既存の展開先には上書きしない。

```bash
( set -e; umask 077; cd ~; sha256sum -c mosaix-rcnp-06.tar.sha256; mkdir mosaix-rcnp-06; cd mosaix-rcnp-06; tar -xf ~/mosaix-rcnp-06.tar; test -x eicrecon-rcnp.sh; test -s opt/eic.sif ) && echo RCNP-SETUP-OK
```

RCNP-SETUP-OK を確認する。受信機は TCP 20570 と Web 用 TCP 8084 を全 IPv4 インターフェイスで待ち受ける。認証はない。接続できる範囲はネットワーク側の設定による。端末 B の指定は RCNP_IP、端末 A は RCNP_HOST。NAT 経由の実通信は未確認。

実機 06・再生 06 では、端末 A の /home/spadi/kobayash/rcnp-ready.sh が端末 B から転記した接続先と Run 番号を登録する。Web の Run 操作時には登録内容を照合する。受信側の生存確認は行わないため、必ず RCNP READY Run を確認してから登録する。Valkey は DAQ_HOST の localhost:16381。MXTFB は各 TF の受信確認を待つので、実機収集の前に再生 06 の 9500 件で所要時間を測る。

### I　Codex への追加指示の要約

- 全構成を6面同時入力に統一する。

- 保存データは MXCR File → nc → MosaixBridgeSampler の経路で送り、実機用と再生用のスクリプトを分ける。

- 直接再生のファイルは保存する。

- 既存の領域を変更せず、/home/spadi/kobayash にビルドと設定を分離する。

- Apptainer と専用 Valkey を使い、exp-config の基本手順を保つ。

- 各節に接続、起動、Web 操作、完了判定、終了手順を省略せず書く。

- 機器の種類ごとに xterm を開き、個別ログは tmux で切り替える。

- Web は種類別の台数を表示し、TFB の進捗は専用端末に出す。

- Web の Run で収集開始、Stop で収集終了。

- 監視は別端末で事前に起動する。

- 結果確認後、DAQ PC のホストで ./shutdown-daq.sh を実行し、専用の全プロセスを終了する。

- 途中で応答がなくなった場合も同じコマンドで終了できる。

- 書き込み中の強制終了ではデータが欠けるおそれがある。

ARTEMIS オンライン監視の引き継ぎ手順

EICrecon 面間相関の引き継ぎ手順

exp-config の J-PARC E50 BLM 用スクリプト

### 参考資料

SPADI SAMPLER の使い方

MosaixSTFBReplayer の元ソース

eic-shell の導入

MOSAIX Beam Test — EICrecon 導入・運用手順
