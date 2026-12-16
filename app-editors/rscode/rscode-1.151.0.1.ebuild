# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

RUST_MIN_VER="1.95"
inherit cargo check-reqs multiprocessing xdg

# The port is built against the VS Code release tag its version starts with.
VSCODE_PV="${PV%.*}"

DESCRIPTION="Visual Studio Code, rebuilt in Rust on GPUI"
HOMEPAGE="https://rscode.app https://github.com/rokartur/rscode"
SRC_URI="
	https://github.com/rokartur/rscode/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz
	https://github.com/microsoft/vscode/archive/refs/tags/${VSCODE_PV}.tar.gz -> vscode-${VSCODE_PV}.tar.gz
"

LICENSE="Apache-2.0 MIT"
SLOT="0"
KEYWORDS="~amd64"

# Crates, the Zig packages for libghostty-vt and VS Code's npm tree are
# fetched at build time.
RESTRICT="mirror network-sandbox strip test"

RDEPEND="
	!app-editors/rscode-bin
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
DEPEND="
	${RDEPEND}
	app-arch/zstd
	app-crypt/libsecret
	app-crypt/mit-krb5
	media-libs/alsa-lib
	media-libs/fontconfig
	media-libs/freetype
	sys-apps/dbus
	x11-libs/libxkbfile
"
BDEPEND="
	>=dev-lang/bun-1.4.5
	>=dev-lang/zig-0.17.1
	>=net-libs/nodejs-24[npm]
	app-misc/jq
	dev-lang/python
	dev-vcs/git
	llvm-core/clang
	net-misc/curl
	sys-apps/file
	virtual/pkgconfig
"

# The fat-LTO link of the app crate outgrew a 16 GB CI runner.
CHECKREQS_MEMORY="16G"

QA_PREBUILT="opt/rscode/*"
QA_FLAGS_IGNORED="opt/rscode/*"

pkg_pretend() {
	check-reqs_pkg_pretend
}

src_unpack() {
	default

	# The build reads the VS Code tree from upstream/ (native/vscode_src.rs).
	mv "${WORKDIR}/vscode-${VSCODE_PV}" "${S}/upstream" || die

	mkdir -p "${WORKDIR}/cargo_fetch" "${WORKDIR}/zig-cache" || die

	pushd "${S}/native" >/dev/null || die
	CARGO_HOME="${WORKDIR}/cargo_fetch" "${CARGO}" fetch --locked \
		|| die "cargo fetch failed"
	popd >/dev/null || die

	# Zig 0.17.1 crashes fetching these during a cold `zig build`.
	pushd "${S}" >/dev/null || die
	ZIG_GLOBAL_CACHE_DIR="${WORKDIR}/zig-cache" bash port/tools/fetch-ghostty-zig-packages \
		|| die "fetching the ghostty Zig packages failed"
	popd >/dev/null || die
}

src_prepare() {
	default

	# port/tools/app-files.ts runs `git rev-parse HEAD` in the source root,
	# and the release tarball has no .git.
	git init -q || die
	git -c user.name=portage -c user.email=portage@localhost \
		commit -q --allow-empty -m "${P}" || die
}

src_compile() {
	export CARGO_HOME="${WORKDIR}/cargo_fetch"
	export CARGO_TARGET_DIR="${WORKDIR}/target"
	export ZIG_GLOBAL_CACHE_DIR="${WORKDIR}/zig-cache"
	export npm_config_cache="${WORKDIR}/npm-cache"
	export VSCODE_SKIP_NODE_VERSION_CHECK=1

	# @vscode/ripgrep's postinstall asks the GitHub API for its binary and gets
	# 403 without a token: export GITHUB_TOKEN through package.env if it fails.
	pushd upstream >/dev/null || die
	npx -y pnpm@12.26.0 install || die "pnpm install failed"
	npx -y pnpm@12.26.0 run compile || die "pnpm compile failed"
	popd >/dev/null || die

	bun port/tools/build-exthost || die "build-exthost failed"

	pushd native >/dev/null || die
	CARGO_PROFILE_RELEASE_DEBUG=false "${CARGO}" build --release --locked --offline \
		--jobs "$(makeopts_jobs)" --package app || die "cargo build failed"
	popd >/dev/null || die

	# port/tools/package-linux up to the app folder: what follows it makes the
	# tar.gz, AppImage, deb and rpm and the update feed entries.
	sed '/^const archive = /,$d' port/tools/package-linux \
		> port/tools/package-dir.ts || die
	OUT="${WORKDIR}/rscode-image" bun port/tools/package-dir.ts \
		|| die "packaging the app folder failed"
}

src_install() {
	local image="${WORKDIR}/rscode-image"

	jq 'del(.updateUrl)' "${image}/resources/app/product.json" > "${T}/product.json" || die
	mv "${T}/product.json" "${image}/resources/app/product.json" || die

	dodir /opt/rscode
	cp -a "${image}/resources" "${ED}/opt/rscode/" || die

	exeinto /opt/rscode
	doexe "${image}/rscode" "${image}/bun"

	exeinto /opt/rscode/bin
	doexe "${image}/bin/rscode"

	dosym ../../opt/rscode/bin/rscode /usr/bin/rscode

	insinto /usr/share/applications
	doins "${image}/com.rokartur.rscode.desktop"

	insinto /usr/share/icons/hicolor/512x512/apps
	doins "${image}/rscode.png"
}
