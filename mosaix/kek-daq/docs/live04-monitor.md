# 実機04のモニターとアライメント

実機04の MXTFB は 1 プロセス内で XPUB と SUB を使う。SUB 側のスレッドが EICrecon の既存の REQ/REP 入力に送る。モニター用キューの上限は各側 64 件。満杯のときは新しい TF を再送せず、モニター用の連番を進めない。受信側で元の Trigger ID の欠落は連番から判別できない。送信スレッドの異常時は後続も破棄する。MXCR は Sampler から MxcrSink に別経路で送る。

MXTFB.log の Monitor skipped は初回と 1000 件ごとの警告。終了時の Monitor submitted と skipped および EOS ACK を確認する。設定の monitor-hwm を 0 にすると従来の同期送信に戻る。設定の変更は停止後、次の初期化時に反映する。

## 専用プラグインの作成

DAQ PC 上にビルド済みの /home/spadi/eic/EICTelescopeOnlineAlignment、build/step1 の中間ファイル、外部の Mille ライブラリと geometry provider、opt/eic.sif が必要。実機04停止中に通常の端末で実行する。

```bash
cd /home/spadi/kobayash
set -e
stage=$(mktemp -d)
./build-seed04.sh "$stage/seed"
./build-mille04.sh "$stage/mille"
install -Dm755 "$stage/seed/MosaixSplitting.so" opt/seed04/MosaixSplitting.so
install -Dm755 "$stage/mille/MosaixMille.so" opt/seed04/MosaixMille.so
```

MXTFB は spadi-devel-full 内で ./build-live04-six.sh を使ってビルドする。通常の実機04起動は [運転手順](../manuals/live_stfb_tfb_mxtfb_eicrecon.md) を参照。

./eic.sh --live04 は飛跡の開始面と Mille の基準面にビーム軸方向で最上流の測定面を選ぶ。実機04の配置では L1 が L0 より上流にある。MosaixMille が採用した飛跡 100 本ごとに Run の mille/ 以下にバッチを書き出す。Tracks の本数とは異なる。採用数と除外理由は mille/v0.stats.json で確認する。自動で補正を適用する設定は含まない。
