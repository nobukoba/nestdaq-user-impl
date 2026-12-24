# APPENDIX｜Macでの入力と監視の設定

[操作手順に戻る](../../README.md)　設定は [settings.sh](settings.sh) に直接記入し、端末Aで ./check.sh → 端末Bで ./eic.sh → 端末Aで ./container.sh、./init.sh、./run-replay.sh の順に実行します。

## A　RAWの場所と再生区間

### Emacsで設定を変更する例

端末AのEmacsで [settings.sh](settings.sh) の2行目を確認します。

- **Run 60（約3.56 GB）** は `RUN=60` のままにします。
- **短い試験でRun 86（約17 MB）を使う場合** は、矢印キーで2行目に移動し、Ctrl+E で行末に進みます。Macの delete キーを2回押して `60` を消し、`86` と入力します。行全体が `RUN=86` になれば完了です。

**RAWデータの読み込み先を変える場合も、端末AのEmacsで `settings.sh` を編集します。** Google Driveの配布ZIPを使う場合は `INPUT=drive` のままにします。

例として、Macの「ダウンロード」内の `data` に `00`～`05` がある場合は、次の2行を書き換えます。

| 変更前 | 変更後 |
|---|---|
| `INPUT=drive` | `INPUT=run` |
| `RAW_DIR="$HOME/mosaix/data"` | `RAW_DIR="$HOME/Downloads/data"` |

### 配布ZIPから直接再生する（デフォルトの動作）

既定は INPUT=drive、RUN=60、EIC=kumaoka です。ZIP0～ZIP5 は1面につき1本です。Google Drive for desktop やZIPの事前保存は不要です。

① MacでDocker Desktopを起動し、端末Aで `./prepare.sh` を実行します。SPADI内で `emacs -nw settings.sh` を実行します。

② settings.sh の RUN を選びます。短い試験は RUN=86（約17 MB）、既定の RUN=60 は約3.56 GBです。全区間は START と FRAMES を空欄にします。

③ 6面ならURLをすべて残します。5面なら使わない面だけ空欄にします。例として Run 68 は RUN=68、ZIP5="" とし、ZIP0～ZIP4 を残します。

④ 保存してEmacsを閉じ、`exit` でMacに戻ります。`./check.sh` で面番号、ZIP内のファイル名、圧縮サイズと CHECK OK を確認します。索引の確認だけでは再生の成功までは分かりません。

⑤ 本文の手順2から進めます。全区間は ./run-replay.sh を起動するとデータ取得が始まります。STOP は TF received が出てから押します。

指定したRunの .mxcr.zst を部分取得し、SPADIコンテナで展開しながら送ります。通信は毎回必要です。ZIP全体や展開前の原本は保存しません。作業用の入力と結果は work/run.*/ に残ります。Run 60は元のRAWだけで約24.6 GBあり、結果用にも空き容量が必要です。

区間指定時は ./container.sh で切り出します。圧縮データの整合性を確認するため、通信量は指定Run全体の分です。Driveの制限や共有設定で取得できない場合は、下記のローカル入力を使います。

[配布投稿](https://chat.epic-eic.org/main/pl/978nbx97mbnaimqy4gyunb7ruo)　[00.zip](https://drive.google.com/file/d/1yHJkA4rY0ESH_LJLg5d7x-IBy0Mab5QO/view) ｜ [01.zip](https://drive.google.com/file/d/1cx9p6TIadvWrKSFCNeLwbvpp6nE8t-0D/view) ｜ [02.zip](https://drive.google.com/file/d/1EnUSbYM15FCUX0RRURem1bzRdvGIsF4P/view) ｜ [03.zip](https://drive.google.com/file/d/1Q2na8ZNLwiPQk-UqSCsokwrdGBwAm_n9/view) ｜ [04.zip](https://drive.google.com/file/d/1XafdPNxRjjL605JAs65W2ZmWxR64s8_k/view) ｜ [05.zip](https://drive.google.com/file/d/1oZxitJ-LW7dJDDZbqONIk7BMWDO0OlSz/view)

6面分の圧縮データがあるRunは 56、58、60、80、82、84～89、91、93～97、99、101 です。5面（00～04）は 68、70、72～75、79 です。配布ZIPの索引で確認した一覧です。全Runの正常終了は未確認です。

動作確認　Run 86の6面は2,797 TF・1,813,828ヒット、Run 58の6面は57,933 TF・3,958,974ヒット、同じRunの5面（L2除外）は57,933 TF・3,500,493ヒットで完走しました。Run 60は6面の索引と圧縮サイズを確認しました。

### 展開済みのRAWを使う

[共有ドライブのRAW原本](https://drive.google.com/drive/folders/1UexMCA8vgjybeHrdpxYPaiYsXGQ7jaKV) またはダウンロード済みの5本または6本のファイルを使います。ローカル再生ではRAWの再取得はありません。初回のDockerイメージとソース取得にはネット接続が必要です。

| 手元のファイル | settings.sh の指定 |
| --- | --- |
| Downloads/data/00/run000060.mxcr ～ 05/run000060.mxcr | `RAW_DIR="$HOME/Downloads/data"`、`INPUT=run`、`RUN=60` |
| Downloads/data/plane0.mxcr ～ plane5.mxcr | `RAW_DIR="$HOME/Downloads/data"`、`INPUT=planes`、`RUN` は元のRun番号 |

### 共有ドライブのRun一覧

空でない .mxcr の本数で分類しています。全区間の再生を確認した収集データはRun 58です。

6面（00～05）　Run 56、58、60、80

5面（00～04）　Run 68、70、72、73、74、75、79

Run 75・79 の 05 は0バイトです。Run 50・51・52・57・69 は全ファイルが0バイトです。Run 61・64・65 は .dat です。

- Run 60 の .mxcr　[00](https://drive.google.com/file/d/1OFRb1b0FkHnEJ9TzJXXjjy6zaYUmripq/view?usp=drivesdk) ｜ [01](https://drive.google.com/file/d/1kC2cTkzg7qwODcl6ngcVd5CdE4kAZR1L/view?usp=drivesdk) ｜ [02](https://drive.google.com/file/d/1s2kuCCerT2LZlGuZ4qdhl2OuC8dXZMcr/view?usp=drivesdk) ｜ [03](https://drive.google.com/file/d/1L1qJcXF1gIUkHm6XGsaLK9CZX5MyjPL9/view?usp=drivesdk) ｜ [04](https://drive.google.com/file/d/1bJO6EMYxpuwK1_m8Dn0jmmfLX_364khB/view?usp=drivesdk) ｜ [05](https://drive.google.com/file/d/1gcMYdi80sB2aCx74df6uwql85iwPwYEj/view?usp=drivesdk)
- [ePICの配布投稿](https://chat.epic-eic.org/main/pl/978nbx97mbnaimqy4gyunb7ruo) の圧縮データ　[00.zip](https://drive.google.com/file/d/1yHJkA4rY0ESH_LJLg5d7x-IBy0Mab5QO/view) ｜ [01.zip](https://drive.google.com/file/d/1cx9p6TIadvWrKSFCNeLwbvpp6nE8t-0D/view) ｜ [02.zip](https://drive.google.com/file/d/1EnUSbYM15FCUX0RRURem1bzRdvGIsF4P/view) ｜ [03.zip](https://drive.google.com/file/d/1Q2na8ZNLwiPQk-UqSCsokwrdGBwAm_n9/view) ｜ [04.zip](https://drive.google.com/file/d/1XafdPNxRjjL605JAs65W2ZmWxR64s8_k/view) ｜ [05.zip](https://drive.google.com/file/d/1oZxitJ-LW7dJDDZbqONIk7BMWDO0OlSz/view)

### 5面または6面をファイルごとに指定する

1. `settings.sh` の RAW_DIR を選びます。Google Drive の場合は下の切り替え手順を参照してください。
2. `INPUT=files` に変更し、RUN と各面のファイル名を合わせます。次は Run 68 の5面の例です。各行に別々の絶対パスも書けます。
3. 使わない面だけ `""` にします。例えば L2 がないときは `MXCR2=""` とし、L3～L5 は元の番号のままにします。6面の場合はすべてにパスを書きます。
4. 保存してEmacsを終了し、`exit` でMacに戻ります。`./check.sh` で面番号とファイル名を確認します。設定を変えたら EICrecon から起動し直します。

```bash
INPUT=files
RUN=68
MXCR0="$RAW_DIR/00/run000068.mxcr"
MXCR1="$RAW_DIR/01/run000068.mxcr"
MXCR2="$RAW_DIR/02/run000068.mxcr"
MXCR3="$RAW_DIR/03/run000068.mxcr"
MXCR4="$RAW_DIR/04/run000068.mxcr"
MXCR5=""
```

`INPUT=run` は RUN から6本の名前を自動生成します。MXCR0～MXCR5 の指定は `INPUT=files` のときだけ有効です。入力は同じRunの非圧縮ファイルを指定してください。

### Google Drive for desktop の展開済みRAWに切り替える手順

1. Finder で共有ドライブを開き、data の中に 00～05 があることを確認します。
2. 端末Aで `cd ~/mosaix-replay/mosaix/mac`、続いて `./prepare.sh` を実行します。SPADI内で `emacs -nw settings.sh` を実行します。
3. 既定の行を `# RAW_DIR="$HOME/mosaix/data"` にし、Google Drive 用の `RAW_DIR=` 行の先頭の `# ` を外します。実際の同期先に合わせてパスを直します。
4. `RUN` を選び、`INPUT=run`、`START=""`、`FRAMES=""` にして保存します。Emacsを終了し、`exit` でMacに戻ります。
5. `./check.sh` で各面のパスと `CHECK OK` を確認し、端末BでEICreconを起動します。

ダウンロード済みのRAWや外付けSSDも、手順3で有効にする行を変更します。

### 全区間の扱い

指定したRunの5面または6面を同時に読み、最後に始まった面の最初のTRIGGERから、最初に終わった面の最終TRIGGERまでを再生します。範囲は `range.txt` の opening（含まない）から closing（含む）までです。前後の片面だけのデータや未完のTFは補いません。全区間モードは記録された窓数（1～255）を使います。末尾の不完全なレコードは partial_bytes に記録して除き、途中のTRIGGER欠損はエラーで停止します。

- `RAW_DIR` は 00～05 の親です。既定は `$HOME/mosaix/data`。Google Drive for desktop の場合は `$HOME/Google Drive/Shared drives/SPADI Alliance/WG7/RawDataExample/KEK_PF_AR_MAPS_202612/daid-mini-01_home_spadi_kobayash/data` を使います。RAW_DIR は1行だけ有効にします。
- Drive はストリーミング設定で使用できます。Macの同期先が異なる場合は RAW_DIR に Finder で確認した data フォルダーを指定します。元の .mxcr は読み取りのみです。Run 60は6面で約24.6 GBです。Driveキャッシュに加え、並べ直した入力と解析結果の空き容量を用意してください。
- 各面の入力を少しずつ読み、32 TFの範囲で遅着を整理します。全区間モードでは同じ窓・タイルの非空パケットをすべて残します。空パケットは重複を除きます。通信待ちで一時的にファイル末尾に達しても、完了通知と最終バイト数を確認するまで待ちます。
- INPUT=sample の確認用データの期待値は 9,500 TF、499,817ヒットです。収集Runの件数は実データで決まります。

```bash
# 外付けSSDのRun 60全体
RUN=60
RAW_DIR="/Volumes/SSD/data"
INPUT=run
START=""
FRAMES=""

# 従来の再生04の区間だけを使う場合は上の2行を変更
# START=25000
# FRAMES=13000
```

手動でローカルに保存する場合だけ、配布された00.zip～05.zipを展開し、各フォルダーで必要な .mxcr.zst を解凍してください。配布ZIPをそのまま使う場合は `INPUT=drive` を選べば、解凍もSPADIが行います。.dat は入力できません。停止は指定数の `TF received` が出た時点です。

`INPUT=sample` を選び、`~/mosaix/raw9500/` がない場合だけ[12月17日のサンプル](https://drive.google.com/file/d/15JnWWmA3J06Y-7s6tap1elknSV0ZYf6B/view)を取得します。ZIPのSHA-256と面ごとのハッシュを検査します。取得に失敗した場合は展開した6ファイルを plane0.mxcr ～ plane5.mxcr に揃え、`INPUT=planes` と `RAW_DIR` を指定します。START と FRAMES が空欄なら、この形式でも6面共通の全区間を再生します。RUN は記録用のRun番号です。短く試す場合は `FRAMES=100` にします。

### START・FRAMESで区間を指定するとき

RUNは先頭のゼロを除いて指定します。例えば別のRunで `RUN=85 START=25000 FRAMES=100` を設定する場合、選んだ全入力のTRIGGER 25000～25101を事前に確認してください。値は例です。1 TFは12窓、1窓は50 µsです。末尾の次の境界まで読み、前後に届いたDATAを窓とタイルで整理します。空レコードのみ重複を除き、非空同士が衝突したら停止します。欠損を補間しません。全Runへの適用は保証しません。

[再生04の切り出しコード](../kek-daq/tools/prepare-run60.cpp)を基にしています。Mac版はファイルを直接5台または6台のMosaixSTFBに渡し、標準TFB → MXTFB → EICreconに送ります。実機用のTCP Samplerとnc6.shは使いません。

### 6番目の入力

[実機04の設定](../kek-daq/configs/live_stfb_tfb_mxtfb_eicrecon/params.sh)と[接続](../kek-daq/configs/live_stfb_tfb_mxtfb_eicrecon/topology.sh)では、Sampler_5 は基準ポート＋6を受信し、STFB_5 はFEM ID 6、MxcrSink_5 は 05 に保存します。[実機用MXTFB](../kek-daq/src/live04-six/MXTFB.cxx)が6を論理層L5に変換します。再生は保存順の0～5を使います。物理的な設置順や個別Runの配線は別途記録と照合してください。

## B　EICrecon

| 選択 | 使用するソース |
|---|---|
| `EIC=kumaoka`（標準） | [EICTelescopeOnlineAlignment 50313e6](https://github.com/11kumaoka/EICTelescopeOnlineAlignment/tree/50313e60db12b69a7237258100491d8538f5ab1c) |
| `EIC=kek` | [06963e0](https://github.com/11kumaoka/EICTelescopeOnlineAlignment/tree/06963e0a4e5912f8c3ab14cdb1978749b07e8874) と [KEKパッチ](../kek-daq/patches/eic.patch) |

```bash
EIC=kek
```

各版の初回に [固定Dockerイメージ](images.sh) でビルドし、MosaixZmqTransportTestとJSROOTのハッシュを確認します。TelescopeStreaming、MosaixParentAudit、MosaixSplitting（reconstructOnly）、MosaixMonitoringを使います。実機用トラッキングとアライメントは含みません。5569は専用のDocker内部ネットワークでのみ使用します。ホストには公開しません。

## C　結果と復旧

- 端末の Output が今回の保存先です。既定は `mosaix/mac/work/run.*`。入力のコピーと出力は毎回別フォルダーに残ります。WORK_DIRで変更できます。
- `receiver/events.jsonl` は各TFのヒット、`receiver/monitoring.root` は分布、`receiver/eos.json` は終了記録です。サンプルの再生用Run番号は1です。
- Missing が出たらファイル名と解凍先を確認します。Port busy の場合は既存のセッションを確認し、自分の分だけ終了します。中断は端末A、端末Bの順に Ctrl+C。Run番号が一致しない場合は端末Bを再起動します。監視が始まらない場合は `eic.log` と `web.log` を確認します。
- 単体試験は `cd mosaix/mac && ./test.sh` で実行できます。

## D　全区間の動作確認

`RUN=58` と Google Drive 用の RAW_DIR を設定し、共有ドライブの非圧縮MXCRを読み、標準の監視プラグインで開始境界163376から終了境界221309までを確認しました。期待値は 57,933 TF、3,958,974 ヒット、EOS 57,933 です。面02の末尾6バイトと面03の末尾18バイトは未完のため除外しました。これらの数値はRun 58専用です。

手動操作を省く場合は手順4で `AUTO=1 ./run-replay.sh` とします。端末Aで再生が終了しても端末Bで Enter を押すまでWebモニターを閲覧できます。EICreconは1回のEOSで受信を終えるので、次のRunでは端末Aから再起動します。

## E　Mac版のDocker環境

Macで追加するのはDocker DesktopとGitだけです。Macの標準シェルからスクリプトを実行します。再生中は次の2つのコンテナが動きます。

| 端末 | コンテナ | 担当 |
| --- | --- | --- |
| A | `mosaix-mac-daq` | SPADI。Driveの部分取得・zstd展開・C++による整形・NestDAQ・Replayer・結果照合 |
| B | `mosaix-mac-eic` | EICrecon。再構成、ROOTスナップショット、Webモニター |

### 設定をEmacsで編集する

1. Macの端末Aで `./prepare.sh` を実行します。
2. SPADIのシェルで `emacs -nw settings.sh` を実行します。
3. `RUN` などを編集し、Ctrl+X → Ctrl+S で保存します。Mac側の `settings.sh` に反映されます。
4. Ctrl+X → Ctrl+C でEmacsを閉じ、`exit` でMacに戻ります。
5. Macの端末Aで `./check.sh` を実行します。設定を変えたときは端末Bも起動し直します。

### 初回の準備

最初の `./prepare.sh` または `./check.sh` が [SPADI Allianceの公式SIF](https://github.com/spadi-alliance/spadi-container/releases/tag/build-20260930-1233utc-36715523239)（約450 MB）を取得します。[prepare-spadi.sh](prepare-spadi.sh) は一時コンテナでSHA-256を照合してDockerに取り込み、[spadi.Dockerfile](spadi.Dockerfile) でEmacsとzstdを追加します。初回はGitHub、Docker Hub、Alpine・AlmaLinuxのパッケージ配布先へのネット接続が必要です。

SPADIは `mosaix-local/spadi-replay`、EICreconは [images.sh](images.sh) に固定した `eicweb/eic_xl` を使います。コンパイル、事前確認、設定編集の一時コンテナは処理後に終了します。

### この構成での再生試験

Mac側のPython、C++コンパイラ、zstd、Emacsを使わずに確認しました。Google DriveのRun 86（6面・熊岡さん版）は2,797 TF・1,813,828ヒット、ローカルサンプル（L2を除く5面・KEK版）は9,501 TF・429,108ヒットで完走しました。両方のWeb画面からHTTP 200が返り、再生終了後も監視画面で最終結果を確認できました。

### Dockerの操作と確認

1. Macで Docker Desktop を起動し、`docker info` で接続を確認します。
2. Macの2つのターミナルで `cd ~/mosaix-replay/mosaix/mac` を実行します。端末Aで `./check.sh`、端末Bで `./eic.sh` を実行します。
3. EICrecon READY を確認後、端末Aで `./container.sh`、`./init.sh`、`./run-replay.sh` を順に実行します。各コマンドはMac側で実行します。
4. 別の端末で `docker ps --filter name=mosaix-mac` を実行し、`mosaix-mac-eic` と `mosaix-mac-daq` を確認します。内部の確認には `docker exec -it mosaix-mac-daq bash` を使います。`exit` でMacに戻ります。
5. 再生と終了はREADMEの手順5・6に従います。手動操作の代わりに自動試験を行う場合は、最後の起動コマンドだけ `AUTO=1 ./run-replay.sh` に変更します。

## F　AIにインストラクションとGitHubを読ませるには

1. [Googleドキュメント](https://docs.google.com/document/d/1s2oPpeQfDUKLz2UwgH31M9OJ5QuxB0RqfjWgWUcezA0/edit)と[GitHubのMac用ブランチ](https://github.com/nobukoba/nestdaq-user-impl/tree/feature/mosaix-mac-replay)をAIに渡します。GitHub連携を使う場合は `nobukoba/nestdaq-user-impl` を読み取れることを確認します。
2. [AGENTS.md](../../AGENTS.md) → [README.md](../../README.md) → [mosaix/mac/APPENDIX.md](APPENDIX.md) → [mosaix/mac/settings.sh](settings.sh) の順に読ませます。
3. AIがリンクを開けないときは、手順書をPDFでダウンロードし、上の4ファイルと一緒に添付します。GitHubの「Code → Download ZIP」で取得する場合は対象ブランチを確認します。RAWデータのZIPは不要です。
4. 下の共通文と、目的に合う依頼文を1つ貼り付けます。実行を依頼する場合は、対象MacでターミナルとDockerを操作できるAIを使います。

**共通文**

> 次のGoogleドキュメントとGitHubの feature/mosaix-mac-replay ブランチを読んでください。
>
> 手順書　https://docs.google.com/document/d/1s2oPpeQfDUKLz2UwgH31M9OJ5QuxB0RqfjWgWUcezA0/edit
>
> GitHub　https://github.com/nobukoba/nestdaq-user-impl/tree/feature/mosaix-mac-replay
>
> AGENTS.md → README.md → mosaix/mac/APPENDIX.md → mosaix/mac/settings.sh の順に確認し、読めたファイルと参照したブランチを最初に報告してください。アクセスできない資料があれば、その名前と必要な添付を教えてください。

**手順を確認する依頼文**

> リポジトリの AGENTS.md、README.md、mosaix/mac/APPENDIX.md、settings.sh を読んでください。Mac＋Dockerで、Google Driveの配布ZIPからRun 86を6面・全区間、熊岡さん版EICreconで再生する手順を端末A・Bに分けて説明してください。設定変更箇所、想定通信量、Web画面のURL、成功の判断方法を示してください。今回は説明だけで、実行や変更はしないでください。

**Macで動作確認する依頼文**

> Mac上でRun 86の6面・全区間を INPUT=drive、EIC=kumaoka で自動試験してください。元の設定を控え、./check.sh から始め、端末BのEICreconと端末AのReplayerを分けて起動してください。AUTO=1 ./run-replay.sh で実行し、TF数、ヒット数、EOS、両Web画面の応答を確認してください。終了後は自分で起動したプロセスだけを終了し、設定を元に戻して、結果と未確認事項を報告してください。

**失敗したとき**　実行コマンド、Run、対象面、エラー前後のログを渡します。今回の Output 配下の `range.txt`、`mxtfb.log`、`receiver/eos.json`、`snapshots/latest.json` があれば必要箇所を添えます。個人パスや認証情報は伏せます。RAWや巨大な `events.jsonl` の添付は不要です。
