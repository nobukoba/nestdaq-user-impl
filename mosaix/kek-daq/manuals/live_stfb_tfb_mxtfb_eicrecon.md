# 実機 04　EICrecon で監視し、6面の MXCR を保存

**公開版**　Google ドキュメント「NestDAQ 運用手順書」から作成。実行前に `DAQ_HOST` を DAQ PC 名、`SENSOR_IP` を検出器側の DAQ PC のアドレス、`TLU_IP` を TLU のアドレス、`RCNP_HOST` と `RCNP_IP` を RCNP の受信ホスト名と待受アドレスに置き換える。

P0～P5 → Sampler → STFB → TFB → MXTFB → EICrecon。各 Sampler は同じ受信データを STFB と MxcrSink の2系統へ転送する。各面の MXCR ファイルは MxcrSink だけが書き込む。6番目の入力は設定した FEM ID を TFB まで保持し、MXTFB が L5 に対応付ける。 6番目の設定は TCP 18886、FEM ID 6、表示 L5、保存先 data/05。

最初に新しい設定で DAQ を起動する。Web には Sampler 6台、MxcrSink 6台、STFB 6台、TFB 1台、MXTFB 1台が表示される。FileSink は使わない。旧構成が動いていた場合は、送信を止めて Web で Stop を押し、Ready を確認してから手順7で一括終了し、手順1から起動し直す。初回は短い Run で6ファイルと監視画面の更新を確認する。

## 1　DAQ PC 上で端末を開く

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

## 2　監視用の端末を別に開く

DAQ PC 上で端末 B を開き、次の2行を実行する。実機04で /home/spadi/eic のプラグインを使う手順。すでに監視が動いている場合は二重に起動しない。版を替えるときは手順7で一括終了してから手順1に戻る。

```bash
cd /home/spadi/kobayash
./eic.sh --live04
```

--live は --live04 と同じ外部版を起動する。端末 B に Live 04 EICrecon plugins と /home/spadi/eic/EICTelescopeOnlineAlignment/build/step1 が表示されることを確認する。Run 60 XY offsets と Opened JEventSource が出たら端末 B は開いたままにする。次の Run への自動切替でも同じ版を使う。 外部版では Statistics で受信数と処理数を確認する。開始前の Waiting for run statistics は正常。古い画面が残った場合は Ctrl + F5 で再読み込みする。

監視担当者は KEK 内の別 PC（監視が許可されたネットワーク）か DAQ PC のブラウザで次を開く。端末 B は DAQ PC 上で動かしたままにする。収集前はヒット分布が空でよい。

`http://DAQ_HOST:18084/`

## 3　端末 A で収集の準備をする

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

## 4　ブラウザで Run を押す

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

6番目だけが0バイトのときは、[TCP 18886 の受信確認](../docs/live04-firewalld.md)を参照する。

TFB のログ画面で sources=6/6 と sent の増加を確認する。表示は最初の32件と以降100件ごと。画面がなければ ./attach.sh TFB で開く。Ctrl-b の後に d で戻る。

18084 のタブで6面のヒット分布が更新されることを確認する。分布が変わらなければ、端末 A の ./status.sh と端末 B のエラーを確認する。

Run 中に Correlations を押す。外部版（--live04）では L0 と L1～L5 の相関を X・Y 別に確認できる。L5 が Inactive のままなら6番目の入力を確認する。L3 × L4 を含む全15組が必要なら、手順2の起動コマンドを ./eic.sh --live-local に替えて従来版を使う。

Tracks を押し、Run ID と Resolved tracks（採用飛跡数）を確認する。外部版には飛跡数や残差の分布が表示される。直近32本の個別の飛跡図は従来版でのみ表示される。

Track monitoring disabled と出たら、その画面のデータには飛跡情報がない。今回の Run ID と端末 B の表示を確認する。古い画面なら再読み込みする。収集中に監視端末を閉じない。

## 5　送信を止め、Web で Stop を押す

実機担当者に送信停止を依頼する。全6面の送信終了を確認し、./status.sh で転送量と下流の処理が落ち着くまで待つ。

Web コントローラーで Stop を1回押し、全台が Ready に戻るまで待つ。端末 B で MXCR MATCH が6面分出てから、LIVE MATCH と VERIFIED Run が出ることを確認する。MXCR MATCH は Sampler の受信量、両系統への転送量、MxcrSink の書き込み量、ファイルサイズの一致を示す。端末 A で次を実行する。

```bash
./status.sh
```

VERIFIED Run の番号と TFB END の failed=0、pending=0 を確認する。WITH DATA LOSS は欠番を検出した状態。failed は破棄、pending は停止時点で揃わなかった TF の件数。omitted は MXTFB が検出した欠番数。欠番数と Run 番号を記録し、完全なデータとして扱わない。6面のファイルサイズと EIC の保存先を記録する。EIC の receiver/reco.jsonl に解析結果がある。1つ目の URL で面どうしの相関を確認する。2つ目は数値を保存するための CSV ファイル。

`http://DAQ_HOST:18084/beam.html`

`http://DAQ_HOST:18084/tiles.csv`

## 6　同じ構成で次の Run を始める

ここで終了する場合は手順7へ進む。続ける場合は端末 A・B を開いたままにする。前の Run の画面を確認し、必要な結果を保存する。受信が空、照合エラー、または VERIFIED Run が出ない場合は次の Run を押さず、責任者に連絡する。

全台が Ready で、Next が前回の番号より1増えたことを確認する。例として Run 53 の次は 54。Service と Instance を両方 all にして Run を1回押す。Init、Reset、端末での再起動は不要。EICrecon の切り替え中はもう一度押さない。端末 A で次を実行する。

```bash
./status.sh
```

Web で全台の Running と、端末 A で新しい Run 番号と plane 0～5 の listening を確認する。確認後に実機担当者へ送信開始を依頼し、監視ページを再読み込みする。新しい EIC のパスを記録する。以後は手順5と6を繰り返す。切り替えエラーが出た場合は送信を始めず、端末 B の表示を責任者に伝える。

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
