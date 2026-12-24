# 1. 再生するRun番号を指定（例：run000060.mxcr → 60）
RUN=60

# 2. RAW_DIR は1行だけ有効にします。パスの両端の " は残します。
# 切り替えるときは今の行の先頭に # を付け、使う行の # を外します。
# INPUT=run では 00～05 が入っている親フォルダーを指定します。

# Macのローカルフォルダー（既定）
RAW_DIR="$HOME/mosaix/data"

# Google Drive for desktop（共有ドライブ）
# https://drive.google.com/drive/folders/1UexMCA8vgjybeHrdpxYPaiYsXGQ7jaKV
# Finderで共有ドライブを開き、同期先が違う場合はパスを直します。
# RAW_DIR="$HOME/Google Drive/Shared drives/SPADI Alliance/WG7/RawDataExample/KEK_PF_AR_MAPS_202612/daid-mini-01_home_spadi_kobayash/data"

# 自分でダウンロードしたRAW（ZIPとzstは先に展開）
# RAW_DIR="$HOME/Downloads/data"

# 外付けSSD（SSDをFinderに表示されるボリューム名に変更）
# RAW_DIR="/Volumes/SSD/data"

# 3. 入力形式を選びます。
# run    は 00/run000060.mxcr ～ 05/run000060.mxcr の形式
# planes は RAW_DIR 直下に plane0.mxcr ～ plane5.mxcr がある場合
# sample は12月17日の確認用データ（RUN と RAW_DIR は使いません）
INPUT=run

# 4. 個別に指定する場合は上の INPUT=run を INPUT=files に変更。
# 各行に実際のファイル名を書きます。RUN を変えても下の名前は変わりません。
# 5面の場合は使わない1行を空欄にします（例：MXCR2=""）。番号は詰めません。
# 例：MXCR0="$HOME/Downloads/plane0.mxcr"
MXCR0="$RAW_DIR/00/run000060.mxcr"
MXCR1="$RAW_DIR/01/run000060.mxcr"
MXCR2="$RAW_DIR/02/run000060.mxcr"
MXCR3="$RAW_DIR/03/run000060.mxcr"
MXCR4="$RAW_DIR/04/run000060.mxcr"
MXCR5="$RAW_DIR/05/run000060.mxcr"

# 5. 全区間は両方空欄。再生04の範囲は START=25000、FRAMES=13000。
START=""
FRAMES=""

# 6. EICrecon は kumaoka（熊岡さん版）または kek（KEK版）
EIC=kumaoka

# 保存後、端末Aで ./check.sh を実行し、CHECK OK を確認します。
