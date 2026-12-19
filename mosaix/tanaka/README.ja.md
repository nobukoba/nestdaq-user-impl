Language: [English](README.md) | [日本語](README.ja.md)

# MOSAIX 引き継ぎガイド — ARTEMIS・JSROOT と EICrecon 接続

このページだけで、初回起動から結果の確認、停止、再実行まで進められます。対象は [feature/mosaix-artemis-online](https://github.com/nobukoba/nestdaq-user-impl/tree/feature/mosaix-artemis-online) です。

**確認できること**　実RAWを6面同時に再生し、FileSink の DQM 出力から ARTEMIS の THttpServer を通して、JSROOT のヒット分布と3D飛跡候補を1ページに表示します。同時に MXTFB から EICrecon への全件受信を検査します。

**検証済みの結果**　9,500 TF、499,817 ヒット、直線候補410本。FileSink の保存データと DQM の内容は一致しました。飛跡は Python で計算しています。EICrecon の物理イベント再構成と ACTS は別作業です。

## 初回起動（コピペ1回）

対象は KEK PF-AR 2026年12月17日 19時32分54秒の6面・9,500 TFです。Mac で Docker Desktop を起動し、新しい作業フォルダで以下のブロック全体を一度だけターミナルに貼り付けてください。Git、patch、Python 3.9 以上と pip、curl、shasum、RAW 共有元へのアクセスが必要です。

```bash
(
  set -e
  docker info >/dev/null
  git clone --branch feature/mosaix-artemis-online --single-branch https://github.com/nobukoba/nestdaq-user-impl.git mosaix-online
  cd mosaix-online
  bash mosaix/tanaka/build.sh
  python3 mosaix/run9500.py ../raw-9500
  MOSAIX_RECORD=1 bash mosaix/tanaka/online.sh ../raw-9500
)
```

実RAW再生中は[統合画面](http://127.0.0.1:5958/tracks/monitor.html?view=tracks)、完了後は[繰り返し再生](http://127.0.0.1:5958/tracks/monitor.html?replay=1)を自動で開きます。開かない場合はリンクをクリックしてください。動画保存には画面収録を使います。この手順では **5958** を使います。下記の 5957 は録画なしで起動した場合専用です。

### 成功の確認・停止・再実行

1. 2D と3D の両方が 9500 TF に到達し、499,817 hits、計410本と表示されることを確認します。端末では `FileSink / DQM MATCH`、`MXTFB EOS ACK`、`ARTEMIS complete` を確認します。
2. ブラウザで繰り返し再生する間はコンテナを残します。画面が開かない場合は `docker logs --tail 30 mosaix-jsroot-replay` と `docker ps -a` で確認します。リンクは実行した Mac で開いてください。
3. 終了時は、自分が起動した試験用コンテナであることを確認し、`docker rm -f mosaix-jsroot-replay` で停止・削除します。ホストの保存データは残ります。
4. 初回コマンドの括弧内の移動は終了時に元に戻ります。再度 RAW から実行する場合は、最初の作業フォルダから次を実行します。

```bash
(cd mosaix-online && MOSAIX_RECORD=1 bash mosaix/tanaka/online.sh ../raw-9500)
```

以下は詳細確認用です。初回起動後に残りのコマンドを順番に実行する必要はありません。

## 入力と接続構成

RAW はリポジトリに含めていません。既に plane0.mxcr ～ plane5.mxcr がある場合は取得行を省き、online.sh の最後の引数をそのディレクトリに変更します。取得には共有元へのアクセスが必要です。これ以降は、初回の作業フォルダから `cd mosaix-online` でリポジトリ直下に移って実行します。

録画なしの通常版は[統合画面を開く](http://127.0.0.1:5957/tracks/monitor.html?view=tracks)。URL の 127.0.0.1 は実行した Mac を指します。再生中に6面の分布と3D候補数が増え、両方が 9500 TF になるまで確認します。最後に端末で ARTEMIS complete を確認します。

```text
実RAW → feed.py → 田中さんのSTFB（互換パッチ版）×6 → 標準TFB
  ├─ out → MXTFB → 熊岡さんのTelescopeZmqEventSource → 親Timeslice照合
  └─ decimator → FileSink → mosaix.dat
                    └─ dqm → collect.py → stream.tf → ARTEMIS → JSROOT
```

標準TFB本体は変更せず、out は MXTFB 専用に保ちます。PUSH に受信先を追加するとデータが分配されます。ARTEMIS は完全な TF を追いかける専用入力を使います。FileSink から直接 SUB 接続する構成は未検証です。

## 合格条件と切り分け

起動時に表示される Results と FileSink DQM copy のパスを記録してください。毎回別のディレクトリが作られます。

| 確認先 | このデータでの期待値 |
|---|---|
| test9500.*/FileSink.log と filesink-verification.txt | PostRun done、開始基準・ガード込み 9502 組、保存データ本体と DQM が 241,098,340 バイト一致 |
| test9500.*/MXTFB.log、eos.json、verification.txt | EOS ACK、9500 親 Timeslice、499,817 RawTrackerHits が元RAWと全件一致 |
| monitor.*/final.json | Complete、最終 ID 51836、窓外の空 DATA 12 件 |
| monitor.*/Tracks.root.json と tracks.json | 6面、72タイル、410直線候補、2460重心。後半の検証区間は200候補 |

上記は mosaix/build/ 以下にあります。3D は [tracks.py](tracks.py) の独立した直線フィットです。熊岡さんの [EICTelescopeOnlineAlignment](https://github.com/11kumaoka/EICTelescopeOnlineAlignment/tree/2a58000f4da4ee95888d7214e62dd51a9fb62be0) は [build.sh](build.sh) が固定コミットから取得します。このブランチで確認する範囲は親 Timeslice の受信までです。別作業の TrackerHit 再構成、ACTS、物理イベント展開は含みません。

- 画面が出ないときは docker ps -a と docker logs mosaix-jsroot-dqm で起動状態を確認します。5957 の競合や Docker の権限エラーを確認し、別の DAQ は停止しないでください。
- Idle が続くときは stream.tf の増加、FileSink.log、TFB.log、空き容量を確認します。モニター受信が止まると本線も待つことがあります。連続運転前に切断時の動作を検証してください。
- 新しいランではトリガー範囲、12窓、マスク、相対位置補正と合格条件を見直してください。410 本はこの切り出し専用の確認値です。

## 録画用の繰り返し再生

```bash
MOSAIX_RECORD=1 bash mosaix/tanaka/online.sh ../raw-9500
```

完了後に[リプレイ画面](http://127.0.0.1:5958/tracks/monitor.html?replay=1)を開きます。[record.py](record.py) が保存した表示を再生します。動画ファイルは生成しません。保存時点の数は処理速度で変わります。録画は画面収録を使い、必要に応じて一時停止、最初から、速度変更、繰返しを選びます。終了後は自分が起動した専用コンテナと確認してから `docker rm -f mosaix-jsroot-replay` で停止します。通常版の停止は下記を参照してください。ホスト側の保存データは残ります。

## モニターなしで受信だけを試す

Mac + Docker Desktop（linux/amd64）。Git、patch、Python 3 と pip、curl、shasum が必要です。作業先はこの変更が入った nestdaq-user-impl です。既存の10窓デモとは別の設定で、RunControl の RUN をスクリプトから発行します。Web画面の操作は不要です。


リポジトリのルートで実行します。初回はコンテナイメージとソース、12月17日19時32分54秒の実TRIGGER版ZIPを取得します。既に展開した6面があれば取得行を省き、run.sh に plane0.mxcr ～ plane5.mxcr があるディレクトリを指定できます。

```bash
bash mosaix/tanaka/build.sh
python3 mosaix/run9500.py ../raw-9500
bash mosaix/tanaka/run.sh ../raw-9500
```

2回目からは最後の行だけで再実行できます。ソース変更後は再ビルドしてください。ビルドには [固定した2イメージ](images.sh) を使います。TANAKA_REPO、EIC_REPO にローカルGitの絶対パスを指定すると、そこから固定コミットを展開できます。成果物は mosaix/build/tanaka.*、実行ログは毎回別の mosaix/build/test9500.* に置きます。専用コンテナを使用し、ポートは公開しません。ガードで自動終了します。

## コードの構造と接続の変更

1. [田中さんの原本](https://github.com/kokircnp/MosaixSTFBuilder/tree/9513af8661586d9d3cb7ecba7349fa76535da1f5) は変更せず、ビルド用コピーに [差分](stfb.patch) を適用します。feed.py が6つのPUSHで各RAWのバイト列を分割送信し、MosaixSTFBuilder::HandleData が MxcrParser、MosaixSTFSplitter を順に呼びます。STF生成は6プロセスのC++ Deviceが担当します。
2. 原版は最初のIDを1とし、開始TRIGGERのID−1で次の境界までを出力します。逆行DATAを除き、HEARTBEAT・READOUT_STATUS・ファイルヘッダーを送信しません。今回の差分は任意の開始IDを受け、その後の連番を検査します。終端TRIGGERを含めてそのIDをSTFに使用し、最初のSTFにMXCRヘッダーを含めます。全レコードを元の順で維持し、HBFヘッダー16 Bを付けます。末尾パディングはありません。
3. SPADI標準TimeFrameBuilderは無変更です。TDC用HBF検査をオフにし、TFヘッダー＋6組のSTF/HBFをMXTFBで検査します。13パート、FemID 0～5、長さ、TF/STF/終端TRIGGER ID、面ごとの12窓幅を照合します。
4. MXTFB の --run9500 --windows 12 はこの切り出し専用です。42335から各面のIWC起点を取得し、42336～51835を送信連番0～9499に変換、51836はガードとしてEOSを送ります。範囲外の空DATAは記録し、範囲外ヒットはエラーにします。
5. MXTF FlatBuffersをETZ1 v3のREQ/ACKで送り、[熊岡さんのコード](https://github.com/11kumaoka/EICTelescopeOnlineAlignment/tree/2a58000f4da4ee95888d7214e62dd51a9fb62be0) に12窓互換処理を加えた TelescopeZmqEventSource と MosaixParentAudit で受けます。物理トリガーへの分割、ACTS飛跡再構成、実機での連続運転は試験範囲外です。

## 判定

MXTFB.log の EOS ACK、eos.json、received.jsonl を確認します。verify.py は別途元RAWを復号し、全親Timesliceの連番、開始時刻、cellID・信号値・相対時刻と重複数を比較します。最終行は次のとおりです。

```text
MATCH 9500 parent timeslices, 499817 RawTrackerHits [60467, 7865, 70750, 13417, 21584, 325734]
```

JANAの物理イベント数は0です。log の TimesliceSource と TimesliceMap1 の完了件数がそれぞれ9500であることを確認してください。時間窓は公称50 µs、cellIDは開発用です。feed.py はACKを確認しながら送る検証用リプレイヤーで、実時間レートの保証はありません。

## ARTEMIS の Web モニター（Mac と Docker Desktop）

上のビルドとRAW取得の後、run.sh の代わりにリポジトリのルートで実行します。

```bash
bash mosaix/tanaka/online.sh ../raw-9500
```

[JSROOTで6面と3D飛跡を開く](http://127.0.0.1:5957/tracks/monitor.html?view=tracks)。自動で開かない場合は端末に表示されたリンクを開きます。再生後も最終画面を保持します。次の再生前にモニターを停止・削除します。

```bash
docker rm -f mosaix-jsroot-dqm
```

- spadi-devel-full の ARTEMIS で [Online.C](Online.C) を実行し、読み取り専用の THttpServer を起動します。ホストの公開先は 127.0.0.1 のみです。X11 は不要です。
- 標準TFBの out は MXTFB → EICrecon 専用です。decimator で全TFを FileSink の in（5904）に複製し、FileSink は非圧縮 mosaix.dat を保存しながら dqm（PUSH → PULL、5903）にも送ります。独立した [受信処理](collect.py) が毎回新しい build/monitor.*/stream.tf に約241 MB書き（保存分と合わせ約482 MB）、ARTEMISが完全なTF単位で追尾します。ブラウザを閉じても受信は続きます。複製の受信停止やディスク不足でTFBが送信待ちになる可能性があるため、この手順は9500 TFの再生試験専用です。ガードを含む9502組の受信後、専用ValkeyでFileSinkだけにSTOPを送ります。件数指定で停止するとこのイメージではPostRunを通らず終端が欠落します。check_sink.py が304 Bずつのヘッダー・トレーラーと、DQMとの全バイト一致を確認します。
- 42336～51835の累積、各面のマスク前ヒット数と公称収録時間（1 TFあたり600 µs）で割ったレートを表示します。暫定座標で8×8画素を集計し、灰色は有効窓のDATAなし、タイル内の白はヒット0です。Idle は2秒以上更新なし、Complete はガード受信済みです。異常時は最後の正常な分布とエラーを表示します。EICrecon の成否は端末で別途確認します。
- MacのROOTで保存済み非圧縮FileSinkの復号とHTTP用JSON生成を確認できます。次のコマンドは待受ポートを開きません。

```bash
root -l -b -q 'mosaix/tanaka/Online.C("../run9500/mosaix.dat",true)'
```


### 3D 飛跡候補

統合画面では2Dと3DをJSROOTで描画します。ARTEMISのTHttpServerに登録された Overview と Tracks はそれぞれ独立に更新されるため、再生中はTF数に差があります。TrackView.h が tracks.py の計算結果から TH3D、TPolyMarker3D、TPolyLine3D を含む TCanvas を生成します。ドラッグで回転、ホイールで拡大縮小できます。区間と表示本数を選び、スライダーで候補を移動します。[旧3D画面](http://127.0.0.1:5957/tracks/view.html) も利用できます。
大田さんの12月18日18時05分の例に合わせ、Store.cxx をイメージ内でビルドし、art::v1::TStreamingEventStore 派生クラスを IsOnline=1 で初期化します。入力は完全なTFを渡す専用TDataSourceです。標準のRedis探索・ZMQ SUBは使いません。Process と GetTimeFrame を通し、MOSAIX用に GetHeartBeatFrame を上書きしています。
tracks.py は受信済みの画素から再計算します。hot9500.json は同じ全9500 TFで100回以上の画素、offsets_mm.txt は前半の相対補正です。P5のGTA 2・11も除外します。面順1,0,2,3,4,5、P0基準±1窓、5面・6面最大残差200 µm、P5外挿差300 µm。前半210、後半200候補。重複排除により途中の候補は変動します。EICreconの飛跡ではありません。最終データは build/monitor.*/tracks.json に保存されます。

3D のタイル境界は初期表示で有効です。「タイル境界」で非表示にできます。面と重心に同じ XY 平行移動を適用し、回転補正は含みません。

## 次に引き継ぐ作業

| 項目 | 現状と次の確認 |
|---|---|
| ARTEMIS 入力 | [collect.py](collect.py) と [MosaixStore.inc](MosaixStore.inc) が完全な TF を渡します。標準オンライン入力への移行時は欠落、遅延、切断時の本線への影響を評価します。 |
| 飛跡と位置補正 | [tracks.py](tracks.py) の C++ 移植時は後半200候補の ID・窓・重心を照合します。現在の補正は XY 平行移動のみです。回転と別ランでの精度は未検証です。 |
| EICrecon | このブランチの判定対象は親 Timeslice です。再構成を統合する際は [build.sh](build.sh) の固定版と相手側のスキーマ、12窓、cellID を照合してください。 |
| 実機運転 | 現状は有限長の再生試験用です。長時間運転前に保存容量の管理と DQM 停止時の挙動を確認してください。 |
