# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

RUST_MIN_VER="1.100"
inherit cargo xdg

DESCRIPTION="Open-source vector art editor written in pure Rust"
HOMEPAGE="https://github.com/storytold/vectorcraft"
SRC_URI="https://github.com/storytold/vectorcraft/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz"

LICENSE="|| ( MIT Apache-2.0 )"
SLOT="0"
KEYWORDS="~amd64"

# Cargo.toml pins git dependencies and [patch.crates-io] forks of egui, winit
# and craft-libs by rev; crates are fetched from Cargo.lock at unpack time.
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

QA_FLAGS_IGNORED="usr/bin/vectorcraft usr/bin/vectorcraft-cli"

# Release date of v${PV}, substituted for @DATE@ in the AppStream template.
VECTORCRAFT_RELEASE_DATE="2026-12-16"

src_unpack() {
	default

	# cargo_gen_config forces [net] offline = true, so fetch first with a
	# separate CARGO_HOME, vendor registry crates, then generate the config.
	# Same scheme as cargo_live_src_unpack.
	local fetchhome="${WORKDIR}/cargo_fetch"
	mkdir -p "${fetchhome}" "${ECARGO_VENDOR}" || die

	pushd "${S}" >/dev/null || die
	CARGO_HOME="${fetchhome}" "${CARGO}" fetch --locked || die "cargo fetch failed"
	CARGO_HOME="${fetchhome}" "${CARGO}" vendor --locked "${ECARGO_VENDOR}" >/dev/null \
		|| die "cargo vendor failed"
	popd >/dev/null || die

	cargo_gen_config

	# git dependencies are resolved from the checkouts cargo made while fetching
	ln -s "${fetchhome}/git" "${ECARGO_HOME}/git" || die
}

src_compile() {
	# atspi-common's #[validate] macro (zbus-lockstep-macros) scans an XML
	# directory relative to rustc's cwd (${S}) and panics on extensionless
	# files; point it at the crate's own xml/ directory.
	export LOCKSTEP_XML_PATH="${ECARGO_VENDOR}/atspi-common/xml"

	cargo_src_compile --package vectorcraft --package vectorcraft-cli
}

src_install() {
	dobin "$(cargo_target_dir)/vectorcraft"
	dobin "$(cargo_target_dir)/vectorcraft-cli"

	local app_id=ai.storyteller.vectorcraft
	insinto /usr/share/applications
	doins "packaging/linux/${app_id}.desktop"
	insinto /usr/share/mime/packages
	newins "packaging/linux/${app_id}.mime.xml" "${app_id}.xml"
	insinto /usr/share/thumbnailers
	doins "packaging/linux/${app_id}.thumbnailer"
	insinto /usr/share/icons
	doins -r assets/app-icon/hicolor

	sed -e "s/@VERSION@/${PV}/g" -e "s/@DATE@/${VECTORCRAFT_RELEASE_DATE}/g" \
		"packaging/linux/${app_id}.metainfo.xml.in" > "${T}/${app_id}.metainfo.xml" || die
	insinto /usr/share/metainfo
	doins "${T}/${app_id}.metainfo.xml"

	dodoc README.md
}
