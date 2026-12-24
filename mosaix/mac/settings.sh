# Macで使うRAW。変更後は端末A、Bの順に起動してください。
RUN=60
RAW_DIR="$HOME/mosaix/data"
# ダウンロード済みのRAWの例（ZIP・zstは先に展開）
# RAW_DIR="$HOME/Downloads/data"
# 外付けSSDの例
# RAW_DIR="/Volumes/SSD/data"
# Google Drive for desktop の例
# RAW_DIR="$HOME/Google Drive/Shared drives/SPADI Alliance/WG7/RawDataExample/KEK_PF_AR_MAPS_202612/daid-mini-01_home_spadi_kobayash/data"

# 通常は run。12月17日の確認用は sample（RAW_DIR と RUN は使いません）。
# plane0.mxcr ～ plane5.mxcr を使う場合は INPUT=planes にして RAW_DIR を指定。
INPUT=run
# 全区間は両方空欄。従来の再生04は START=25000、FRAMES=13000。
START=""
FRAMES=""
# EICrecon は kumaoka または kek
EIC=kumaoka
