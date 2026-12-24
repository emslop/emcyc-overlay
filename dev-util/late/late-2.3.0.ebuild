# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit optfeature

DESCRIPTION="Opinionated AI coding agent with enforced subagent context isolation"
HOMEPAGE="https://github.com/mlhher/late-cli"
SRC_URI="https://github.com/mlhher/late-cli/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz"
S="${WORKDIR}/late-cli-${PV}"

# Business Source License 1.1 (BUSL-1.1), converts to GPL-2+ on 2030-02-21.
# The license list of bundled Go modules is approximate and should be audited.
LICENSE="BUSL-1.1 Apache-2.0 BSD BSD-2 ISC MIT"
SLOT="0"
KEYWORDS="~amd64"

# Go modules are downloaded at unpack time from go.sum.
RESTRICT="network-sandbox mirror test"

RDEPEND="app-shells/bash"
BDEPEND=">=dev-lang/go-1.27.5"

QA_FLAGS_IGNORED="usr/bin/late"

src_unpack() {
	default

	export GOPATH="${WORKDIR}/go"
	export GOMODCACHE="${GOPATH}/pkg/mod"

	cd "${S}" || die
	einfo "Fetching Go modules"
	go mod download || die "go mod download failed"
}

src_compile() {
	export GOPATH="${WORKDIR}/go"
	export GOMODCACHE="${GOPATH}/pkg/mod"
	export CGO_ENABLED=0

	go build -mod=readonly -trimpath \
		-ldflags "-X late/internal/common.Version=${PV}" \
		-o bin/late ./cmd/late || die "go build failed"
}

src_install() {
	dobin bin/late
	dobin late-podman

	dodoc README.md
}

pkg_postinst() {
	optfeature "rootless sandboxed runs with late-podman" app-containers/podman
}
