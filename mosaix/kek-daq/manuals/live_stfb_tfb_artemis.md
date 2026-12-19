# 実機 05　ARTEMIS と EICrecon で監視・保存

実機の5面 → MosaixBridgeSampler → STFB → TFB → FileSink → ARTEMIS（P0～P4 を使用。P5 は接続しない。）

実機の連続 Run は実装後の静的確認まで。実センサーでの動作は未確認。初回は担当者と一緒に2回の Run で受信・監視・保存を確認する。

同時に TFB → MXTFB → EICrecon にも送り、2つの画面で監視する。

## 1　DAQ PC 上で端末を開く

この端末を A と呼ぶ。一括終了の手順まで端末 A は閉じない。まず次の2行を1行ずつ入力し、毎回 Enter を押す。操作用のブラウザは DAQ PC 上で開く。証明書の警告が出たら操作を止め、シフト責任者に確認する。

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

実機からの送信はまだ始めない。5面の送信担当者と開始・終了の合図を決める。この構成は1区間が 50 µs × 12 窓のときに使う。条件が違う場合は責任者に確認する。

## 2　監視用の端末を別に開く

DAQ PC でもう1つ端末 B を開き、次を実行する。Opened JEventSource と表示されたら、この端末を開いたままにする。

```bash
cd /home/spadi/kobayash
./eic.sh --live05
```

端末 B に Live 05 EICrecon plugins と /home/spadi/eic/EICTelescopeOnlineAlignment/build/step1 が表示されることを確認する。従来版を使う場合は、上のコマンドを ./eic.sh --live05-local に替え、Local EICrecon plugins の表示を確認する。端末 C の ARTEMIS の起動手順は共通。端末 B に「EICrecon: Run 60 XY offsets」と出たら、Run 60 の位置補正が選ばれている。端末 C でも「ARTEMIS: Run 60 XY offsets」を確認する。

監視担当者は KEK 内の別 PC（監視を許可されたネットワーク）か DAQ PC のブラウザで次を開く。端末 B は DAQ PC 上で動かしたままにする。外部版では Statistics を押して受信数と処理数を確認できる。開始前の Waiting for run statistics は正常。古い画面なら Ctrl + F5 で再読み込みする。

http://daq-host:18084/

さらに端末 C を開き、次を実行する。IsOnline=1 と HTTP server の表示を待つ。

```bash
cd /home/spadi/kobayash
./art-online.sh --live
```

監視用のブラウザで次を別タブに開く。端末 C は DAQ PC 上で動かしたままにする。Waiting はデータ待ち。

http://daq-host:5957/tracks/monitor.html?view=tracks

## 3　端末 A で収集の準備をする

端末 A で1行目を入力して Apptainer に入る。コマンドを入力できるようになったら、2行目の ./init.sh を実行する。

```bash
./container.sh
./init.sh
```

URL が表示されたら、すぐに次のページをブラウザで開く。

https://daq-host:18083/daq-webctl.html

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

## 4　ブラウザで Run を押す

先ほど開いた画面に機器が順に現れる。Service と Instance を両方 all にし、以下の台数がすべて Idle になってから操作する。

Sampler 5、STFB 5、TFB 1、MXTFB 1、FileSink 1

① Init Device and Connection を押す。全台が Device Ready になったら次へ。

② Init Task を押す。全台が Ready になったら次へ。

③ Run を1回だけ押す。端末 A で以下を実行する。

```bash
./status.sh
```

plane 0～4 の5行が listening になったら、実機担当者に送信開始を依頼する。送信先は 203.0.113.10、plane0～4 の順に TCP 18880～18884。手動で nc は使わない。

もう一度 ./status.sh を実行する。各行の右端は転送済みバイト数の概算。listening のままの面があれば、その面の送信先を確認する。

TFB のログ画面で sources=5/5 と sent の増加を確認する。表示は最初の32件と以降100件ごと。画面がなければ ./attach.sh TFB で開く。Ctrl-b の後に d で戻る。

18084 のタブで5面のヒット分布が更新されることを確認する。5957 のタブで面ごとの分布と3次元の飛跡候補も確認する。分布が変わらなければ、端末 A の ./status.sh と端末 B・C のエラーを確認する。 ARTEMIS は5面すべてを通る直線候補を表示する。

Run 中に Correlations を押す。外部版（--live05）では L0 と L1～L4 の相関を X・Y 別に確認できる。L5 の Inactive は正常。L3 × L4 を含む全10組が必要なら、手順2の起動コマンドを ./eic.sh --live05-local に替えて従来版を使う。

Tracks を押し、Run ID と Resolved tracks（採用飛跡数）を確認する。外部版には飛跡数や残差の分布が表示される。直近32本の個別の飛跡図は従来版でのみ表示される。

Track monitoring disabled と出たら、その画面のデータには飛跡情報がない。今回の Run ID と端末 B の表示を確認する。古い画面なら再読み込みする。収集中に監視端末を閉じない。

## 5　送信を止め、Web で Stop を押す

実機担当者に送信停止を依頼する。全5面の送信終了を確認し、./status.sh で転送量と下流の処理が落ち着くまで待つ。

Web コントローラーの Stop を1回押し、全台が Ready に戻るまで待つ。端末 B で自動照合が始まる。LIVE MATCH と FileSink / DQM MATCH に続いて VERIFIED Run と今回の番号が表示されることを確認する。端末 A で次を実行する。

```bash
./status.sh
```

VERIFIED Run の番号と、TFB END の failed=0 と pending=0 を確認する。EIC の保存先には receiver/reco.jsonl がある。Run 44 の例では data/00/run000044.dat が収集データで、ART の stream.tf は監視用の照合データ。今回の Run 番号と表示されたパスを記録する。1つ目の URL で面どうしの相関を確認する。2つ目は数値を保存するための CSV ファイル。

http://daq-host:18084/beam.html

http://daq-host:18084/tiles.csv

## 6　同じ構成で次の Run を始める

ここで終了する場合は手順7へ進む。続ける場合は端末 A・B・C を開いたままにする。前の Run の画面を確認し、必要な結果を保存する。受信が空、照合エラー、または VERIFIED Run が出ない場合は次の Run を押さず、責任者に連絡する。

全台が Ready で、Next が前回の番号より1増えたことを確認する。例として Run 53 の次は 54。Service と Instance を両方 all にして Run を1回押す。Init、Reset、端末での再起動は不要。EICrecon と ARTEMIS の切り替え中はもう一度押さない。端末 A で次を実行する。

```bash
./status.sh
```

Web で全台の Running と、端末 A で新しい Run 番号と plane 0～4 の listening を確認する。確認後に実機担当者へ送信開始を依頼し、監視ページを再読み込みする。新しい EIC と ART のパスを記録する。以後は手順5と6を繰り返す。切り替えエラーが出た場合は送信を始めず、端末 B・C の表示を責任者に伝える。

## 7　シフト終了時・構成変更時だけ一括終了する

手順5で Stop を押し、照合と監視結果の記録を終えたら、端末 A で次を実行して Apptainer から DAQ PC の通常の端末に戻る。

```bash
exit
```

確認できない項目があれば、エラーとログの場所を記録し、責任者に伝える。監視結果を記録したら、通常は端末 A で次のコマンドを実行する。監視も一緒に終了する。Web で終了する場合は、コマンドの代わりに Ready → Reset Task → Device Ready を確認 → Reset Device → Idle を確認 → End の順に操作する。

```bash
./shutdown-daq.sh
```

コマンドで終了した場合は SHUTDOWN OK を確認する。Web の End を使った場合は数秒待ち、端末 A で ./check.sh を実行して PORTS OK を確認する。BUSY が残ったら再起動せず、表示されたポートを責任者に伝える。一括終了後に立ち上げ直す場合は手順1から始める。
