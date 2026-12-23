# APPENDIX｜Macでの入力と監視の設定

[操作手順に戻る](../../README.md)　以下の例はリポジトリ直下で、起動コマンド1行と入れ替えます。

## A　RAWの場所と再生区間

| 入力 | 既定のファイル | 既定の再生区間 |
|---|---|---|
| RUN なし | `~/mosaix/raw9500/plane0.mxcr` ～ `plane5.mxcr` | 最初のTRIGGERの次から9,500 TF |
| RUN=60 | `~/mosaix/data/00/run000060.mxcr` ～ `05/run000060.mxcr` | 開始境界25,000、終了ID 25,001～38,000 |
| その他のRUN | `~/mosaix/data/00/runNNNNNN.mxcr` ～ `05/runNNNNNN.mxcr` | START、FRAMESを指定 |

```bash
# 収集したRun 60を標準の場所から読む
RUN=60 bash mosaix/mac/replay.sh

# 外付けSSDの00～05から読む
RAW_DIR="/Volumes/SSD/data" RUN=60 bash mosaix/mac/replay.sh

# 切り出し済みのplane0～5から先頭100 TFを読む
RAW_DIR="/Volumes/SSD/planes" FRAMES=100 bash mosaix/mac/replay.sh
```

配布された00.zip～05.zipを展開し、各フォルダーで必要な .mxcr.zst を解凍してください。例えば `zstd -dk run000060.mxcr.zst` で圧縮元を残せます。.dat は入力できません。停止は指定数の `TF received` が出た時点です。

RUNとRAW_DIRの両方を省き、既定のディレクトリがない場合だけ[12月17日のサンプル](https://drive.google.com/file/d/15JnWWmA3J06Y-7s6tap1elknSV0ZYf6B/view)を取得します。ZIPのSHA-256と面ごとのハッシュを検査します。取得に失敗した場合は展開した6ファイルを plane0.mxcr ～ plane5.mxcr に揃え、RAW_DIRを指定します。

### 収集したRunの条件

RUNは先頭のゼロを除いて指定します。例えば別のRunで `RUN=85 START=25000 FRAMES=100` を起動行の前に付ける場合、全6入力のTRIGGER 25000～25101を事前に確認してください。値は例です。1 TFは12窓、1窓は50 µsです。末尾の次の境界まで読み、前後に届いたDATAを窓とタイルで整理します。空レコードのみ重複を除き、非空同士が衝突したら停止します。欠損を補間しません。全Runへの適用は保証しません。

[再生04の切り出しコード](../kek-daq/tools/prepare-run60.cpp)を基にしています。Mac版はファイルを直接6台のMosaixSTFBに渡し、標準TFB → MXTFB → EICreconに送ります。実機用のTCP Samplerとnc6.shは使いません。

### 6番目の入力

[実機04の設定](../kek-daq/configs/live_stfb_tfb_mxtfb_eicrecon/params.sh)と[接続](../kek-daq/configs/live_stfb_tfb_mxtfb_eicrecon/topology.sh)では、Sampler_5 は基準ポート＋6を受信し、STFB_5 はFEM ID 6、MxcrSink_5 は 05 に保存します。[実機用MXTFB](../kek-daq/src/live04-six/MXTFB.cxx)が6を論理層L5に変換します。再生は保存順の0～5を使います。物理的な設置順や個別Runの配線は別途記録と照合してください。

## B　EICrecon

| 選択 | 使用するソース |
|---|---|
| `EIC=kumaoka`（標準） | [EICTelescopeOnlineAlignment 50313e6](https://github.com/11kumaoka/EICTelescopeOnlineAlignment/tree/50313e60db12b69a7237258100491d8538f5ab1c) |
| `EIC=kek` | [06963e0](https://github.com/11kumaoka/EICTelescopeOnlineAlignment/tree/06963e0a4e5912f8c3ab14cdb1978749b07e8874) と [KEKパッチ](../kek-daq/patches/eic.patch) |

```bash
EIC=kek bash mosaix/mac/replay.sh
```

各版の初回に [固定Dockerイメージ](images.sh) でビルドし、MosaixZmqTransportTestとJSROOTのハッシュを確認します。TelescopeStreaming、MosaixParentAudit、MosaixSplitting（reconstructOnly）、MosaixMonitoringを使います。実機用トラッキングとアライメントは含みません。5569はコンテナ内のループバックのみです。

## C　結果と復旧

- 端末の Output が今回の保存先です。既定は `mosaix/mac/work/run.*`。入力のコピーと出力は毎回別フォルダーに残ります。WORK_DIRで変更できます。
- `receiver/events.jsonl` は各TFのヒット、`receiver/monitoring.root` は分布、`receiver/eos.json` は終了記録です。サンプルの再生用Run番号は1です。
- Missing が出たらファイル名と解凍先を確認します。Port busy の場合は既存のセッションを確認し、自分の分だけ終了します。中断は Ctrl+C。監視が始まらない場合は `eic.log` と `web.log` を確認します。
- RAW単体試験は `cd mosaix/mac && python3 -B -m unittest test_raw` で実行できます。
