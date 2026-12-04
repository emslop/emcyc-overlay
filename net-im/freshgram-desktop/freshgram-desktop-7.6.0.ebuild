# Copyright 2020-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

PYTHON_COMPAT=( python3_{12..15} )

inherit git-r3 xdg cmake python-any-r1 optfeature flag-o-matic toolchain-funcs

DESCRIPTION="Telegram Desktop fork with AyuGram features, security and local recognition"
HOMEPAGE="https://github.com/Snowy-Fluffy/freshGram"

# Plugin runtime pins, keep in sync with Telegram/plugins_host/runtime/build_bundle.sh
WASMTIME_PV="50.0.1"
CPYTHON_PV="3.14.7"
# Bump on every change of the runtime contents (index revision, 1..1000000)
RUNTIME_REVISION=1

# No source tarball with submodules is published upstream, so fetch the
# release commit (tag v${PV}) with its submodules through git-r3.
EGIT_REPO_URI="https://github.com/Snowy-Fluffy/freshGram.git"
EGIT_COMMIT="c674561db1b0f82f677a2c2ed914b00a1a776cf4"
EGIT_SUBMODULES=(
	'*'
	# Replaced by system packages
	'-Telegram/ThirdParty/GSL'
	'-Telegram/ThirdParty/expected'
	'-Telegram/ThirdParty/hunspell'
	'-Telegram/ThirdParty/kcoreaddons'
	'-Telegram/ThirdParty/kimageformats'
	'-Telegram/ThirdParty/libcbor'
	'-Telegram/ThirdParty/libfido2'
	'-Telegram/ThirdParty/lz4'
	'-Telegram/ThirdParty/range-v3'
	'-Telegram/ThirdParty/xxHash'
	'-Telegram/ThirdParty/QR'
	'-Telegram/ThirdParty/cld3'
	'-Telegram/ThirdParty/TooManyCooks'
	# Static Qt input method plugins, disabled by DESKTOP_APP_DISABLE_QT_PLUGINS
	'-Telegram/ThirdParty/nimf'
	'-Telegram/ThirdParty/hime'
	'-Telegram/ThirdParty/fcitx5-qt'
)

# Prebuilt Wasmtime C API and CPython for WASI, pinned by upstream
# (Telegram/plugins_host/runtime/wasmtime_pins.txt and build_bundle.sh)
SRC_URI="
	plugins? (
		https://github.com/bytecodealliance/wasmtime/releases/download/v${WASMTIME_PV}/wasmtime-v${WASMTIME_PV}-x86_64-linux-c-api.tar.xz
		https://github.com/brettcannon/cpython-wasi-build/releases/download/v${CPYTHON_PV}/python-${CPYTHON_PV}-wasi_sdk-24.zip
	)
"

LICENSE="BSD GPL-3-with-openssl-exception LGPL-2+"
SLOT="0"
KEYWORDS="~amd64"
IUSE="dbus enchant +fonts +pango +plugins +recognition screencast +translation wayland webkit +X"
REQUIRED_USE="translation? ( recognition )"

CDEPEND="
	!net-im/telegram-desktop-bin
	app-arch/lz4:=
	dev-cpp/abseil-cpp:=
	dev-cpp/ada:=
	dev-cpp/cld3:=
	dev-cpp/toomanycooks
	dev-libs/glib:2
	dev-libs/libfido2:=
	dev-libs/openssl:=
	dev-libs/qr-code-generator:=
	dev-libs/xxhash
	>=dev-qt/qtbase-6.11:6=[dbus?,gui,network,opengl,ssl,wayland?,widgets]
	>=dev-qt/qtimageformats-6.11:6
	>=dev-qt/qtsvg-6.11:6
	>=gui-libs/tlottie-1.0.6:=
	kde-frameworks/kcoreaddons:6
	media-libs/libjpeg-turbo:=
	media-libs/openal
	media-libs/rnnoise:=
	>=media-libs/tg_owt-0_pre20241202:=[screencast=,X=]
	>=media-video/ffmpeg-6:=[opus,vpx,x264]
	net-libs/tdlib:=[tde2e]
	sys-apps/hwloc:=
	virtual/minizip:=
	!enchant? ( >=app-text/hunspell-1.7:= )
	enchant? ( app-text/enchant:= )
	pango? ( x11-libs/pango )
	webkit? ( wayland? (
		>=dev-qt/qtdeclarative-6.11:6
		>=dev-qt/qtwayland-6.11:6[compositor(+),qml]
	) )
"
RDEPEND="${CDEPEND}
	webkit? ( || ( net-libs/webkit-gtk:4.1 net-libs/webkit-gtk:6 ) )
"
DEPEND="${CDEPEND}
	>=dev-cpp/cppgir-2.0_p20240315
	dev-cpp/expected
	dev-cpp/expected-lite
	>=dev-cpp/ms-gsl-4.1.0
	dev-cpp/range-v3
	>=dev-libs/protobuf-21.12
	plugins? ( virtual/zlib:= )
"
BDEPEND="
	${PYTHON_DEPS}
	>=dev-build/cmake-3.16
	>=dev-cpp/cppgir-2.0_p20260226
	dev-qt/qtshadertools
	>=dev-util/gdbus-codegen-2.80.5-r1
	virtual/pkgconfig
	plugins? (
		app-arch/unzip
		app-arch/xz-utils
	)
	webkit? ( wayland? ( dev-util/wayland-scanner ) )
"
# NOTE: dev-cpp/expected-lite used indirectly by a dev-cpp/cppgir header file
# NOTE: sys-apps/hwloc is depended upon by dev-cpp/toomanycooks, but needs to
#       cause SLOT rebuilds here, as dev-cpp/toomanycooks is header-only

PATCHES=(
	"${FILESDIR}"/tdesktop-5.7.2-cstring.patch
	"${FILESDIR}"/tdesktop-5.8.3-cstdint.patch
	"${FILESDIR}"/tdesktop-5.14.3-system-cppgir.patch
)

pkg_pretend() {
	if [[ ${MERGE_TYPE} != binary ]]; then
		if has ccache ${FEATURES}; then
			ewarn "ccache does not work with ${PN} out of the box"
			ewarn "due to usage of precompiled headers"
			ewarn "check bug https://bugs.gentoo.org/715114 for more info"
			ewarn
		fi
	fi
}

src_unpack() {
	git-r3_src_unpack

	if use plugins; then
		cd "${WORKDIR}" || die
		unpack "wasmtime-v${WASMTIME_PV}-x86_64-linux-c-api.tar.xz"
		mkdir cpython-wasi || die
		cd cpython-wasi || die
		unpack "python-${CPYTHON_PV}-wasi_sdk-24.zip"
	fi
}

src_prepare() {
	# Happily fail if libraries aren't found, except in the in-tree ML
	# libraries, which rely on optional find_package() probing, and in the
	# standalone plugin host project.
	find -type f \( -name 'CMakeLists.txt' -o -name '*.cmake' \) \
		\! -path './cmake/external/qt/package.cmake' \
		\! -path './Telegram/plugins_host/*' \
		\! -path './Telegram/ThirdParty/CTranslate2/*' \
		\! -path './Telegram/ThirdParty/sentencepiece/*' \
		\! -path './Telegram/ThirdParty/whisper.cpp/*' \
		\! -path './Telegram/ThirdParty/tesseract/*' \
		\! -path './Telegram/ThirdParty/leptonica/*' \
		\! -path './Telegram/ThirdParty/fastText/*' \
		-print0 | xargs -0 sed -i \
		-e '/pkg_check_modules(/s/[^ ]*)/REQUIRED &/' \
		-e '/find_package(/s/)/ REQUIRED)/' \
		-e '/find_library(/s/)/ REQUIRED)/' \
		-e '/find_path(/s/)/ REQUIRED)/' || die
	# Make sure to check the excluded files for new
	# CMAKE_DISABLE_FIND_PACKAGE/CMAKE_REQUIRE_FIND_PACKAGE entries.

	# Some packages are found through pkg_check_modules, rather than find_package
	sed -e '/find_package(lz4 /d' -i cmake/external/lz4/CMakeLists.txt || die
	sed -e '/find_package(xxHash /d' -i cmake/external/xxhash/CMakeLists.txt || die
	sed -e '/find_package(minizip /d' -i cmake/external/minizip/CMakeLists.txt || die

	# CTranslate2 picks the ISA of its CPU kernels from the compiler's predefined
	# macros and builds one copy per ISA with explicit -mavx/-mavx2/-mavx512*
	# flags. With -march=<cpu> in CXXFLAGS every copy becomes the same ISA and
	# linking fails (undefined CpuIsa::GENERIC and CpuIsa::AVX symbols), so drop
	# the ISA selecting flags for CTranslate2 and sentencepiece only.
	grep -q 'function(freshgram_add_translate)' Telegram/cmake/lib_translate_local.cmake \
		|| die 'Stale CTranslate2 flags workaround, remove me'
	sed -e '/function(freshgram_add_translate)/a\        string(REGEX REPLACE "-m(arch|tune|cpu)=[^ ]+|-m(no-)?(avx[0-9a-z_-]*|fma|f16c|bmi2?|sse[0-9a-z._-]*|popcnt)" "" CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS}")' \
		-i Telegram/cmake/lib_translate_local.cmake || die

	# Keep only bundled libraries that have no suitable system package
	local keep=(
		cmark-gfm  # Patched, not maintained by upstream anymore
		libprisma  # Telegram-specific library, no stable releases
		tgcalls  # Telegram-specific library, no stable releases
		xdg-desktop-portal  # Only a few xml files are used with gdbus-codegen
		MicroTeX  # Telegram-specific fork, no stable releases
		# Built in-tree and statically by Telegram/cmake/lib_*.cmake
		CTranslate2
		sentencepiece
		fastText
		whisper.cpp
		leptonica
		tesseract
	)
	local x
	for x in Telegram/ThirdParty/*; do
		has "${x##*/}" "${keep[@]}" || rm -r "${x}" || die
	done

	# These libraries are used only for bundled ffmpeg, and don't need to be
	# available during build.
	: > cmake/external/openh264/CMakeLists.txt || die
	: > cmake/external/opus/CMakeLists.txt || die
	: > cmake/external/vpx/CMakeLists.txt || die

	# Control libdispatch dependency from here, as there's no
	# CMAKE_DISABLE_FIND_PACKAGE for find_library
	: > cmake/external/dispatch/CMakeLists.txt || die

	# Control QtDBus dependency from here, to avoid messing with QtGui.
	if ! use dbus; then
		sed -e '/find_package(Qt[^ ]* OPTIONAL_COMPONENTS/s/DBus *//' \
			-i cmake/external/qt/package.cmake || die
	fi

	# Control automagic dep only needed when USE="webkit wayland"
	if ! use webkit || ! use wayland; then
		sed -e 's/QT_CONFIG(wayland_compositor_quick)/0/' \
			-i Telegram/lib_webview/webview/platform/linux/webview_linux_compositor.h || die
	fi

	# Shut the CMake 4 QA checker up by removing unused CMakeLists files
	rm cmake/external/glib/cppgir/expected-lite/example/CMakeLists.txt || die
	rm cmake/external/glib/cppgir/expected-lite/test/CMakeLists.txt || die
	rm cmake/external/glib/cppgir/expected-lite/CMakeLists.txt || die

	# Patch around CMake 4 requirement in cmark-gfm
	# (this patch is only valid with -DCMARK_TESTS=OFF, which telegram sets)
	grep -q '^cmake_minimum_required(VERSION 3.0)$' \
		Telegram/ThirdParty/cmark-gfm/CMakeLists.txt \
		|| die 'Stale cmake patch, remove me'
	sed -e '/^cmake_minimum_required(/s/3.0/4.0/' \
		-i Telegram/ThirdParty/cmark-gfm/CMakeLists.txt || die

	cmake_src_prepare
}

# Builds the sandboxed plugin host and fgpl_tool, packs the plugin runtime
# bundle and signs its index with a throwaway key. The public half of that key
# is compiled into the app (FRESHGRAM_RUNTIME_KEY); the private half stays in
# ${WORKDIR} and is discarded, so only the runtime built here is trusted.
freshgram_build_runtime() {
	local wasmtime="${WORKDIR}/wasmtime-v${WASMTIME_PV}-x86_64-linux-c-api"
	local host_build="${WORKDIR}/plugins_host_build"
	local out="${WORKDIR}/plugins_runtime"
	local tool="${host_build}/fgpl_tool"

	local mycmakeargs=(
		-DFGPL_BUILD_TESTS=OFF
		-DFGPL_WASMTIME_DIR="${wasmtime}"
	)
	CMAKE_USE_DIR="${S}/Telegram/plugins_host" BUILD_DIR="${host_build}" \
		cmake_src_configure
	BUILD_DIR="${host_build}" cmake_build fgpl_tool fgpl_plugin_host

	mkdir -p "${out}/stage/python" "${out}/stage/sdk" || die
	cp "${WORKDIR}/cpython-wasi/python.wasm" "${out}/stage/python/" || die
	cp -r "${WORKDIR}/cpython-wasi/lib" "${out}/stage/python/lib" || die
	cp -r "${S}/Telegram/plugins_sdk/python/freshgram" "${out}/stage/sdk/freshgram" || die
	find "${out}/stage" -name __pycache__ -type d -prune -exec rm -r {} + || die
	find "${out}/stage" -name '*.pyc' -delete || die
	$(tc-getSTRIP) -o "${out}/stage/fgpl_plugin_host" "${host_build}/fgpl_plugin_host" || die
	chmod 755 "${out}/stage/fgpl_plugin_host" || die

	pushd "${out}" >/dev/null || die
	FRESHGRAM_RUNTIME_PUBKEY=$("${tool}" keygen runtime | sed -n 's/^public key: *//p')
	[[ -n ${FRESHGRAM_RUNTIME_PUBKEY} ]] || die "could not generate the runtime key"
	local packed
	packed=$("${tool}" pack-runtime stage runtime-linux-x86_64.zip) || die
	local entry=${packed#wrote runtime-linux-x86_64.zip: }
	printf '{"schema":1,"revision":%d,"minRevision":1,"host":1,"wasmtime":"%s","python":"%s","revoked":[],"bundles":{"linux-x86_64":{"post":1,%s}}}\n' \
		"${RUNTIME_REVISION}" "${WASMTIME_PV}" "${CPYTHON_PV}" "${entry}" \
		> runtime.unsigned.json || die
	"${tool}" sign-runtime runtime.unsigned.json runtime.key runtime.json || die
	popd >/dev/null || die
}

src_configure() {
	# Having user paths sneak into the build environment through the
	# XDG_DATA_DIRS variable causes all sorts of weirdness with cppgir:
	# - bug 909038: can't read from flatpak directories (fixed upstream)
	# - bug 920819: system-wide directories ignored when variable is set
	export XDG_DATA_DIRS="${ESYSROOT}/usr/share"

	# g-ir-scanner takes its compiler and preprocessor from the CC/CXX/CPP
	# environment variables; export the real toolchain commands.
	tc-export CC CXX CPP

	# Evil flag (See https://bugs.gentoo.org/919201)
	filter-flags -fno-delete-null-pointer-checks

	# The ABI of media-libs/tg_owt breaks if the -DNDEBUG flag doesn't keep
	# the same state across both projects.
	# See https://bugs.gentoo.org/866055
	append-cppflags -DNDEBUG

	local no_webkit_wayland=$(use webkit && use wayland && echo no || echo yes)
	local use_webkit_wayland=$(use webkit && use wayland && echo yes || echo no)
	local mycmakeargs=(
		-DQT_VERSION_MAJOR=6
		-DDESKTOP_APP_DISABLE_QT_PLUGINS=ON
		-DDESKTOP_APP_DISABLE_AUTOUPDATE=ON
		-DDESKTOP_APP_DISABLE_CRASH_REPORTS=ON

		## Render text via Pango instead of private Qt API
		-DDESKTOP_APP_USE_PANGO=$(usex pango)
		## Enables enchant and disables hunspell
		-DDESKTOP_APP_USE_ENCHANT=$(usex enchant)
		## Use system fonts instead of bundled ones
		-DDESKTOP_APP_USE_PACKAGED_FONTS=$(usex !fonts)

		## Local speech/text recognition (whisper.cpp, tesseract) and
		## translation (CTranslate2, sentencepiece, fastText), built in-tree
		-DFRESHGRAM_DISABLE_RECOGNITION=$(usex !recognition)
		-DFRESHGRAM_DISABLE_TRANSLATION=$(usex !translation)

		# Override new cmake.eclass defaults (https://bugs.gentoo.org/921939)
		# Upstream never tests this any other way
		-DCMAKE_DISABLE_PRECOMPILE_HEADERS=OFF

		# Control automagic dependencies on certain packages
		-DCMAKE_DISABLE_FIND_PACKAGE_Qt6Quick=${no_webkit_wayland}
		-DCMAKE_DISABLE_FIND_PACKAGE_Qt6QuickWidgets=${no_webkit_wayland}
		-DCMAKE_DISABLE_FIND_PACKAGE_Qt6WaylandCompositor=${no_webkit_wayland}

		-DCMAKE_REQUIRE_FIND_PACKAGE_Qt6DBus=$(usex dbus)
		-DCMAKE_REQUIRE_FIND_PACKAGE_Qt6Quick=${use_webkit_wayland}
		-DCMAKE_REQUIRE_FIND_PACKAGE_Qt6QuickWidgets=${use_webkit_wayland}
		-DCMAKE_REQUIRE_FIND_PACKAGE_Qt6WaylandCompositor=${use_webkit_wayland}
	)

	if [[ -n ${MY_TDESKTOP_API_ID} && -n ${MY_TDESKTOP_API_HASH} ]]; then
		einfo "Found custom API credentials"
		mycmakeargs+=(
			-DTDESKTOP_API_ID="${MY_TDESKTOP_API_ID}"
			-DTDESKTOP_API_HASH="${MY_TDESKTOP_API_HASH}"
		)
	else
		# https://github.com/telegramdesktop/tdesktop/blob/dev/snap/snapcraft.yaml
		# Building with snapcraft API credentials by default
		# Custom API credentials can be obtained here:
		# https://github.com/telegramdesktop/tdesktop/blob/dev/docs/api_credentials.md
		# You can set MY_TDESKTOP_API_ID and MY_TDESKTOP_API_HASH in
		# /etc/portage/env/net-im/freshgram-desktop
		mycmakeargs+=(
			-DTDESKTOP_API_ID="611335"
			-DTDESKTOP_API_HASH="d524b414d21f4d37f08684c1df41ac9c"
		)
	fi

	# Plugin runtime. Upstream injects its signing key from CI only and does
	# not publish it, so by default (USE=plugins) a runtime is built and signed
	# here and installed next to the app. Without USE=plugins, a key of the
	# upstream runtime channel can be given in MY_FRESHGRAM_RUNTIME_KEY
	# (/etc/portage/env/net-im/freshgram-desktop) to download it at runtime.
	if use plugins; then
		freshgram_build_runtime
		mycmakeargs+=(
			-DFRESHGRAM_RUNTIME_KEY="${FRESHGRAM_RUNTIME_PUBKEY}"
			-DFRESHGRAM_RUNTIME_DIR="${EPREFIX}/usr/share/${PN}/runtime"
		)
	elif [[ -n ${MY_FRESHGRAM_RUNTIME_KEY} ]]; then
		mycmakeargs+=( -DFRESHGRAM_RUNTIME_KEY="${MY_FRESHGRAM_RUNTIME_KEY}" )
	fi

	cmake_src_configure
}

src_compile() {
	# The cppgir program causes the gen/gio/_types.hpp file to be updated.
	# Run all cppgir targets upfront to avoid a slow relink in src_install().
	cmake_build $("${CMAKE_BINARY}" --build "${BUILD_DIR}" -t help | sed -n '/^[^/]*_cppgir:/s/:.*//p')
	cmake_build
	cmake_build  # Just in case, should say "no work to do"
}

src_install() {
	cmake_src_install

	if use plugins; then
		insinto "/usr/share/${PN}/runtime"
		doins "${WORKDIR}/plugins_runtime/runtime.json"
		doins "${WORKDIR}/plugins_runtime/runtime-linux-x86_64.zip"
	fi
}

pkg_postinst() {
	xdg_pkg_postinst
	if ! use X && ! use screencast; then
		ewarn "both the 'X' and 'screencast' USE flags are disabled, screen sharing won't work!"
		ewarn
	fi
	if use recognition; then
		ewarn "USE=recognition builds whisper.cpp with AVX2/FMA/BMI2 forced on;"
		ewarn "an AVX2-capable CPU is required."
		ewarn
	fi
	optfeature_header
	optfeature "AVIF, HEIF and JpegXL image support" kde-frameworks/kimageformats:6[avif,heif,jpegxl]
}
