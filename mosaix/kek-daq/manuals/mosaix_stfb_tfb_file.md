# 再生 03　6面を時間ごとにまとめて保存

MXCR File → nc → MosaixBridgeSampler → STFB → TFB → FileSink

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

## 3　ブラウザで Run を押す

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

## 4　送信完了を確認し、Web で Stop を押す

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

## 5　同じデータを次の Run で再生する

端末 A と Web 画面を開いたままにする。全台が Ready になり、Next が前回より1増えたことを確認する。例として Run 44 の次は 45。番号が変わらなければ Get で再確認し、変わらない場合は Run を押さない。

新しい番号を記録し、Web の Run を1回押す。同じ6ファイルが自動で送られ、新しい番号で保存される。Init、Reset、端末での再起動は不要。端末 A で ./status.sh を実行し、手順4に戻る。

## 6　再生を終了する場合だけ一括終了する

手順4で Stop を押し、照合を終えてから、端末 A で次を入力する。Apptainer を抜けて DAQ PC の通常の端末に戻る。

```bash
exit
```

通常は端末 A で次のコマンドを実行する。Web で終了する場合は、コマンドの代わりに Ready → Reset Task → Device Ready を確認 → Reset Device → Idle を確認 → End の順に操作する。

```bash
./shutdown-daq.sh
```

コマンドで終了した場合は SHUTDOWN OK を確認する。Web の End を使った場合は数秒待ち、端末 A で ./check.sh を実行して PORTS OK を確認する。BUSY が残ったら再起動せず、表示されたポートを責任者に伝える。一括終了した後に再び起動するときは手順1から始める。
