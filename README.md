# MOSAIX 実RAW再生・EICrecon 面間相関の引き継ぎ

このブランチの入口はこのページです。**最初に合成デモを開き、次に保存した `reco.jsonl` から実測の相関を再現してください。** 次の課題は面0と面2の隣接タイルで見られる Y の逆相関と、実機の取付方向の照合です。

| 作業 | 現在地 |
|---|---|
| 6面実RAW → STFB → 標準TFB → MXTFB → EICrecon | Mac の専用 linux/amd64 コンテナで実行。EOS ACK と全9,500 Timeslice を確認 |
| TrackerHitReconstruction → ブラウザ | 499,817ヒット。全15面ペア、時間差、画素マスク、単一ヒット選択に対応 |
| ジオメトリ | 公称開発配置。行方向の代替仮説を比較可能。実機への適用は保留 |
| 物理イベント・飛跡 | 未確定。周期窓内のヒット対を物理イベント数に換算しない |

[従来のNestDAQ起動手順](README.replay.md) ・ [日本語のDAQ詳細](mosaix/README.ja.md) ・ [相関表示のソース](mosaix/correlation)

## 1. データなしで表示を試す

Git、Python 3.9以上、ブラウザを使います。表示だけならDockerや実機は不要です。新しいディレクトリで実行します。

```bash
git clone --single-branch -b feature/mosaix-eicrecon-correlation https://github.com/nobukoba/nestdaq-user-impl.git mosaix-correlation
cd mosaix-correlation
mkdir -p ../mosaix-results
python3 mosaix/correlation/render.py --demo --out ../mosaix-results/demo.html
```

生成された `demo.html` をブラウザで開きます。Mac は `open ../mosaix-results/demo.html`、Linux デスクトップは `xdg-open ../mosaix-results/demo.html` です。200 Timeslice、14,400ヒット、各面2,400が正常です。合成例は画面操作の確認用です。テンプレートの index.html を直接開いてもデータは入りません。

## 2. 20261217_193254 の実測結果を再表示する

担当者から解析許可を得た **完了済みの reco.jsonl** を受け取ります。RAW、個別ヒット、実測データ入りHTMLはリポジトリに含めていません。HTMLにも座標分布と時間情報が入るため、共有範囲に注意してください。

```bash
# リポジトリ直下。入力の場所を実際のパスに合わせる
RECO=/path/to/reco.jsonl
python3 mosaix/correlation/render.py --input "$RECO" --check-9500 --out ../mosaix-results/beam.html
python3 -B mosaix/correlation/check_tiles.py "$RECO" > ../mosaix-results/tiles.csv
```

出力HTMLは既存ファイルを上書きしません。再実行は別名を指定してください。対応する別データでは `--check-9500` を外します。データが変わっても時刻・座標の前提は同じです。

| 面 | 0 | 1 | 2 | 3 | 4 | 5 | 合計 |
|---|---:|---:|---:|---:|---:|---:|---:|
| マスク前のヒット | 60,467 | 7,865 | 70,750 | 13,417 | 21,584 | 325,734 | 499,817 |

`--check-9500` は連番・面別件数・入力形式を検査します。RAWとの全ヒット照合は別工程です。今回の再生では入力RAWを別途復号してCellID、時刻、信号値、重複数を照合し、再構成後のCellIDと時刻も確認しました。

## 3. 画面で確認すること

1. 「面間相関」で面 0 × 2、面内 X・Y、時間差 0 µs、全組合せ、高頻度画素除外ありにします。1,529窓、2,635ヒット対が目安です。
2. Bの時間差を −50、+50 µs に変えるとそれぞれ348対、159対です。時間差は B − A。1 TF は50 µs × 12窓です。TF境界をまたいで比較し、記録両端は折り返しません。
3. 各面1ヒットに限定し、多重ヒットの影響を調べます。画素除外は全記録で100回以上出たCellIDを対象とし、このデータでは602個です。各窓で除外後のヒット数の積を全組合せに数えます。
4. 「6面ヒット分布」はマスク前の累積分布です。再生・一時停止・シークは保存済みの結果の表示だけを操作します。色は図ごとの対数スケールです。

## 4. Y の逆相関と次に検証する仮説

公称配置ではグローバルXが下流方向で250～500 mmの面ごとの定数です。面内Xは −全体Y、面内Yは −全体Z です。画面は公称座標を0.25 mm角で集計します。全体Xだけは50 mm角です。

[公称配置の実装](https://github.com/11kumaoka/EICTelescopeOnlineAlignment/blob/2a58000f4da4ee95888d7214e62dd51a9fb62be0/geometry/mosaix/model.py) は奇数タイルを180度回転します。[RAW復号](https://github.com/11kumaoka/EICTelescopeOnlineAlignment/blob/2a58000f4da4ee95888d7214e62dd51a9fb62be0/mosaixReplayer/mxcr.py) では論理rowを読み出します。両者の間にある現場側の変換と取付方向を確認してください。

`check_tiles.py` は面0→2、同じ窓、マスクあり、全組合せで、ビン分け前のPearson相関を出します。タイル番号は0始まり。20対以上の組を表示します。

| GTA 0面→2面 | 全期間の対数 | 公称Yの相関 | 後半4,750 TFの公称Y | 後半の行方向仮説 |
|---|---:|---:|---:|---:|
| 10→9 | 132 | −0.9355 | −0.9393 | +0.9393 |
| 11→10 | 116 | −0.8229 | −0.9189 | +0.9189 |

[KEK E-Log #51](https://www.cns.s.u-tokyo.ac.jp/~lim/elog/doku.php?id=2026-12_kek:51) と [#52](https://www.cns.s.u-tokyo.ac.jp/~lim/elog/doku.php?id=2026-12_kek:52) は別ランの参考資料です。候補は上段GTA 0～5で Y = (4 + row) × 0.0208 mm、下段6～11で符号反転。奇偶による反転を外すと、この2組では定義上相関の符号が変わります。**これだけでは正しい配線・アライメントを証明できません。** 画面と元のXMLには補正を適用していません。

次の担当者は取付図とEUDAQ変換コードを確認し、面順と観察方向を確定してください。横方向は157列間隔と中央だけに5列の隙間を置く案を比較します。前半だけで面の相対位置を合わせ、後半で同じ候補に対する直線残差、タイル境界をまたぐヒット、時間をずらした対照試料を評価してください。今のマスクは全期間由来なので、厳密な独立評価ではマスクも前半で固定します。

## 5. RAWからやり直す担当者へ

今回の入力は6面のMXCR、起点42335、対象終端42336～51835、ガード51836です。保存時の境界込み9,502件と解析対象9,500件を区別します。以前の合成TRIGGERデモとは異なります。

- [熊岡さんの導入手順](https://docs.google.com/document/d/15EEeyG1HfL8JujpLnzjQhbRwRAMpibMvcaGkm2IRX5E/edit) と公開版の差分に注意してください。今回は公開版 2a58000 の TelescopeStreaming と検証用 MosaixParentAudit を使いました。公式 MosaixMonitoring、Tracking、Alignment は未検証です。
- 保存形式は1行1 Timeslice で `[連番, [[CellID, 時刻ns, Xmm, Ymm, Zmm], ...]]`。連番は0から、空の窓も保持し、時刻はTF内の0～550000 nsを50000 ns刻みで表します。CellIDのlayerはbit 11から6 bit、sensorはbit 23から4 bitでGTA+1です。
- [Audit.cc](mosaix/correlation/Audit.cc) は検証用の出力処理です。[compile.sh](mosaix/correlation/compile.sh) は隔離した複製ビルドの /work/build/tf と読み取り専用 /code を使ってプラグインを再リンクします。既存ビルドのオブジェクトを置換するため、運転用ビルドでは実行しないでください。DD4hepの公称XMLと TrackerHitReconstruction の初期化が必要です。
- このブランチの従来の受信手順のみで生成する received.jsonl は別形式です。実測時の田中さん版STFBと12窓対応MXTFBのローカル差分は含めていません。RAWから同じ構成を組み直す場合は、元の担当者から互換ビルド一式を入手してください。引き継ぎ時の最短経路は第2節です。
- 実機運転中の既存DAQ、Valkey、ARTEMISは停止せず、再生は独立した作業先と専用コンテナで行ってください。

## 6. 困ったとき

| 症状 | 最初に調べる項目 |
|---|---|
| 件数不一致 | 終端とガードの扱い、6面の有無、EOS ACK、入力が書き込み中でないか |
| 時刻・座標エラー | received.jsonl との取り違え、nsとps、座標系、1 TFあたりの窓数 |
| 逆相関が見えない | 初期条件へ戻し、全期間の終端を表示し、tiles.csvで隣接GTAを確認 |
| 画面が空 | index.html ではなく render.py が生成したHTMLを開く |
