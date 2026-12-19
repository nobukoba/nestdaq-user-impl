# 再生 05　ARTEMIS と EICrecon で監視・保存

MXCR File → nc → MosaixBridgeSampler → STFB → TFB → FileSink → ARTEMIS

同時に TFB → MXTFB → EICrecon にも送り、2つの画面で監視する。

## 1　DAQ PC 上で端末を開く

この端末を A と呼ぶ。一括終了の手順まで端末 A は閉じない。まず次の2行を1行ずつ入力し、毎回 Enter を押す。操作用のブラウザは DAQ PC 上で開く。証明書の警告が出たら操作を止め、シフト責任者に確認する。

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

## 2　監視用の端末を別に開く

DAQ PC でもう1つ端末 B を開き、次を実行する。Opened JEventSource と表示されたら、この端末を開いたままにする。

```bash
cd /home/spadi/kobayash
./eic.sh --replay05
```

再生05では --replay05 を必ず付ける。端末 B と C の両方で、この再生データ専用の従来補正を使う。

監視担当者は KEK 内の別 PC（監視を許可されたネットワーク）か DAQ PC のブラウザで次を開く。端末 B は DAQ PC 上で動かしたままにする。収集前はヒット分布が空でよい。

http://daq-host:18084/

さらに端末 C を開き、次を実行する。IsOnline=1 と HTTP server の表示を待つ。

```bash
cd /home/spadi/kobayash
./art-online.sh
```

監視用のブラウザで次を別タブに開く。端末 C は DAQ PC 上で動かしたままにする。Waiting はデータ待ち。10分以内に Run まで進む。

http://daq-host:5957/tracks/monitor.html?view=tracks

## 3　端末 A で再生の準備をする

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

## 4　ブラウザで Run を押す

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

## 5　送信完了を確認し、Web で Stop を押す

端末 A で ./status.sh を数秒おきに実行する。nc completed に加え、guard TF 51836; accepted=9500 hits=499817 または MXTFB EOS ACK TF=9500 hits=499817 を確認する。後者が出ていれば前者を待つ必要はない。

Web コントローラー（18083）の Stop を1回押す。全台が Ready に戻り、端末 B に MATCH 9500、ARTEMIS complete、FileSink / DQM MATCH、続いて VERIFIED Run と今回の番号が出るまで待つ。端末 A で次を実行する。

```bash
./status.sh
```

TFB END で failed=0 と pending=0 を確認する。EIC の保存先には receiver/reco.jsonl がある。Run 44 の例では replay/data/00/run000044.dat が収集データで、ART の stream.tf は監視用の照合データ。1つ目の URL で面どうしの相関を確認する。2つ目は数値を保存するための CSV ファイル。

http://daq-host:18084/beam.html

http://daq-host:18084/tiles.csv

## 6　同じ構成で次の Run を始める

終了する場合は手順7に進む。繰り返す場合は端末 A・B・C を開いたまま、前の結果を記録する。VERIFIED Run が出ない場合や照合失敗時は次に進まず、責任者に連絡する。

Web の Next が前回の番号＋1、全台が Ready、Service と Instance が両方 all であることを確認する。Init や Reset は押さず、Run を1回押す。監視の切り替え中は押し直さない。

端末 A で次を実行し、nc completed Run の番号が今回の番号になったことを確認する。監視画面にも新しい Run ID が出たら手順5に戻る。

```bash
./status.sh
```

## 7　再生結果を照合して全機器を終了する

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
