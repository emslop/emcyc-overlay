# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

RUST_MIN_VER="1.95"
inherit cargo xdg

DESCRIPTION="Open-source PDF reader and editor written in Rust"
HOMEPAGE="https://github.com/storytold/pdfcraft"
SRC_URI="https://github.com/storytold/pdfcraft/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz"

LICENSE="|| ( MIT Apache-2.0 )"
SLOT="0"
KEYWORDS="~amd64"

# Pinned Git dependencies are fetched before generating the offline config.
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
PDFCRAFT_RELEASE_DATE="2026-12-01"

src_unpack() {
	default
	local fetchhome="${WORKDIR}/cargo_fetch"
	mkdir -p "${fetchhome}" "${ECARGO_VENDOR}" || die
	pushd "${S}" >/dev/null || die
	CARGO_HOME="${fetchhome}" "${CARGO}" fetch --locked || die "cargo fetch failed"
	CARGO_HOME="${fetchhome}" "${CARGO}" vendor --locked "${ECARGO_VENDOR}" >/dev/null \
		|| die "cargo vendor failed"
	popd >/dev/null || die
	cargo_gen_config
	ln -s "${fetchhome}/git" "${ECARGO_HOME}/git" || die
}

src_compile() {
	# Use atspi-common's XML rather than a directory found through cwd.
	export LOCKSTEP_XML_PATH="${ECARGO_VENDOR}/atspi-common/xml"
	cargo_src_compile --package pdfcraft --package pdfcraft-cli
}

src_install() {
	dobin "$(cargo_target_dir)/pdfcraft" "$(cargo_target_dir)/pdfcraft-cli"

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
