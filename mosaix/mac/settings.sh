# 1. 再生するRun番号を指定（例：run000060.mxcr → 60）
RUN=60

# 2. 既定は配布ZIP。Driveから指定Runを読みながら再生します。
# 手動ダウンロード不要。Macに zstd が必要です（brew install zstd）。
# 5面なら除外するURLだけ空欄にします（例：ZIP5=""）。
INPUT=drive
ZIP0="https://drive.google.com/file/d/1yHJkA4rY0ESH_LJLg5d7x-IBy0Mab5QO/view"
ZIP1="https://drive.google.com/file/d/1cx9p6TIadvWrKSFCNeLwbvpp6nE8t-0D/view"
ZIP2="https://drive.google.com/file/d/1EnUSbYM15FCUX0RRURem1bzRdvGIsF4P/view"
ZIP3="https://drive.google.com/file/d/1Q2na8ZNLwiPQk-UqSCsokwrdGBwAm_n9/view"
ZIP4="https://drive.google.com/file/d/1XafdPNxRjjL605JAs65W2ZmWxR64s8_k/view"
ZIP5="https://drive.google.com/file/d/1oZxitJ-LW7dJDDZbqONIk7BMWDO0OlSz/view"

# 3. 以下はローカル用です。INPUT=drive のときは使いません。
# RAW_DIR は1行だけ有効にします。パスの両端の " は残します。
# 切り替えるときは今の行の先頭に # を付け、使う行の # を外します。
# INPUT=run では 00～05 が入っている親フォルダーを指定します。

# Macのローカルフォルダー
RAW_DIR="$HOME/mosaix/data"

# Google Drive for desktop（共有ドライブ）
# https://drive.google.com/drive/folders/1UexMCA8vgjybeHrdpxYPaiYsXGQ7jaKV
# Finderで共有ドライブを開き、同期先が違う場合はパスを直します。
# RAW_DIR="$HOME/Google Drive/Shared drives/SPADI Alliance/WG7/RawDataExample/KEK_PF_AR_MAPS_202612/daid-mini-01_home_spadi_kobayash/data"

# 自分でダウンロードしたRAW（ZIPとzstは先に展開）
# RAW_DIR="$HOME/Downloads/data"

# 外付けSSD（SSDをFinderに表示されるボリューム名に変更）
# RAW_DIR="/Volumes/SSD/data"

# 入力を切り替える場合は上の INPUT=drive を変更します。
# run    は 00/run000060.mxcr ～ 05/run000060.mxcr の形式
# planes は RAW_DIR 直下に plane0.mxcr ～ plane5.mxcr がある場合
# sample は12月17日の確認用データ（RUN と RAW_DIR は使いません）

# 4. 個別に指定する場合は上の INPUT=drive を INPUT=files に変更。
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
