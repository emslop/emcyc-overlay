# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit cargo desktop toolchain-funcs udev xdg

DESCRIPTION="Desktop app for configuring Vial-QMK and Vial-RMK programmable keyboards"
HOMEPAGE="https://entropy.tools https://github.com/ergohaven/entropy"
SRC_URI="https://github.com/ergohaven/entropy/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz"

# Project itself is GPL-3+; the license list of bundled crates is
# approximate and should be audited.
LICENSE="GPL-3+ Apache-2.0 BSD BSD-2 ISC MIT MPL-2.0 Unicode-3.0 ZLIB"
SLOT="0"
KEYWORDS="~amd64"

# Crates (including git dependencies) are downloaded at unpack time from
# Cargo.lock.
RESTRICT="network-sandbox mirror test"

# The GUI stack is loaded through dlopen(), so it is not visible as NEEDED.
RDEPEND="
	dev-libs/wayland
	media-libs/libglvnd
	virtual/udev
	x11-libs/libX11
	x11-libs/libXcursor
	x11-libs/libXi
	x11-libs/libXrender
	x11-libs/libxcb
	x11-libs/libxkbcommon[X]
"
DEPEND="${RDEPEND}"
BDEPEND="
	>=dev-lang/rust-1.88
	virtual/pkgconfig
"

QA_FLAGS_IGNORED="usr/bin/entropy"

src_unpack() {
	default

	export CARGO_HOME="${WORKDIR}/cargo_home"

	cd "${S}" || die
	einfo "Fetching Rust crates"
	cargo fetch --locked || die "cargo fetch failed"
}

src_compile() {
	export CARGO_HOME="${WORKDIR}/cargo_home"
	tc-export CC CXX

	cargo build --release --locked --offline \
		--jobs "$(makeopts_jobs)" \
		|| die "cargo build failed"
}

src_install() {
	dobin target/release/entropy

	domenu packaging/linux/entropy.desktop

	insinto /usr/share/metainfo
	doins packaging/linux/com.ergohaven.entropy.metainfo.xml

	udev_dorules packaging/linux/59-vial.rules

	local size
	for size in 16 32 48 64 128 256; do
		newicon -s "${size}" "assets/icons/hicolor/${size}x${size}/apps/entropy.png" entropy.png
	done

	dodoc README.md CHANGELOG.md
}

pkg_postinst() {
	xdg_pkg_postinst
	udev_reload
}

pkg_postrm() {
	xdg_pkg_postrm
	udev_reload
}
