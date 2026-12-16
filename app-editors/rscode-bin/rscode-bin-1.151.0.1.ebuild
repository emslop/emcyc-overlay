# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit xdg

DESCRIPTION="Visual Studio Code, rebuilt in Rust on GPUI (prebuilt binary)"
HOMEPAGE="https://rscode.app https://github.com/rokartur/rscode"
SRC_URI="https://github.com/rokartur/rscode/releases/download/v${PV}/RSCode-${PV}-linux-x64.tar.gz -> ${P}-amd64.tar.gz"
S="${WORKDIR}/RSCode-linux-x64"

LICENSE="Apache-2.0 MIT"
SLOT="0"
KEYWORDS="~amd64"
RESTRICT="mirror strip"

RDEPEND="
	>=sys-libs/glibc-2.39
	dev-db/sqlite:3
	dev-libs/glib:2
	|| (
		dev-libs/openssl-compat:3
		dev-libs/openssl:0/3
	)
	dev-libs/wayland
	media-libs/vulkan-loader
	net-libs/glib-networking
	net-libs/webkit-gtk:4.1
	net-misc/curl
	x11-libs/cairo
	x11-libs/gtk+:3
	x11-libs/libX11
	x11-libs/libxcb
	x11-libs/libxkbcommon
"
BDEPEND="
	app-misc/jq
"

QA_PREBUILT="*"

src_prepare() {
	default

	jq 'del(.updateUrl)' resources/app/product.json > "${T}/product.json" || die
	mv "${T}/product.json" resources/app/product.json || die
}

src_install() {
	dodir /opt/rscode
	cp -a resources "${ED}/opt/rscode/" || die

	exeinto /opt/rscode
	doexe rscode bun

	exeinto /opt/rscode/bin
	doexe bin/rscode

	dosym ../../opt/rscode/bin/rscode /usr/bin/rscode

	insinto /usr/share/applications
	doins com.rokartur.rscode.desktop

	insinto /usr/share/icons/hicolor/512x512/apps
	doins rscode.png
}
