# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

RUST_MIN_VER="1.95"
inherit cargo multiprocessing xdg

DESCRIPTION="Open-source PDF reader and editor written in Rust"
HOMEPAGE="https://github.com/storytold/pdfcraft"
SRC_URI="https://github.com/storytold/pdfcraft/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz"

LICENSE="|| ( MIT Apache-2.0 )"
SLOT="0"
KEYWORDS="~amd64"

# Dependencies are fetched from Cargo.lock at unpack time.
RESTRICT="network-sandbox test"

RDEPEND="
	dev-libs/wayland
	media-libs/vulkan-loader
	x11-libs/libxkbcommon
"
BDEPEND="
	dev-vcs/git
	virtual/pkgconfig
"

QA_FLAGS_IGNORED="usr/bin/pdfcraft usr/bin/pdfcraft-cli"
PDFCRAFT_RELEASE_DATE="2026-12-02"

src_unpack() {
	default

	# Cargo.lock holds two winprint 0.2.1 git sources, which `cargo vendor`
	# rejects. Keep cargo's own fetch cache and build offline against it.
	mkdir -p "${WORKDIR}/cargo_fetch" || die
	pushd "${S}" >/dev/null || die
	CARGO_HOME="${WORKDIR}/cargo_fetch" "${CARGO}" fetch --locked \
		|| die "cargo fetch failed"
	popd >/dev/null || die
}

src_compile() {
	# Use atspi-common's XML rather than a directory found through cwd.
	export LOCKSTEP_XML_PATH="$(echo "${WORKDIR}"/cargo_fetch/registry/src/*/atspi-common-*/xml)"

	export CARGO_HOME="${WORKDIR}/cargo_fetch"
	export CARGO_TARGET_DIR="${WORKDIR}/target"
	"${CARGO}" build --release --locked --offline --jobs "$(makeopts_jobs)" \
		--package pdfcraft --package pdfcraft-cli || die "cargo build failed"
}

src_install() {
	dobin "${WORKDIR}/target/release/pdfcraft" "${WORKDIR}/target/release/pdfcraft-cli"

	local app_id=ai.storyteller.pdfcraft
	insinto /usr/share/applications
	doins "packaging/linux/${app_id}.desktop"
	insinto /usr/share/mime/packages
	newins "packaging/linux/${app_id}.mime.xml" "${app_id}.xml"
	insinto /usr/share/icons
	doins -r assets/app-icon/hicolor

	sed -e "s/@VERSION@/${PV}/g" -e "s/@DATE@/${PDFCRAFT_RELEASE_DATE}/g" \
		"packaging/linux/${app_id}.metainfo.xml.in" > "${T}/${app_id}.metainfo.xml" || die
	insinto /usr/share/metainfo
	doins "${T}/${app_id}.metainfo.xml"

	dodoc README.md
}

pkg_postinst() {
	xdg_pkg_postinst
	ewarn "OCR model files are not bundled by this ebuild."
}
