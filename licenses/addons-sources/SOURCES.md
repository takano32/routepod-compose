# 同梱したバイナリのソースと許諾書（Sources and licenses of the bundled binaries）

`/usr/local/bin` のバイナリは、どれも上流の公式イメージ・公式リリース・公式 apt リポジトリのものを、**改変せずにそのまま**取り出したものです。
Every binary in `/usr/local/bin` was taken **unmodified** from the upstream's official image, release or apt repository.

- 許諾書は `/usr/share/doc/<名前>/` にあります（Licenses are in `/usr/share/doc/<name>/`）。
- 実際に入っている版は `/usr/local/share/vyos-docker/addons.txt` にあります（The versions actually built in are listed there）。
- 下の表は、このリポジトリの既定の版についてのものです。別の版で組んだイメージでは、`addons.txt` の版のタグを上流で見てください（If you built with other versions, use the upstream tag of the version in `addons.txt`）。
- **GPL-3.0、AGPL-3.0、MPL-2.0 のものの対応するソース（Corresponding Source）は、表の上流のタグ（コミット）です。**
  The Corresponding Source for the GPL-3.0, AGPL-3.0 and MPL-2.0 parts is the upstream tag (commit) in the table.
  ソースの置き場は上流のリポジトリで、このイメージの配布元とは別のサーバにあります。
- 各バイナリが取り込んでいる依存ライブラリ（Go のモジュール、Rust のクレート）の許諾書は、ここには集めていません。上流のタグの `go.mod`、`Cargo.lock` から辿れます。

| 名前 | 版 | ライセンス | ソース（上流のタグとコミット） |
| --- | --- | --- | --- |
| tailscale | v1.104.7 | BSD-3-Clause | https://github.com/tailscale/tailscale/tree/v1.104.7 （cbc74fe48ef1） |
| cloudflared | 2026.11.1 | Apache-2.0 | https://github.com/cloudflare/cloudflared/tree/2026.11.1 （518d7f7969b7） |
| netbird | 0.83.2 | BSD-3-Clause（クライアント。リポジトリの LICENSE が、`management/`、`signal/`、`relay/`、`combined/` だけを AGPL-3.0 と書いている） | https://github.com/netbirdio/netbird/tree/v0.83.2 （6d4814d22726） |
| ngrok | 3.39.13 | **プロプライエタリ**（`/usr/share/doc/ngrok/NOTICE`。ソースは無い） | https://ngrok.com/tos |
| frp（frpc、frps） | v0.72.0 | Apache-2.0 | https://github.com/fatedier/frp/tree/v0.72.0 （bafec21abce5） |
| zrok2 | 2.0.11 | Apache-2.0 | https://github.com/openziti/zrok/tree/v2.0.11 （d8e5316dc79c） |
| chisel | 1.12.0 | MIT | https://github.com/jpillora/chisel/tree/v1.12.0 （fe4f4fe7e6a8） |
| newt | 1.20.1 | **AGPL-3.0** | https://github.com/fosrl/newt/tree/1.20.1 （745110e75fef） |
| nebula（nebula、nebula-cert） | 1.12.0 | MIT | https://github.com/slackhq/nebula/tree/v1.12.0 （fb4ef139cbb4） |
| dnsproxy | v0.86.0 | Apache-2.0 | https://github.com/AdguardTeam/dnsproxy/tree/v0.86.0 （f2a42ab8563b） |
| gost | 3.3.3 | MIT | https://github.com/go-gost/gost/tree/v3.3.3 （3d514c57230b） |
| AdGuard Home | v1.0.0 | **GPL-3.0** | https://github.com/AdguardTeam/AdGuardHome/tree/v1.0.0 （7d2f42b0ae1c） |
| sing-box | v1.14.4 | **GPL-3.0** と追加条項（派生物は同意なしに sing-box の名前を使えず、関係があるように見せてもいけない。`/usr/share/doc/sing-box/LICENSE`） | https://github.com/SagerNet/sing-box/tree/v1.14.4 （c005f35300ce） |
| coredns | 1.15.0 | Apache-2.0 | https://github.com/coredns/coredns/tree/v1.15.0 （a6fde3fe339c） |
| bore | 0.6.0 | MIT | https://github.com/ekzhang/bore/tree/v0.6.0 （8e059cdaf993） |
| sish | v4.1.1 | MIT | https://github.com/antoniomika/sish/tree/v4.1.1 （32b7d07e5641） |
| wstunnel | 11.1.0 | BSD-3-Clause | https://github.com/erebe/wstunnel/tree/v11.1.0 （d1bc22c48a26） |
| rathole | v0.5.0 | Apache-2.0 | https://github.com/rapiz1/rathole/tree/v0.5.0 （ebb764ae53d7） |
| trippy | 0.13.0 | Apache-2.0 | https://github.com/fujiapple852/trippy/tree/0.13.0 （7fd4098ae50d） |
| zerotier-one | 1.16.2 | **MPL-2.0**（`/usr/share/doc/zerotier/LICENSE-MPL.txt`）。ただし公式ビルドには、非商用に限る source-available の部分（組み込みのネットワークコントローラ、`nonfree/`）も入っている（`/usr/share/doc/zerotier/nonfree-LICENSE.md`）。商用で使うなら ZeroTier との別の契約が要る | https://github.com/zerotier/ZeroTierOne/tree/1.16.2 （fe29cd88886e） |

名前の使い方について。このイメージは上記の各プロジェクトとは無関係の非公式のものです。名前は、何が入っているかを示すためだけに書いています。
This image is unofficial and unaffiliated with the projects above; their names are used only to say what is inside.
