# vyos-docker

arm64 の [VyOS](https://vyos.io/)（ルータ OS）を Docker で動かすためのイメージと compose。VyOS の ISO から rootfs を作るところは、VyOS 公式の [`scripts/iso-to-oci`](https://github.com/vyos/vyos-build/blob/91ccacad5e507a3aa70defe671bb633ceca54c4a/scripts/iso-to-oci) と同じ手直しをマルチステージの Dockerfile に写したもので、`docker import` を使わずに `docker compose build` 1回でイメージになる。そこに Tailscale などのトンネル・メッシュ・DNS のバイナリを、各公式イメージや作者のリリースから `COPY --from` で足してある（既定は全部入り）。

いまは第1段（イメージを作るところ）まで。**VyOS はまだ一度も起こしていない。**

## ISO の出どころ（`VYOS_SOURCE`）

| 値 | 中身 | 状態 |
| --- | --- | --- |
| `stream`（本命） | 公式 [VyOS Stream](https://vyos.net/get/stream/) のソース `circinus-<版>.tar.gz` から arm64 の ISO を自分で組む | 下見の段（`stream-src`：取得、署名の確かめ、展開）まで。この箱で通った。組み立てはまだ無い（下の「Stream から組む」） |
| `community`（予備、いまの既定） | 有志のビルド [huihuimoe/vyos-arm64-build](https://github.com/huihuimoe/vyos-arm64-build) の rolling の arm64 ISO | 動く。この箱で組めた |

公式の配布物に arm64 の ISO は無い（2026-11-22 時点。Stream は 2026.03、2026.02、2025.11 のどれも generic-amd64 だけ）。なので、公式の Stream から組めるようになるまでは有志の ISO を使う。

**有志のビルドを信じる前提であること**に注意。huihuimoe は個人のアカウントで、VyOS の公式とも会社とも関係は書かれていない。ビルドは公式の vyos-build と vyos-1x に十数本のパッチを当て、パッケージを公式の rolling のリポジトリ（packages.vyos.net）から取って GitHub Actions で組んだもの。README には「テストしていない（GitHub Actions に /dev/kvm が無いので）、注意して使え」とある。確かめているのは「huihuimoe の鍵で署名されたものであること」までで、中身が安全かではない。

## 版の変え方

版はどれも `Dockerfile` の先頭の `ARG` で1か所ずつ名指ししている。

```sh
cd ~/opt/vyos-docker
# 有志の ISO の版を変える（リリースのタグ）
COMMUNITY_RELEASE=2026.11.27-xxxx-rolling docker compose build
# 足すものの版を変える
docker compose build --build-arg TAILSCALE_VERSION=v1.106.0
# 足すものを外す（名前は下の表の「名前」）
docker compose build --build-arg ADDONS_EXCLUDE="adguardhome coredns"
```

GitHub Actions（`.github/workflows/build.yml`）でも同じことができる。`workflow_dispatch` の入力で ISO の出どころと版を選び、`ubuntu-24.04-arm` のランナーでディスクを空けてから（`jlumbroso/free-disk-space`、前後で `df -h`）組み、`ghcr.io/<owner>/vyos-docker:<出どころ>-<版>` に置く。`stream_probe` を付けると、公式 Stream のソースの下見のジョブも回る。

## 組み方

```sh
cd ~/opt/vyos-docker
nice -n 10 docker compose build     # 箱が2コアなので nice で
```

イメージは `vyos-docker:community-<版>`。中を起こさずに見るなら、

```sh
docker run --rm --entrypoint /bin/sh vyos-docker:community-2026.11.20-0805-rolling -c 'ls /opt/vyatta; cat /usr/local/share/vyos-docker/addons.txt; tailscale version'
```

`docker compose up` はまだしない（下の「まだやっていないこと」）。

## 確かめていること（ビルドの中で、合わなければ止まる）

- 有志の ISO: huihuimoe の minisign の公開鍵（`keys/huihuimoe-vyos-arm64.minisign.pub`、鍵 ID C1169BE6CDC5E3B9）で署名を確かめ、署名の trusted comment のファイル名が名指しした ISO と同じことも見る。鍵は [リポの data/ にあるもの](https://github.com/huihuimoe/vyos-arm64-build/blob/54a1211516dab68909d9256fc89518227d56e3c1/data/huihuimoe-vyos-arm64.minisign.pub)（2025-03-05 のコミット「add official minisign」で入り、以後変わっていない）を写した。README には鍵の記載が無く、同じリポのワークフローがこの鍵の対の秘密鍵で ISO に署名している、というのが鍵を信じる根拠。
- 公式 Stream のソース: VyOS の release 鍵（`keys/vyos-release.minisign.pub`、`RWTR1ty93Oyontk6caB9WqmiQC4fgeyd/ejgRxCRGd2MQej7nqebHneP`）。[Stream のページ](https://vyos.net/get/stream/)の「Verifying image signatures」と、[vyos-build の vyos-release.minisign.pub](https://github.com/vyos/vyos-build/blob/91ccacad5e507a3aa70defe671bb633ceca54c4a/data/live-build-config/includes.chroot/usr/share/vyos/keys/vyos-release.minisign.pub) の2か所が同じ値を出していることを確かめた。
- ISO の中身が arm64 であること（`version.json` の `architecture`）。
- 足すもの: 下の表の「確かめ方」の列。

## 足してあるもの（既定は全部入り）

どれも `/usr/local/bin` に置くだけで、起動も設定もしない。入ったものと版は、イメージの中の `/usr/local/share/vyos-docker/addons.txt` にも書いてある。版は 2026-11-22 時点の最新の安定版（latest、dev、nightly、rc は使わない）。「リンク」は 2026-11-22 に各バイナリを取り出して `file` で見たもの。

| 名前 | 置くもの | 版 | 元 | リンク | 確かめ方 |
| --- | --- | --- | --- | --- | --- |
| tailscale | `tailscale`、`tailscaled` | v1.104.7 | `tailscale/tailscale` | 静的 | 公式イメージ（タグで固定） |
| cloudflared | `cloudflared` | 2026.11.1 | `cloudflare/cloudflared` | 静的 | 同上 |
| netbird | `netbird` | 0.83.2 | `netbirdio/netbird` | 静的 | 同上（`netbird-entrypoint.sh` はコンテナ用の起動役なので持ってこない） |
| ngrok | `ngrok` | 3.39.13 | `ngrok/ngrok:<版>-debian` | 静的 | 同上。`/bin/ngrok` が `/nix/store/<ハッシュ>-ngrok-<版>/bin/ngrok` へのリンクなので、段の中でリンクを解いて実体を取る |
| frp | `frpc`、`frps` | v0.72.0 | `fatedier/frpc`、`fatedier/frps` | 静的 | 同上 |
| zrok2 | `zrok2` | 2.0.11 | `openziti/zrok2` | 動的（glibc） | 同上 |
| chisel | `chisel` | 1.12.0 | `jpillora/chisel` | 静的 | 同上（1.13.0 は GitHub でプレリリースなので使わない） |
| newt | `newt` | 1.20.1 | `fosrl/newt` | 静的 | 同上（Pangolin の拠点側） |
| nebula | `nebula`、`nebula-cert` | 1.12.0 | `nebulaoss/nebula` | 静的 | 同上 |
| dnsproxy | `dnsproxy` | v0.86.0 | `adguard/dnsproxy` | 静的 | 同上 |
| gost | `gost` | 3.3.3 | `gogost/gost` | 静的 | 同上（`latest` は dev ビルドなので使わない） |
| adguardhome | `AdGuardHome` | v1.0.0 | `adguard/adguardhome` | 静的 | 同上 |
| sing-box | `sing-box` | v1.14.4 | `ghcr.io/sagernet/sing-box` | 静的 | 同上 |
| coredns | `coredns` | 1.15.0 | `coredns/coredns` | 静的 | 同上 |
| bore | `bore` | 0.6.0 | `ekzhang/bore` | 静的 | 同上 |
| sish | `sish` | v4.1.1 | `antoniomika/sish`（中では `/app/app`） | 静的 | 同上 |
| wstunnel | `wstunnel` | 11.1.0 | [GitHub のリリース](https://github.com/erebe/wstunnel/releases/tag/v11.1.0) `linux_arm64.tar.gz` | 静的 | 作者の `checksums.txt` の sha256 |
| rathole | `rathole` | v0.5.0 | [GitHub のリリース](https://github.com/rapiz1/rathole/releases/tag/v0.5.0) `aarch64-unknown-linux-musl.zip` | 静的 | 作者がチェックサムも署名も出していないので、2026-11-22 に落としたものの sha256 を Dockerfile に固定（最初に見たものを信じる形） |
| trippy | `trip` | 0.13.0 | [GitHub のリリース](https://github.com/fujiapple852/trippy/releases/tag/0.13.0) `aarch64-unknown-linux-musl.tar.gz` | 静的 | rathole と同じく sha256 を固定 |
| zerotier | `zerotier-one`（`zerotier-cli`、`zerotier-idtool` はそこへのリンク） | 1.16.2 | ZeroTier の公式 apt リポジトリ（bookworm、arm64）の deb | 動的 | 固定した鍵で InRelease の署名 → Packages → deb の sha256（apt と同じ鎖）。鍵の指紋 `74A5 E9C4 58E1 A431 F1DA 57A7 1657 1988 23E5 2A61` が download.zerotier.com の鍵と install.zerotier.com に埋め込まれた鍵で同じことを確かめた。公式イメージは 1.14.2 で止まっているので使わない |

- **AdGuard Home と CoreDNS は、VyOS の DNS（pdns-recursor）と 53 番がぶつかるので自動では起こさない。**使うなら VyOS の DNS 転送を止めるか、別のポートで待たせる。
- 動的リンクの zrok2 と ZeroTier が VyOS の rootfs の中で `ldd` を通ることは、組んだイメージで確かめた（下の「この箱で組んだ結果」）。
- 足していないもの:

| もの | 外した理由 |
| --- | --- |
| innernet | 最新のリリース（v2.0.0）に成果物が1つも無い |
| Headscale | Tailscale の調整役のサーバで、この箱の用途に要らない |
| WireGuard、OpenVPN、strongSwan、iperf、mtr、tcpdump、nmap、socat、stunnel、dnsdist、pdns-recursor、haproxy、nginx、node_exporter、frr_exporter、blackbox_exporter、telegraf など | VyOS が元から持っている |

## Stream から組む（本命、TODO）

公式 Stream のソースの中身を 2026-11-22 に開いて見た（2026.03、3,477,318,500 バイト、VyOS の鍵で署名が通った）。

- 中は2つの tarball で、`src/src.tar.gz`（1.77GB、Debian bookworm の元パッケージのソース約540個。GPL の義務のための写しだと思う（推論））と、`vyos-tarballs/vyos_tarballs.tar.gz`（1.74GB、VyOS が自分で組むもの60個のソース。vyos-build、vyos-1x、linux-kernel-6.6.128、frr、accel-ppp-ng、strongswan、isc-kea、podman、telegraf ほか）。
- vyos-build の `data/defaults.toml` は `vyos_mirror = "https://packages.vyos.net/repositories/circinus"` を指していて、そこは 403（購読者だけ）。ビルド用イメージの Dockerfile（`docker/Dockerfile`）も同じリポジトリを `vyos-dev.list` で足すので、そのままでは apt が通らない。公式の `vyos/vyos-build` のビルド用イメージは Docker Hub のどのタグも amd64 だけ。
- `scripts/package-build/*/package.toml` は、ソースを GitHub などから取り直す作りで、vyos-1x や vpp のパッチは `VyOS-Networks/*`（外からは 404）を指している。tarball に入っているソースを使うように書き換える必要がある。
- rolling の arm64 のリポジトリ（packages.vyos.net/repositories/rolling、こちらは誰でも読める）にある元パッケージ71個と比べると、Stream の tarball に無いものがある：vpp、libhtp、nat-rtsp、vyos-ipt-netflow（arm64.toml が既定で入れるもの）、realtek のドライバ、vyatta-cfg-system、zerotier-one など。haproxy、openvpn、pdns-recursor、openssl、iproute2 は Debian の元ソースのほうにだけある（VyOS が組み直した版かは未確認）。

なので、組むには次が要る（設計。まだ作っていない）。

1. `stream-src` の段で tarball を落として確かめ、`vyos_tarballs` を展開する（ここまでは Dockerfile にある）。
2. tarball の `vyos-build/docker/Dockerfile` から `vyos-dev.list` を外して、arm64 のビルド用イメージを組む。
3. `vyos_tarballs` の各ソースから arm64 の deb を組み、ローカルの apt リポジトリにする。足りないもの（上の一覧）は、公式の GitHub から同じ版を取るか、イメージから外す。
4. `vyos_mirror` をそのローカルのリポジトリに向けて、`build-vyos-image --architecture arm64 generic` で ISO を組む（live-build が chroot と mount を使うので、`--privileged` か BuildKit の `RUN --security=insecure` が要る）。
5. できた ISO を `/work/vyos.iso` に持つイメージにして、`STREAM_ISO_IMAGE` で `iso-stream` に渡す。

重さの見込み（推論、測っていない）：カーネル、FRR、Kea、Go のエージェント類（telegraf、amazon-*）が大きく、GitHub の arm64 ランナー（4 vCPU、16GB）で合わせて4〜6時間、ジョブの上限（6時間）に当たりうるので、パッケージの組み立てを複数のジョブに分けて成果物で渡す形になりそう。ディスクは、`stream-src` の段をこの箱で通したとき（2026-11-22、13分06秒。うち取得が9分50秒）に、`vyos_tarballs` を展開した層だけで 6.28GB になった（tarball は展開後に消している）。その上にビルド用イメージ、カーネルの組み立て（10〜20GB の見込み、推論）、組んだ deb と ISO が載るので、ランナーの空き（free-disk-space の後で見る）に収まるかは `stream_probe` のジョブで測る。この箱（2コア）なら倍以上かかる（推論）。

## この箱で組んだ結果（2026-11-22）

Oracle Cloud A1（aarch64、2コア、11GB、Ubuntu 26.04、Docker 29.10.0）で `nice -n 10 docker compose build`（`VYOS_SOURCE=community`、全部入り）。

- かかった時間は 9分44秒（足すものの元のイメージ17個と ISO 525MB の取得込み）。
- イメージ `vyos-docker:community-2026.11.20-0805-rolling` は 3.13GB（圧縮した中身は 717MB）。内訳は VyOS の rootfs が 1.72GB、足したバイナリが 692MB（`/usr/local/bin` で 660MB。大きいのは zrok2 96MB、sing-box 86MB、coredns 72MB）。
- 起こさずに（`--entrypoint /bin/sh`、`--network none`、privileged なし）中を見た：
  - `version.json` は `architecture: arm64`、`VyOS 2026.11.20-0805-rolling`、glibc 2.36（Debian 12 の土台）。
  - `/opt/vyatta` がある、`/config` は `/opt/vyatta/etc/config` へのリンク、`/opt/vyatta/etc/config` は `root:vyattacfg` で setgid、`/usr/bin/sudo` と `passwd` の setuid が残っている（`COPY --from` で持ち主と権限が保たれた）。
  - `/boot`、`/lib/firmware`、`podman` が無い、CLI の `container` の木が無い、`getty.target` は `/dev/null` に mask されている（iso-to-oci の手直しが効いている）。
  - 足した20個（ファイルは26個）は、どれも `--version` などで版を出した（表の版と同じ）。動的リンクの zrok2（libc、libresolv など）と zerotier-one（libssl3、libcrypto3、libstdc++6、libgcc_s など）も、VyOS の中の `ldd` で全部見つかった。
- イメージの中の `/opt/vyatta/etc/config` には `auth`、`scripts`、`support`、`user-data` があるので、`./config` を空のまま重ねるとこれが隠れる（第3段で、最初に中身を写してから重ねる形にする）。

## まだやっていないこと

- **第2段（安全策）**：起動のたびに「N 分以内に無事の印が無ければ VyOS を止め、箱のファイアウォールを読み直す」見張り。ssh が死んだときに入る Oracle のシリアルコンソールの用意（Cloud Shell から入る道と、シリアルの上でログインするためのパスワード）。これができるまで `docker compose up` はしない。compose も `restart: "no"` にしてある。
- **第3段（動作確認）**：専用ネットワークのまま起こし、L2TP/IPsec が張れること、Tailscale のサブネットルータが動くことを確かめる。足したものの systemd の unit や状態の置き場（`/config` の下に持つか）もここで決める。
- **Stream から組む**：上の TODO。

## Docker で動かす癖

- **ESP が渡せない。**ESP（IP のプロトコル番号 50）はポートを持たないので、Docker の `ports` で渡せない。専用ネットワークに置くと相手との間に NAT が1段入り、IPsec は NAT 越え（UDP 4500 に ESP を包む形）でしか張れない。だから公開は UDP 500 と 4500 だけ。拠点同士の相手のルータが NAT 越えを嫌う設定だと詰まる。
- **カーネルは箱と共有。**`privileged` の VyOS が ip_forward、rp_filter、conntrack、カーネルモジュールを触ると箱全体に効く。Docker が足す iptables の規則と VyOS が組む nftables が同じカーネルの上に並ぶので、片方がもう片方を消したり順番がずれたりすると、ほかのコンテナの通信や ssh まで巻き込むおそれがある（仕組みからの推論）。`/lib/modules` を読み取り専用で渡すのは公式の手順どおり。
- **箱の前に立たない。**専用ネットワークの VyOS は箱の「前」のルータではなく箱の中の1台なので、つないだ先から箱そのものに届かせるには経路か NAT を足す。host ネットワークは、VyOS が箱の NIC と nftables に触って ssh を切るおそれがあるので使わない。
- **MTU。**NAT 越えで包むぶん、トンネルの中の MTU が小さくなる。
- **Docker の中では VyOS の `container` 機能（Podman）は使えない。**iso-to-oci が消している（「we do not support running containers in containers」）。だから足したいものは、イメージにバイナリで入れる。
- この箱（Oracle Cloud の Ampere A1）では KVM が使えない（`/dev/kvm` が無く、起動ログに「kvm: HYP mode not available」）ので、VM で動かす道は無い。

## ファイル

- `Dockerfile`：マルチステージ（段の説明は先頭のコメント）
- `compose.yml`：専用の bridge（`vyos`、IPv4 172.31.250.0/24 と IPv6 fd00:7679:6f73::/64。`daemon.json` は触らない）、`privileged`、`/lib/modules:ro`、UDP 500/4500、`./config`
- `keys/`：固定した公開鍵（huihuimoe の minisign、VyOS の release の minisign、ZeroTier の apt の gpg）
- `.github/workflows/build.yml`：GitHub Actions
- 版管理の外：`config/`（VyOS の設定。秘密を含みうる）、ISO や tarball、`work/`（作業物）
