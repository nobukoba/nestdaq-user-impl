# 実機04で6番目の入力だけが0バイトのとき

TCP 18886 は実機から DAQ PC の Sampler-5 に送るポートです。FEM ID は 6、EICrecon の表示は L5、保存先は data/05 です。TCP 18885 は使いません。

## シフト担当者の確認

DAQ PC のホスト端末で実行します。収集中の DAQ を停止する必要はありません。

```bash
cd /home/spadi/kobayash
./status.sh
ss -Hltn 'sport = :18886'
d=$(cat run/current-daq)
grep -E 'TCP Server listening|connection accepted|bytes forwarded|Fanout Run' "$d/MosaixBridgeSampler_5.log" | tail -12
grep -E 'Saving MXCR|bytes saved|MXCR closed' "$d/MxcrSink_5.log" | tail -12
```

Web で Running になった後、送信開始前に待ち受けを確認します。実機側の送信先は DAQ PC のセンサー用 IPv4 と TCP 18886 です。送信後は data/05 の今回の MXCR ファイルが増えるか確認します。待ち受けだけでは受信成功を判定できません。0 バイトが続く場合は送信元の IPv4、送信先、Run 番号とログを管理者に伝えてください。

## 管理者による firewalld の確認

DAQ PC 上で実行します。最初にセンサー用 NIC のゾーンと IPv4 を確認します。以下は public ゾーンの例です。送信元には実機の送信 PC のアドレスを指定します。Web モニターを開く PC のアドレスとは別です。

```bash
sudo firewall-cmd --get-active-zones
ip -4 -brief address
zone=public
read -r -p '6番目の実機送信元 IPv4 > ' src
read -r -p 'DAQ PC のセンサー用 IPv4 > ' dst
rule="rule family=\"ipv4\" source address=\"$src/32\" destination address=\"$dst/32\" port port=\"18886\" protocol=\"tcp\" accept"
printf '%s\n' "$rule"
sudo firewall-cmd --zone="$zone" --query-rich-rule="$rule"
sudo firewall-cmd --permanent --zone="$zone" --query-rich-rule="$rule"
```

1回目は実行中、2回目は永続設定の照会です。yes は指定したルールが存在することを示します。no でも他のルールで許可されている場合があります。必要に応じて両方の設定を確認します。

```bash
sudo firewall-cmd --zone="$zone" --list-all
sudo firewall-cmd --permanent --zone="$zone" --list-all
```

## 許可が必要な場合のみ

管理者が送信元・宛先・ゾーンを確認したうえで、上と同じ端末で不足している設定だけを追加します。実行中の設定を追加して受信を確認し、再起動後も必要なら永続設定にも追加します。

```bash
sudo firewall-cmd --zone="$zone" --add-rich-rule="$rule"
sudo firewall-cmd --zone="$zone" --query-rich-rule="$rule"
```

```bash
sudo firewall-cmd --permanent --zone="$zone" --add-rich-rule="$rule"
sudo firewall-cmd --permanent --zone="$zone" --query-rich-rule="$rule"
```

実行中と永続設定を個別に変更するので reload は不要です。最後に実機から送信して data/05 のファイルサイズと転送バイト数を再確認します。
