# syntax=docker/dockerfile:1
#
# RoutePod（routepod-compose）＝arm64 の VyOS の rolling をもとに、Docker で動かすイメージ。
# VyOS Networks とは無関係。配るイメージには VyOS の名前を出さない（rootfs の段で利用者に見える名前を RoutePod に置き換える。README）。
#
#   iso-stream     公式 VyOS Stream のソースから組んだ arm64 の ISO を受け取る（本命。いまは未完成、README「Stream から組む」）
#   stream-src     公式 Stream のソースの tarball を落とし、VyOS の公開鍵で minisign の署名を確かめて展開する（組む前段）
#   iso-community  有志のビルド（huihuimoe/vyos-arm64-build）の arm64 の ISO を落とし、署名を確かめる（予備。いま動くのはこちら）
#   rootfs         ISO から /live/filesystem.squashfs を抜いて展開し、VyOS 公式の scripts/iso-to-oci と同じ手直しを当てる。
#                  VyOS の artwork（ロゴ・起動画面の絵）は配れないので、ここで消す。利用者に見える製品の名前も RoutePod に置き換える
#   addons         公式イメージや作者のリリースから単体のバイナリを取り出す（既定は全部入り。README の表）。許諾書も /usr/share/doc/<名前>/ に置く
#   最後           FROM scratch に rootfs と addons を写す
#
# 版を変えるのは下の ARG だけ（docker compose build --build-arg ... か、compose.yml の args）。
# 鍵はどれもダウンロード物の中のものを信じず、keys/ に固定したものを使う。署名やチェックサムが合わなければビルドが止まる。

# ISO の出どころ: community（有志の ISO）か stream（公式 Stream から組んだ ISO。STREAM_ISO_IMAGE が要る）
ARG VYOS_SOURCE=community
# 公式 VyOS Stream の版（https://vyos.net/get/stream/ の circinus-<版>.tar.gz）
ARG STREAM_VERSION=2026.03
# iso-stream が受け取る、/work/vyos.iso を持ったイメージ（Stream から組む手順ができたらそこで作る）
ARG STREAM_ISO_IMAGE=routepod-stream-iso:${STREAM_VERSION}
# huihuimoe/vyos-arm64-build のリリースのタグ（= ISO の名前の版の部分）
ARG COMMUNITY_RELEASE=2026.11.20-0805-rolling
# 取得と展開に使う道具の土台
ARG BUILDER_IMAGE=debian:trixie-slim
# イメージの中の os-release と案内に出す、このプロジェクトの場所
ARG ROUTEPOD_URL=https://github.com/takano32/routepod-compose

# 足すもの。どれも 2026-11-22 時点の最新の安定版で固定する（latest や dev、nightly、rc には頼らない）
ARG TAILSCALE_VERSION=v1.104.7
ARG CLOUDFLARED_VERSION=2026.11.1
ARG NETBIRD_VERSION=0.83.2
ARG NGROK_VERSION=3.39.13
ARG FRP_VERSION=v0.72.0
ARG ZROK2_VERSION=2.0.11
ARG CHISEL_VERSION=1.12.0
ARG NEWT_VERSION=1.20.1
ARG NEBULA_VERSION=1.12.0
ARG DNSPROXY_VERSION=v0.86.0
ARG GOST_VERSION=3.3.3
ARG ADGUARDHOME_VERSION=v1.0.0
ARG SINGBOX_VERSION=v1.14.4
ARG COREDNS_VERSION=1.15.0
ARG BORE_VERSION=0.6.0
ARG SISH_VERSION=v4.1.1
ARG WSTUNNEL_VERSION=11.1.0
ARG RATHOLE_VERSION=v0.5.0
ARG TRIPPY_VERSION=0.13.0
ARG ZEROTIER_VERSION=1.16.2
# 外すもの（空白区切りで名前を並べる。名前は addons 段の case の左側）。既定は何も外さない
ARG ADDONS_EXCLUDE=""

# ---------------------------------------------------------------------------
# 足すものの元になる公式イメージ（arm64 を持つことを 2026-11-22 に確かめた）
# ---------------------------------------------------------------------------
FROM tailscale/tailscale:${TAILSCALE_VERSION} AS src-tailscale
FROM cloudflare/cloudflared:${CLOUDFLARED_VERSION} AS src-cloudflared
FROM netbirdio/netbird:${NETBIRD_VERSION} AS src-netbird
FROM ngrok/ngrok:${NGROK_VERSION}-debian AS src-ngrok
FROM fatedier/frpc:${FRP_VERSION} AS src-frpc
FROM fatedier/frps:${FRP_VERSION} AS src-frps
FROM openziti/zrok2:${ZROK2_VERSION} AS src-zrok2
FROM jpillora/chisel:${CHISEL_VERSION} AS src-chisel
FROM fosrl/newt:${NEWT_VERSION} AS src-newt
FROM nebulaoss/nebula:${NEBULA_VERSION} AS src-nebula
FROM adguard/dnsproxy:${DNSPROXY_VERSION} AS src-dnsproxy
FROM gogost/gost:${GOST_VERSION} AS src-gost
FROM adguard/adguardhome:${ADGUARDHOME_VERSION} AS src-adguardhome
FROM ghcr.io/sagernet/sing-box:${SINGBOX_VERSION} AS src-singbox
FROM coredns/coredns:${COREDNS_VERSION} AS src-coredns
FROM ekzhang/bore:${BORE_VERSION} AS src-bore
FROM antoniomika/sish:${SISH_VERSION} AS src-sish

# ---------------------------------------------------------------------------
# addons: バイナリを /out/usr/local/bin に集める。最後の段ではこれを / に重ねるだけ
# ---------------------------------------------------------------------------
FROM ${BUILDER_IMAGE} AS addons
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl unzip gpgv \
    && rm -rf /var/lib/apt/lists/*
ENV B=/out/usr/local/bin
# 公式イメージから（パスは 2026-11-22 に各イメージを開いて確かめた。どれも単体のバイナリ）
# tailscale: containerboot はコンテナ用の起動役なので持ってこない
COPY --from=src-tailscale  /usr/local/bin/tailscale /usr/local/bin/tailscaled  /out/usr/local/bin/
COPY --from=src-cloudflared /usr/local/bin/cloudflared                          /out/usr/local/bin/
# netbird: netbird-entrypoint.sh は「コンテナの主プロセスとして service を起こして up する」役なので持ってこない
COPY --from=src-netbird    /usr/local/bin/netbird                               /out/usr/local/bin/
COPY --from=src-frpc       /usr/bin/frpc                                        /out/usr/local/bin/
COPY --from=src-frps       /usr/bin/frps                                        /out/usr/local/bin/
COPY --from=src-zrok2      /usr/local/bin/zrok2                                 /out/usr/local/bin/
COPY --from=src-chisel     /ko-app/chisel                                       /out/usr/local/bin/
COPY --from=src-newt       /usr/local/bin/newt                                  /out/usr/local/bin/
COPY --from=src-nebula     /nebula /nebula-cert                                 /out/usr/local/bin/
COPY --from=src-dnsproxy   /opt/dnsproxy/dnsproxy                               /out/usr/local/bin/
COPY --from=src-gost       /bin/gost                                            /out/usr/local/bin/
COPY --from=src-adguardhome /opt/adguardhome/AdGuardHome                        /out/usr/local/bin/
COPY --from=src-singbox    /usr/local/bin/sing-box                              /out/usr/local/bin/
COPY --from=src-coredns    /coredns                                             /out/usr/local/bin/
COPY --from=src-bore       /bore                                                /out/usr/local/bin/
# sish: イメージの中では /app/app という名前なので sish に直す
COPY --from=src-sish       /app/app                                             /out/usr/local/bin/sish
# ngrok: /bin/ngrok は /nix/store/<ハッシュ>-ngrok-<版>/bin/ngrok への絶対パスのリンクで、ハッシュが版ごとに変わる。
# イメージを丸ごと /src に写してからリンクを解いて実体を取る
COPY --from=src-ngrok / /src/ngrok/
RUN set -eux; \
    target="$(readlink /src/ngrok/bin/ngrok)"; \
    case "${target}" in /nix/store/*/bin/ngrok) ;; *) echo "unexpected ngrok link: ${target}"; exit 1 ;; esac; \
    cp "/src/ngrok${target}" "${B}/ngrok"; \
    rm -rf /src
# 作者の GitHub のリリースから（公式イメージが無いか、イメージの中身がこの VyOS で動かないもの）
ARG WSTUNNEL_VERSION
ARG RATHOLE_VERSION
ARG TRIPPY_VERSION
# rathole と trippy は作者がチェックサムも署名も出していない（2026-11-22 に GitHub の API で確かめた）。
# 代わりに、2026-11-22 に落としたものの sha256 をここに固定する（最初に見たものを信じる形。版を変えたらここも直す）
ARG RATHOLE_SHA256=fa4a6fc63d86f8f1faa7c103a845e4715ce79a048455c0eec897b27237576564
ARG TRIPPY_SHA256=73af939aa94e9e0f07cac2b3c8177e02a6b1c3be88299d85988e02be81ae7004
WORKDIR /dl
RUN set -eux; \
    # wstunnel: 公式イメージの中身は glibc 2.38 が要るので、静的リンクのリリース物を使う。作者の checksums.txt で確かめる
    f="wstunnel_${WSTUNNEL_VERSION}_linux_arm64.tar.gz"; \
    base="https://github.com/erebe/wstunnel/releases/download/v${WSTUNNEL_VERSION}"; \
    curl -fSL --retry 3 -o "${f}" "${base}/${f}"; \
    curl -fSL --retry 3 -o checksums.txt "${base}/checksums.txt"; \
    grep -E "  ${f}\$" checksums.txt | sha256sum -c -; \
    tar -xzf "${f}" wstunnel; install -m 0755 wstunnel "${B}/wstunnel"; \
    # rathole: 公式イメージに arm64 が無いので、musl の静的リンクのリリース物
    f=rathole-aarch64-unknown-linux-musl.zip; \
    curl -fSL --retry 3 -o "${f}" "https://github.com/rapiz1/rathole/releases/download/${RATHOLE_VERSION}/${f}"; \
    echo "${RATHOLE_SHA256}  ${f}" | sha256sum -c -; \
    unzip -o "${f}" rathole; install -m 0755 rathole "${B}/rathole"; \
    # trippy: ghcr のイメージを匿名で引けなかったので、musl の静的リンクのリリース物。コマンド名は trip
    f="trippy-${TRIPPY_VERSION}-aarch64-unknown-linux-musl.tar.gz"; \
    curl -fSL --retry 3 -o "${f}" "https://github.com/fujiapple852/trippy/releases/download/${TRIPPY_VERSION}/${f}"; \
    echo "${TRIPPY_SHA256}  ${f}" | sha256sum -c -; \
    tar -xzf "${f}"; install -m 0755 "trippy-${TRIPPY_VERSION}-aarch64-unknown-linux-musl/trip" "${B}/trip"; \
    cd /; rm -rf /dl
# zerotier: 公式イメージは 1.14.2 のまま止まっているので、ZeroTier の公式 apt リポジトリ（bookworm、arm64）の deb から取る。
# 確かめ方は apt と同じ鎖: 固定した鍵で InRelease の署名 → InRelease の sha256 で Packages → Packages の sha256 で deb。
# 鍵 keys/zerotier-contact.gpg は https://download.zerotier.com/contact%40zerotier.com.gpg を gpg --dearmor したもの。
# 指紋 74A5 E9C4 58E1 A431 F1DA 57A7 1657 1988 23E5 2A61 が https://install.zerotier.com に埋め込まれた鍵と同じことを確かめた。
# 動的リンク（libssl3、libstdc++6 など）。VyOS の rootfs で ldd が通ることは README に書いた手順で確かめる
ARG ZEROTIER_VERSION
COPY keys/zerotier-contact.gpg /keys/zerotier.gpg
WORKDIR /dl
RUN set -eux; \
    repo=https://download.zerotier.com/debian/bookworm; \
    curl -fSL --retry 3 -o InRelease "${repo}/dists/bookworm/InRelease"; \
    gpgv --keyring /keys/zerotier.gpg InRelease; \
    sum="$(awk '/^SHA256:/{f=1;next} /^[A-Za-z]/{f=0} f && $3=="main/binary-arm64/Packages"{print $1}' InRelease)"; \
    [ -n "${sum}" ] || exit 1; \
    curl -fSL --retry 3 -o Packages "${repo}/dists/bookworm/main/binary-arm64/Packages"; \
    echo "${sum}  Packages" | sha256sum -c -; \
    stanza="$(awk -v v="${ZEROTIER_VERSION}" 'BEGIN{RS=""} /(^|\n)Package: zerotier-one\n/ && $0 ~ "\nVersion: " v "\n" {print; exit}' Packages)"; \
    file="$(printf '%s\n' "${stanza}" | awk '/^Filename:/{print $2}')"; \
    debsum="$(printf '%s\n' "${stanza}" | awk '/^SHA256:/{print $2}')"; \
    [ -n "${file}" ] && [ -n "${debsum}" ] || { echo "zerotier-one ${ZEROTIER_VERSION} not found"; exit 1; }; \
    curl -fSL --retry 3 -o zt.deb "${repo}/${file}"; \
    echo "${debsum}  zt.deb" | sha256sum -c -; \
    dpkg-deb -x zt.deb x; \
    install -m 0755 x/usr/sbin/zerotier-one "${B}/zerotier-one"; \
    ln -s zerotier-one "${B}/zerotier-cli"; ln -s zerotier-one "${B}/zerotier-idtool"; \
    cd /; rm -rf /dl
# 許諾書（licenses/<名前>/ をそのまま /usr/share/doc/<名前>/ へ）と、ソースの場所（licenses/SOURCES.md）。
# GPL・AGPL・MPL のものはソースの場所の案内もバイナリと同じイメージの中に置く（README「許諾書とソース」）
COPY licenses/ /out/usr/share/doc/
# 外すもの（ADDONS_EXCLUDE）を消し、入ったものの一覧を残す
ARG ADDONS_EXCLUDE
ARG TAILSCALE_VERSION CLOUDFLARED_VERSION NETBIRD_VERSION NGROK_VERSION FRP_VERSION ZROK2_VERSION CHISEL_VERSION \
    NEWT_VERSION NEBULA_VERSION DNSPROXY_VERSION GOST_VERSION ADGUARDHOME_VERSION SINGBOX_VERSION COREDNS_VERSION \
    BORE_VERSION SISH_VERSION
RUN set -eux; \
    for n in ${ADDONS_EXCLUDE}; do \
        case "${n}" in \
            tailscale)   rm -f "${B}/tailscale" "${B}/tailscaled" ;; \
            frp)         rm -f "${B}/frpc" "${B}/frps" ;; \
            nebula)      rm -f "${B}/nebula" "${B}/nebula-cert" ;; \
            zerotier)    rm -f "${B}/zerotier-one" "${B}/zerotier-cli" "${B}/zerotier-idtool" ;; \
            adguardhome) rm -f "${B}/AdGuardHome" ;; \
            trippy)      rm -f "${B}/trip" ;; \
            cloudflared|netbird|ngrok|zrok2|chisel|newt|dnsproxy|gost|sing-box|coredns|bore|sish|wstunnel|rathole) \
                         rm -f "${B}/${n}" ;; \
            *) echo "unknown addon in ADDONS_EXCLUDE: ${n}"; exit 1 ;; \
        esac; \
        rm -rf "/out/usr/share/doc/${n}"; \
    done; \
    mkdir -p /out/usr/local/share/routepod; \
    { for kv in tailscale=${TAILSCALE_VERSION} cloudflared=${CLOUDFLARED_VERSION} netbird=${NETBIRD_VERSION} \
               ngrok=${NGROK_VERSION} frp=${FRP_VERSION} zrok2=${ZROK2_VERSION} chisel=${CHISEL_VERSION} \
               newt=${NEWT_VERSION} nebula=${NEBULA_VERSION} dnsproxy=${DNSPROXY_VERSION} gost=${GOST_VERSION} \
               adguardhome=${ADGUARDHOME_VERSION} sing-box=${SINGBOX_VERSION} coredns=${COREDNS_VERSION} \
               bore=${BORE_VERSION} sish=${SISH_VERSION} wstunnel=${WSTUNNEL_VERSION} rathole=${RATHOLE_VERSION} \
               trippy=${TRIPPY_VERSION} zerotier=${ZEROTIER_VERSION}; do \
          case " ${ADDONS_EXCLUDE} " in *" ${kv%%=*} "*) ;; *) echo "${kv}" ;; esac; \
      done; } > /out/usr/local/share/routepod/addons.txt; \
    chmod 0755 "${B}"/*; ls -l "${B}"

# ---------------------------------------------------------------------------
# stream-src: 公式 VyOS Stream のソースを落として確かめる（Stream から組む前段。docker build --target stream-src で単体で通せる）
# 鍵 keys/vyos-release.minisign.pub は VyOS の公式の release 鍵。次の2か所が同じ値を出していることを 2026-11-22 に確かめた:
#   https://vyos.net/get/stream/ の「Verifying image signatures」（minisign -Vm <file> -P RWTR1ty93...）
#   https://github.com/vyos/vyos-build/blob/91ccacad5e507a3aa70defe671bb633ceca54c4a/data/live-build-config/includes.chroot/usr/share/vyos/keys/vyos-release.minisign.pub
# tarball の中は vyos-<版>-sources/{src/src.tar.gz（Debian の元パッケージのソース）, vyos-tarballs/vyos_tarballs.tar.gz（VyOS が組むパッケージのソース）}
# ---------------------------------------------------------------------------
FROM ${BUILDER_IMAGE} AS stream-src
ARG STREAM_VERSION
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl minisign \
    && rm -rf /var/lib/apt/lists/*
COPY keys/vyos-release.minisign.pub /keys/vyos-release.pub
WORKDIR /stream
RUN set -eux; \
    f="circinus-${STREAM_VERSION}.tar.gz"; \
    base="https://community-downloads.vyos.dev/stream/${STREAM_VERSION}"; \
    curl -fSL --retry 3 -o "${f}.minisig" "${base}/${f}.minisig"; \
    curl -fSL --retry 3 -o "${f}" "${base}/${f}"; \
    minisign -V -p /keys/vyos-release.pub -m "${f}" -x "${f}.minisig"; \
    grep '^trusted comment: ' "${f}.minisig" | grep -qF "$(printf '\tfile:%s\t' "${f}")"; \
    # VyOS が組むパッケージのソース（vyos-build、vyos-1x、linux-kernel、frr など）だけを展開する。Debian の元ソースは開かない
    tar -xzOf "${f}" "vyos-${STREAM_VERSION}-sources/vyos-tarballs/vyos_tarballs.tar.gz" | tar -xz; \
    rm -f "${f}"; \
    ls

# ---------------------------------------------------------------------------
# iso-stream: Stream から組んだ ISO を受け取る（組む手順は README の TODO。いまは STREAM_ISO_IMAGE が無いので選ぶとビルドが止まる）
# ---------------------------------------------------------------------------
FROM ${STREAM_ISO_IMAGE} AS iso-stream

# ---------------------------------------------------------------------------
# ISO の段（予備）: 有志のビルドの ISO を落として確かめる
# ---------------------------------------------------------------------------
FROM ${BUILDER_IMAGE} AS iso-community
ARG COMMUNITY_RELEASE
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl minisign \
    && rm -rf /var/lib/apt/lists/*
# 公開鍵はダウンロード物の中のものを信じず、リポに固定したものを使う。
# 出どころ: https://github.com/huihuimoe/vyos-arm64-build/blob/54a1211516dab68909d9256fc89518227d56e3c1/data/huihuimoe-vyos-arm64.minisign.pub
#   （2025-03-05 のコミット 9f00de3183「add official minisign」で入り、以後変わっていない。鍵 ID C1169BE6CDC5E3B9。
#    同じリポの .github/workflows/auto-build.yml がこの鍵の対になる秘密鍵で ISO に署名している）
COPY keys/huihuimoe-vyos-arm64.minisign.pub /keys/vyos.pub
WORKDIR /work
RUN set -eux; \
    iso="vyos-${COMMUNITY_RELEASE}-generic-arm64.iso"; \
    base="https://github.com/huihuimoe/vyos-arm64-build/releases/download/${COMMUNITY_RELEASE}"; \
    curl -fSL --retry 3 -o "${iso}.minisig" "${base}/${iso}.minisig"; \
    curl -fSL --retry 3 -o "${iso}" "${base}/${iso}"; \
    # 署名が合わなければ minisign が 0 以外で終わり、ビルドが止まる
    minisign -V -p /keys/vyos.pub -m "${iso}" -x "${iso}.minisig"; \
    # 署名の trusted comment に書かれたファイル名が、名指しした ISO と同じかも見る（別の版の ISO と署名の取り違え防止）
    # minisign -V は trusted comment の署名も確かめるので、そこに書かれたファイル名も信じてよい
    grep '^trusted comment: ' "${iso}.minisig" | grep -qF "$(printf '\tfile:%s\t' "${iso}")"; \
    mv "${iso}" vyos.iso

FROM iso-${VYOS_SOURCE} AS iso

# ---------------------------------------------------------------------------
# rootfs 作り
# 手直しは VyOS 公式の scripts/iso-to-oci を写したもの。写した版:
#   https://github.com/vyos/vyos-build/blob/91ccacad5e507a3aa70defe671bb633ceca54c4a/scripts/iso-to-oci
# コメントの「L数字」はその版の行番号。tar に固めて docker import する部分（L201-L216）は、
# この段のあとで COPY する形に置き換えたので写していない。
# ---------------------------------------------------------------------------
FROM ${BUILDER_IMAGE} AS rootfs
ARG ROUTEPOD_URL
RUN apt-get update \
    && apt-get install -y --no-install-recommends xorriso squashfs-tools jq \
    && rm -rf /var/lib/apt/lists/*
COPY --from=iso /work/vyos.iso /work/vyos.iso
WORKDIR /work
RUN set -eux; \
    R=/rootfs; \
    # L94-L98: version.json と squashfs を ISO から抜く
    xorriso -osirrox on -indev vyos.iso -extract /version.json version.json; \
    xorriso -osirrox on -indev vyos.iso -extract /live/filesystem.squashfs filesystem.squashfs; \
    rm vyos.iso; \
    # 中身が arm64 の ISO であることを確かめる（L104-L105 が読む architecture）
    test "$(jq -r '.architecture // "amd64"' version.json)" = arm64; \
    # L101-L102: 展開。unsquashfs は直せない xattr などで 2 を返すことがあり、公式も 2 を成功扱いにしている（L20-L22, L101）
    rc=0; unsquashfs -follow -dest "${R}" filesystem.squashfs >/dev/null || rc=$?; \
    [ "${rc}" -eq 0 ] || [ "${rc}" -eq 2 ]; \
    rm filesystem.squashfs; \
    cp version.json "${R}/.routepod-upstream-version.json"; \
    # VyOS の artwork（「V」のロゴや起動画面の絵）は all rights reserved で、配る物に入れない（VyOS の EULA 4、vyos-build の LICENSE.artwork）。
    # LICENSE.artwork が名指しする splash.png（isolinux と grub）は ISO の側の物で、この段は squashfs しか取り出さないので入ってこない。
    # 2026.11.20 の squashfs には VyOS の絵が1枚も無いことを一覧で確かめた（README「VyOS の名前と絵について」）。
    # 版が上がって入ってきても配らないよう、名前に vyos か splash を含む画像を消す（消したものはビルドのログに出る）
    find "${R}" -type f \( -iname '*vyos*' -o -iname '*splash*' \) \
        \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.svg' -o -iname '*.svgz' -o -iname '*.xpm' \
           -o -iname '*.ico' -o -iname '*.icns' -o -iname '*.bmp' -o -iname '*.gif' -o -iname '*.webp' \) -print -delete; \
    # L108-L109: ロケール
    sed -i 's/^LANG=.*$/LANG=C.UTF-8/' "${R}/etc/default/locale"; \
    # L111-L117: ログイン前の案内（名前は RoutePod に替える）
    printf 'Welcome to RoutePod - \\n \\l\n\n' > "${R}/etc/issue"; \
    : > "${R}/etc/issue.net"; \
    # 利用者に見える製品の名前を RoutePod に替える（VyOS の EULA 4 が、VyOS の商標を付けたままの配布を認めないため。README）。
    # 替えるのは表示の文字列だけ。パッケージ名、コマンド名、設定ツリー、上流の著作権表示、version.json は替えない（動かなくなるのと、出どころの表示を残すため）。
    # 上流の文字列が変わって置き換えが空振りしたら、下の確かめでビルドが止まる。
    # os-release: 名前と ID を替え、VyOS の窓口の URL をこのプロジェクトのものにする（VyOS のコードは os-release を読まない。2026-11-27 に grep で確かめた）
    sed -i -e 's/^PRETTY_NAME="VyOS /PRETTY_NAME="RoutePod /' -e 's/^NAME="VyOS"$/NAME="RoutePod"/' \
        -e 's/^ID=vyos$/ID=routepod\nID_LIKE=debian/' \
        -e '/^HOME_URL=/d' -e '/^SUPPORT_URL=/d' -e '/^BUG_REPORT_URL=/d' -e '/^DOCUMENTATION_URL=/d' -e '/^$/d' "${R}/etc/os-release"; \
    printf 'HOME_URL="%s"\nBUG_REPORT_URL="%s/issues"\nDOCUMENTATION_URL="%s#readme"\n' \
        "${ROUTEPOD_URL}" "${ROUTEPOD_URL}" "${ROUTEPOD_URL}" >> "${R}/etc/os-release"; \
    # 起動のたびに /etc/issue を書き直す既定の文字列（system login banner を設定していないとき）
    sed -i "s/'issue': 'Welcome to VyOS - /'issue': 'Welcome to RoutePod - /" "${R}/usr/libexec/vyos/conf_mode/system_login_banner.py"; \
    # ログイン後の案内（/etc/motd の元）。V の形の文字の飾りも外す
    printf '%s\n' 'Welcome to RoutePod!' '' '   RoutePod {{ version_data.version }}' '   {{ version_data.release_train }}' '' \
        " * Project:        ${ROUTEPOD_URL}" '' \
        'You can change this banner using "set system login banner post-login" command.' '' \
        'RoutePod includes multiple components; you can check individual component' \
        'licenses under /usr/share/doc/*/copyright' > "${R}/usr/share/vyos/templates/login/default_motd.j2"; \
    sed -i 's/This VyOS system/This RoutePod system/' "${R}/usr/share/vyos/templates/login/motd_vyos_nonproduction.j2"; \
    # show version の1行目
    sed -i 's/^Version:          VyOS {{version}}$/Version:          RoutePod {{version}}/' "${R}/usr/libexec/vyos/op_mode/version.py"; \
    # 外の機器に名乗る名前（SNMP の sysDescr、LLDP の platform と description）
    sed -i 's/^sysDescr VyOS /sysDescr RoutePod /' "${R}/usr/share/vyos/templates/snmp/etc.snmpd.conf.j2"; \
    sed -i -e 's/^configure system platform VyOS$/configure system platform RoutePod/' \
        -e 's/^configure system description "VyOS /configure system description "RoutePod /' "${R}/usr/share/vyos/templates/lldp/vyos.conf.j2"; \
    # 最初の起動の設定のホスト名（プロンプトの @ の後ろ）。ログインの利用者名 vyos は替えない（VyOS の手順と既定の設定がこの名前を前提にする）
    sed -i 's/^    host-name "vyos"$/    host-name "routepod"/' "${R}/usr/share/vyos/config.boot.default"; \
    # 確かめ: 替えたものに VyOS の名前が残っていないこと、新しい名前が入ったこと
    if grep -i vyos "${R}/etc/os-release" "${R}/etc/issue" "${R}/usr/share/vyos/templates/login/default_motd.j2" "${R}/usr/share/vyos/templates/login/motd_vyos_nonproduction.j2"; then \
        echo "the VyOS name is left (above)"; exit 1; fi; \
    grep -qx 'NAME="RoutePod"' "${R}/etc/os-release"; grep -qx 'ID=routepod' "${R}/etc/os-release"; \
    grep -qF "'issue': 'Welcome to RoutePod - " "${R}/usr/libexec/vyos/conf_mode/system_login_banner.py"; \
    grep -qF 'This RoutePod system' "${R}/usr/share/vyos/templates/login/motd_vyos_nonproduction.j2"; \
    grep -qxF 'Version:          RoutePod {{version}}' "${R}/usr/libexec/vyos/op_mode/version.py"; \
    grep -qx 'sysDescr RoutePod {{ version }}' "${R}/usr/share/vyos/templates/snmp/etc.snmpd.conf.j2"; \
    grep -qx 'configure system platform RoutePod' "${R}/usr/share/vyos/templates/lldp/vyos.conf.j2"; \
    grep -qF 'configure system description "RoutePod ' "${R}/usr/share/vyos/templates/lldp/vyos.conf.j2"; \
    grep -qx '    host-name "routepod"' "${R}/usr/share/vyos/config.boot.default"; \
    # L119-L133: コンテナで要らない・害のある unit を mask
    for unit in getty.target auditd.service atopacct.service; do \
        ln -sf /dev/null "${R}/etc/systemd/system/${unit}"; \
    done; \
    # L135-L140: kea-dhcp-ddns-server の自動起動を外す
    for unit in kea-dhcp-ddns-server.service; do \
        find "${R}/etc/systemd/system" -name "${unit}" \( -path '*.wants/*' -o -path '*.requires/*' \) -delete; \
    done; \
    # L142-L154: ファームウェア、カーネル、モジュールを抜く（箱のカーネルで動く）。
    # L144 の libwireshark は x86_64 の名前なので、arm64 では aarch64 の名前で同じことをする（ここだけ写しかえ）
    rm -rf "${R}/lib/firmware/"; \
    rm -rf "${R}"/usr/lib/aarch64-linux-gnu/libwireshark.so*; \
    set -- "${R}"/boot/vmlinuz-*; \
    [ "$#" -eq 1 ] || exit 1; [ -f "$1" ] || exit 1; \
    rm -rf "${R}/lib/modules/${1##*/vmlinuz-}"; \
    rm -rf "${R}/boot"; \
    rm -rf "${R}/root/.gnupg"; \
    # L156-L178: Podman とその周り（コンテナの中でコンテナは動かさない）
    rm -f "${R}/etc/systemd/system/default.target.wants/podman.service"; \
    rm -f "${R}/usr/lib/systemd/system/podman.service"; \
    rm -f "${R}/usr/lib/systemd/system/podman.socket"; \
    rm -f "${R}/usr/lib/systemd/system/netavark-dhcp-proxy.service"; \
    rm -f "${R}/usr/lib/systemd/system/netavark-dhcp-proxy.socket"; \
    rm -f "${R}/usr/lib/systemd/system/netavark-firewalld-reload.service"; \
    rm -f "${R}/usr/lib/systemd/system-generators/podman-system-generator"; \
    rm -f "${R}/usr/lib/systemd/user-generators/podman-user-generator"; \
    rm -f "${R}/usr/lib/tmpfiles.d/podman.conf"; \
    rm -rf "${R}/usr/lib/podman"; \
    rm -rf "${R}/usr/libexec/podman"; \
    rm -f "${R}/usr/bin/podman" "${R}/usr/bin/podman-remote" \
          "${R}/usr/bin/podmansh" "${R}/usr/bin/conmon" \
          "${R}/usr/bin/fuse-overlayfs" "${R}/usr/bin/runc" \
          "${R}/usr/sbin/runc"; \
    rm -rf "${R}/etc/containers"; \
    rm -rf "${R}/usr/share/containers"; \
    # L180-L193: コンテナで使えない機能を CLI から消す（node.def の木を消すだけ）
    rm -rf "${R}/opt/vyatta/share/vyatta-cfg/templates/container"; \
    for tree in add connect delete generate restart show update; do \
        rm -rf "${R}/opt/vyatta/share/vyatta-op/templates/${tree}/container"; \
    done; \
    rm -rf "${R}/opt/vyatta/share/vyatta-cfg/templates/system/console"; \
    rm -rf "${R}/opt/vyatta/share/vyatta-cfg/templates/system/option/kernel"; \
    rm -rf "${R}/opt/vyatta/share/vyatta-cfg/templates/system/option/startup-beep"; \
    rm -rf "${R}/opt/vyatta/share/vyatta-cfg/templates/system/option/root-partition-auto-resize"; \
    rm -rf "${R}/opt/vyatta/share/vyatta-cfg/templates/system/option/reboot-on-panic"; \
    rm -rf "${R}/opt/vyatta/share/vyatta-cfg/templates/system/option/performance"; \
    # L195-L199: /config を /opt/vyatta/etc/config へのリンクにする
    rmdir "${R}/config"; \
    ln -s /opt/vyatta/etc/config "${R}/config"

# ---------------------------------------------------------------------------
# できあがり
# ---------------------------------------------------------------------------
FROM scratch
COPY --from=rootfs /rootfs/ /
# 足すバイナリ（README の表）。置くだけで、起動も設定もしない（AdGuard Home と CoreDNS は VyOS の DNS と 53 番がぶつかる）
COPY --from=addons /out/ /
# iso-to-oci が docker import に付けるよう案内するもの（L210-L215）と同じ
CMD ["/sbin/init"]
HEALTHCHECK --start-period=10s CMD systemctl is-system-running
