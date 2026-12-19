# Appendix　構成の選び方・試験結果・ファイルの場所

## 構成の選び方と過去の試験結果（P5 を外す前の6面試験）

実機04は TCP 18880～18884 と 18886 の6面。18885 は使わない。TFB の sources=6/6 を確認する。実機01～03・05～07 の MOSAIX 入力は5面、再生01～06は6面。

2026年12月19日、実機用5構成を DAQ PC 内のループバックで、再生5構成を保存ファイルの自動送信で検証した。10通りとも daq-webctl の WebSocket で Run・Stop を実行し、一括終了まで確認した。実センサーと遠隔画面でのボタン操作は未試験。

01　MXCR をそのまま保存する。6ファイルすべて入力とバイト単位で一致。

02　FileSink 形式で面ごとに保存する。6ファイルともヘッダーとトレーラーを除いた本体が入力と一致。

03　6面をまとめた時間フレームを保存する。9,502 TF から復元した6面のデータが入力と一致。

04　EICrecon で Web 監視　｜　9,500 Timeslice、499,817 ヒット。元の6面との照合に合格。実機04の MXCR 保存は独立した Web 制御環境で Run 68 の各面先頭約1.1 MB を2回送信し、5面で入力・保存・転送が一致した。実機と EICrecon を含む同時収集は未試験。 実機04の6面分離試験では Run 60 の抜粋から FEM ID 6 の Trigger 25031 を除き、25032 以降の処理継続と6ファイルの一致を確認した。EICrecon までの試験は99 TF、7,943ヒット、採用飛跡0本。停止時は TFB の pending=1。実機からの送信は未試験。

05　ARTEMIS と EICrecon を同時監視。FileSink と DQM のデータが一致した。実機用の試験で 241,073,044 バイト、再生で 241,098,340 バイト。どちらも直線候補410本。

以下は再生04の入力を Run 60 に変更する前の試験記録。TFB の送信失敗と未処理はすべて0件。03 と再生 04・05 は9,502 TF。実機用 04・05 は最初の境界を含め9,501 TF を送信し、開始番号を0に変えて9,500区間を解析した。実機では6面の連続した共通トリガーと 50 µs × 12 窓を前提にする。マスク・位置補正は既存データに基づく参考値。

実機 06・再生 06　RCNP の EICrecon に転送する。DAQ PC 内の分離試験では TCP 20570 で Run 65 の256 TF（5,076ヒット）を処理し、Web の TCP 8084 で HTTP 200 を確認した。RCNP への転送、速度、連続 Run は未確認。

07（実機のみ）　MOSAIX 6面と TLU を別々に記録する。設定を展開し、TFB の入力が6面だけであることを確認した。上記の試験には含まれず、TLU への接続、保存、Web からの連続 Run は未試験。

現地操作と Chrome Remote Desktop では、どちらも DAQ PC 上で端末とブラウザを開く。KEK 内の別 PC で Web 制御画面を使うには、daq-host の名前解決、TCP 18083 への接続許可、サーバー証明書の信頼設定が必要。監視用の端末 B・C は DAQ PC で起動し、監視担当者は daq-host を名前解決できる PC のブラウザを使う。EICrecon は TCP 18084、ARTEMIS は TCP 5957 を使用する。監視画面は KEK 側のアドレス 192.0.2.10 で読み取り専用。DAQ PC のファイアウォールでは、接続元 許可されたネットワーク から 192.0.2.10 宛てに限り、監視用の2ポートを許可した。再起動後も有効。別 PC から開けない場合は DAQ PC で同じ URL を開き、ネットワーク担当者に接続許可を確認する。

Web 制御の HTTPS・WSS は 0.0.0.0:18083 で待ち受ける。対象は本体、KEK 側、検出器側を含む全 IPv4 インターフェース。ブラウザには daq-host を使う。内部の daq-webctl は 127.0.0.1:18086、専用 Valkey は 127.0.0.1:16381。接続元 IP の制限とパスワード認証は設けていない。接続できる人は誰でも Run・Stop を操作できるため、シフト担当者間で操作する人を決める。今回の監視用設定では Web 制御用の TCP 18083 のルールは変更していない。

自己署名証明書を使用する。警告は無視せず、管理者が DAQ PC 上の /home/spadi/kobayash/run/web-private/server.crt を確認する。秘密鍵は持ち出さない。

## A　DAQ PC の専用バイナリ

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

/home/spadi/kek-2026ARTBL11/containers/spadi-devel-full.sif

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

## B　起動・停止スクリプト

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

## C　監視・結果照合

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

## D　データの保存先

手順書で選んだ「実機 01」「再生 02」などの構成名を探す。下の例は Run 44。ファイル名の 000044 を、記録した Run 番号の6桁表記に読み替える。

### 実機　センサーから受け取ったデータ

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

保存先は /home/spadi/kobayash/data/00/ ～ /home/spadi/kobayash/data/05/。6番目の入力は FEM ID 6 でも data/05/ に保存する。ファイル名は run と6桁の Run 番号に .mxcr を付けたもの。Empty を含む TCP 受信データを STFB の処理前に保存する。同名ファイルが1つでもある場合は開始しない。既存ファイルを削除せず Run 番号を確認する。

実機 05　ARTEMIS と EICrecon で監視・保存（1ファイル）

5面まとめて　/home/spadi/kobayash/data/00/run000044.dat

実機 06　RCNP の EICrecon で監視（DAQ PC に収集ファイルなし）

RCNP の ~/mosaix-rcnp-06/run/live/run000044/ に保存。receiver/ に解析結果とログ、snapshots/ に監視画面用のデータがある。

実機 07　MOSAIX 5面と TLU を同時に別ファイルへ保存（2ファイル）

MOSAIX 5面　/home/spadi/kobayash/data/00/run000044.dat

TLU　/home/spadi/kobayash/data/01/run000044.mxcr

この構成では 00 が MOSAIX、01 が TLU を表す。

### 再生　保存済みの6ファイルを流した結果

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

### 今回の Run の保存先を確認する

DAQ PC の端末で次の2行を実行する。DATA は収集データの保存先、DAQ はログの場所。実機 07 では TLU DATA も確認する。再生 04・実機 06・再生 06 は監視専用のため DATA は表示されない。

cd /home/spadi/kobayash

./status.sh

Stop 後に、記録した Run 番号とファイル数を確認する。ファイルが足りない、.mxcr が 0 バイト、または .dat が 608 バイト以下の場合は、次の Run を始めず責任者に伝える。旧設定で data/ 直下に保存したファイルは移動していない。

### 監視結果とログの場所

04・05 の監視結果は ./status.sh の EIC、05 の ARTEMIS の結果は ART に表示される。実機は live、再生は replay の下に、起動日時ごとのフォルダーができる。

/home/spadi/kobayash/run/monitor/live/

/home/spadi/kobayash/run/monitor/replay/

EIC の receiver/reco.jsonl には再構成結果、snapshots/beam.html には面間相関が入る。ART の stream.tf は監視用の照合データ。05 で保存した収集データは上記の 00/run000044.dat に相当する。

機器のログは /home/spadi/kobayash/run/logs/daq-日時/ にある。Web と Valkey のログは同じ run/logs/ の daq-webctl.log と valkey.log。 実機04・05では、ログフォルダーの monitor-000053.txt などに各 Run の監視結果のパスが残る。

run/current-daq、run/current-eic、run/current-art は、それぞれ最後に起動したときのパスを記録するファイル。過去の Run を探すときはシフト記録の Run 番号とパスを使う。

### Run 番号と上書き防止

Web の Auto increment at RUN-Stop で番号が進む。初期化だけでは進まない。次回起動時は保存した次番号と使用済み番号の次の値を比較して大きい方を使う。受信0件でも Run 開始済みなら番号を再利用しない。番号の引き継ぎには /home/spadi/kobayash/numbering.py と run/next-run-number を使う。

実機・再生の構成 02、03、05 と実機 07 の MOSAIX 側では、FileSink の openmode create で同名ファイルへの上書きを防ぐ。実機・再生の構成 01 と実機 07 の TLU 側では、MxcrSink が同名ファイルの有無を確認する。重複した場合は既存ファイルを削除せず、Stop 後に未使用の Run 番号を確認する。

## E　再生に使う入力データ

再生 04 専用　/home/spadi/kobayash/run/replay04-run000060-13000/plane0.mxcr ～ plane5.mxcr。原本は data/00 ～ data/05 の run000060.mxcr。開始境界は ID 25000。時間窓で DATA を整理し、同じタイル・窓の重複は空レコードだけを除外した。欠けたデータは補っていない。照合は verify_long.py が行う。

再生 01・02・03・05・06 の入力は次の場所にある plane0.mxcr ～ plane5.mxcr。nc6.sh が6面分を送信する。再生結果は D の replay/data/ に保存する構成と、監視専用の再生 04・再生 06 がある。

/home/spadi/kobayash/run/raw9500/

/home/spadi/kobayash/nc6.sh

上記 raw9500 の元の6面データは以下のディレクトリの plane0_20261217_193254.mxcr ～ plane5_20261217_193254.mxcr。原本は変更していない。

/home/spadi/kek-2026ARTBL11/user/tkoki/cnsbridge_import/received_6planes/

## F　試験記録

### 実機・再生 04・05　Tracking と連続 Run の分離試験

/home/spadi/kobayash/kek_geometry.py が田中さんの mosaix/tanaka/tracks.py に合わせて面順 P1 → P0 → P2 → P3 → P4 → P5、上流からの距離 0、49、106、260、318、374 mm を設定する。ビーム方向は全体 X（原点から150 mmを加算）。画素ピッチは22.8 × 20.8 µm。タイル6～11は行方向を反転する。

実機04は6面で有効面マスクは 0x3F。実機05・06は /home/spadi/kobayash/opt/bin/MXTFB5 が有効面マスク 0x1F を送る。実機05では opt/libMosaixStore5.so と src/artemis5/tracks.py を使用し、P0 の前後1窓で5面直線を求める。最大残差は200 µm。再ビルドは spadi-devel-full 内で /home/spadi/kobayash/build-five.sh を実行する。

実機04専用の Sampler は /home/spadi/kobayash/opt/bin/MosaixBridgeSampler04。ソースは /home/spadi/kobayash/src/MosaixBridgeSampler04.cxx。再ビルドは spadi-devel-full 内で /home/spadi/kobayash/build-raw04.sh を実行する。 実機04の STFB と MXTFB は /home/spadi/kobayash/opt/bin/ の MosaixSTFB04 と MXTFB04。ソースは /home/spadi/kobayash/src/live04-six/。再ビルドは spadi-devel-full 内で /home/spadi/kobayash/build-live04-six.sh を実行する。

実機04の ./eic.sh --live04（--live も同じ）と実機05の ./eic.sh --live05 は Apptainer の opt/eic.sif から /home/spadi/eic/EICTelescopeOnlineAlignment/build/step1 を読み取り専用で参照する。TelescopeStreaming、MosaixParentAudit、MosaixSplitting、MosaixTracking、MosaixMonitoring の5プラグインを使用する。終了照合に必要な receiver/reco.jsonl は /home/spadi/kobayash/src/live04-reco/Live04Reco.so が作成する。分離試験では5面の13,000 TF、249,554ヒット、飛跡5本を確認した。実機入力での外部版の通し試験は未実施。

実機04～06と再生04は /home/spadi/kobayash/alignment/run60_mm.txt を使用する。Run 60 の Trigger ID 25001～31500 から求めた面ごとの平行移動量（mm）。回転補正は適用しない。実機05では EICrecon と ARTEMIS の飛跡・3Dタイル境界に同じ補正を適用する。再生05・06は別の入力データに合わせ、 src/artemis/offsets_mm.txt を使う。

再生04は Run 60 の Trigger ID 25001～38000。13,000 TF、1,014,729ヒット、3,576 PhysicsEvents、採用飛跡5本。再生05は従来の9,500 TF、499,817ヒット、4,343 PhysicsEvents、採用飛跡939本。いずれも Apptainer 内で MXTF を入力し、全ヒットと座標を照合した。 再生05の入力で Run 60 の補正に切り替えると、同じ9,500 TFで EICrecon の採用飛跡が939本から5本に減ることを2回確認した。

全ペア相関の分離試験では、Run 60 の P0～P4 を抽出して13,000 TFを処理した。L3 × L4 は X、Y 各12,642対。全10組の件数が再構成ヒットからの独立集計と一致した。6面の再生04・05も全15組が一致。5面の Run 60 では比較した2種類の位置補正で採用飛跡がいずれも5本だった。RCNP への展開と実機の通し試験は未確認。

再生04・05は試験用ポートで各2回、6面分の nc 送信を照合。4構成の Web Run の判定は模擬状態で確認。稼働中の DAQ では変更後の一貫試験を実施していない。

### 再生01～03 の連続 Run 試験

隔離した試験環境で、再生01は Run 44・45、再生02は Run 46・47、再生03は Run 48・49 を使用した。各構成で初期化は1回。Web コントローラーの通信経由で Run と Stop を2回ずつ実行した。試験では Stop 前に次番号を1増やした。

6回とも送信は各 Run につき1回。毎回6面の入力と保存内容が一致した。再生03は2回とも TFB END の sent=9502、failed=0、pending=0 を確認した。

/home/spadi/kobayash/run/test-1797666581/run/logs/

### 旧設定の試験記録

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

## G　ソースと再ビルド

/home/spadi/kobayash/build.sh

/home/spadi/kobayash/eic-build.sh

/home/spadi/kobayash/src/nestdaq-user-impl/

/home/spadi/kobayash/src/MosaixSTFB.cxx

/home/spadi/kobayash/src/MosaixSTFBReplayer.cxx

/home/spadi/kobayash/src/mxtf/mosaix/MXTFB.cxx

/home/spadi/kobayash/src/eic/

/home/spadi/kobayash/src/artemis/

稼働中に再ビルドしない。通常の再生試験ではビルド不要。専用コピーのベースは nestdaq-user-impl fc37cd7、ARTEMIS 7c141de、相関表示 0079ac1、EICTelescopeOnlineAlignment 06963e0。実機用・再生試験用の設定は別管理。直接ファイルを読む MosaixSTFBReplayer は保存のみで、通常の運用には使わない。 指定ブランチの MosaixSTFB.cxx からクラス名とヘッダー参照を変更したものが MosaixSTFBReplayer.cxx。受信用の MosaixSTFB.cxx は同じソースを基に送信待ちを120秒に延長した。ビルド対象は /home/spadi/kobayash/src/nestdaq-user-impl/ 内の同名ファイル。

## H　実機用スクリプトの試験範囲と設定の根拠

実機 01～05 は run-hardware.sh が実機の待受アドレスを設定する。ループバック試験では 127.0.0.1 の 19880～19885 を使用した。実機 04・05 は最初のトリガーを開始境界とし、以降は各トリガーで閉じた区間を解析する。新しいランに固定の終了番号は設けない。 実機05の連続 Run と03・05の 00 への保存変更は静的確認まで。過去の試験記録は変更前のもの。

実機用の設定は /home/spadi/kobayash/configs/ 以下の live_mxcr、live_file、live_stfb_tfb_file、live_stfb_tfb_mxtfb_eicrecon、live_stfb_tfb_artemis。起動は /home/spadi/kobayash/run-hardware.sh。田中さんの /home/spadi/kek-2026ARTBL11/user/tkoki/cnsbridge_import/ にある start_6samplers.sh、start_6sinks.sh と 20261217 の接続・保存ログを参照した。待受は専用 NIC に限定した。

実機07 は /home/spadi/kobayash/configs/live_stfb_tfb_tlu/ から実機03の設定を読み込む。Web の TLUSampler は /home/spadi/kobayash/opt/bin/MosaixBridgeSampler、TLUFileSink は /home/spadi/kobayash/opt/bin/MxcrSink。Run ごとに TCP クライアントとして 203.0.113.11:24 に接続する。

### RCNP の初回準備（実機 06・再生 06 共通）

receiver-host で Apptainer、Python 3、ss、tar と IP 198.51.100.21 を確認する。配布ファイルと展開先に約9 GB と解析結果用の空き容量が必要。旧版の ~/mosaix-rcnp は残す。

daq-host の通常の端末で次のコマンドを実行し、RCNP のユーザー名を入力する。配布物は EICrecon の Apptainer イメージ、プラグイン、ジオメトリ、監視・解析用ファイルを含む。

cd /home/spadi/kobayash/rcnp/releases/20261219-20570

read -rp "RCNP username > " U && scp mosaix-rcnp-06.tar mosaix-rcnp-06.tar.sha256 "$U@receiver-host:~/"

2ファイルの転送完了後、receiver-host の端末で次の1行を実行する。既存の展開先には上書きしない。

( set -e; umask 077; cd ~; sha256sum -c mosaix-rcnp-06.tar.sha256; mkdir mosaix-rcnp-06; cd mosaix-rcnp-06; tar -xf ~/mosaix-rcnp-06.tar; test -x eicrecon-rcnp.sh; test -s opt/eic.sif ) && echo RCNP-SETUP-OK

RCNP-SETUP-OK を確認する。受信機は TCP 20570 と Web 用 TCP 8084 を全 IPv4 インターフェイスで待ち受ける。認証はない。接続できる範囲はネットワーク側の設定による。端末 B の指定は 198.51.100.21、端末 A は receiver-host（DAQ PC では 198.51.100.20）。NAT 経由の実通信は未確認。

実機 06・再生 06 では、端末 A の /home/spadi/kobayash/rcnp-ready.sh が端末 B から転記した接続先と Run 番号を登録する。Web の Run 操作時には登録内容を照合する。受信側の生存確認は行わないため、必ず RCNP READY Run を確認してから登録する。Valkey は daq-host の 127.0.0.1:16381。MXTFB は各 TF の受信確認を待つので、実機収集の前に再生 06 の 9500 件で所要時間を測る。

## I　Codex への追加指示の要約

- 全構成を6面同時入力に統一する。

- 保存データは MXCR File → nc → MosaixBridgeSampler の経路で送り、実機用と再生用のスクリプトを分ける。

- 直接再生のファイルは保存する。

- 田中さんの領域を変更せず、/home/spadi/kobayash にビルドと設定を分離する。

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

## 参考資料

SPADI SAMPLER の使い方

MosaixSTFBReplayer の元ソース

eic-shell の導入

MOSAIX Beam Test — EICrecon 導入・運用手順
