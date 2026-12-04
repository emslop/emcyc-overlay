# emcyc-overlay

Electromagnetic overlay with AI slop ebuilds. Packages with `~amd64` keyword on the branch `main` are tested and working.

## Adding the repository

### eselect

```sh
eselect repository add emcyc-overlay git https://github.com/emslop/emcyc-overlay.git
```

### repos.conf

Create `/etc/portage/repos.conf/emcyc-overlay.conf`:

```ini
[emcyc-overlay]
location = /var/db/repos/emcyc-overlay
sync-type = git
sync-uri = https://github.com/emslop/emcyc-overlay.git
sync-branch = main
```

## Syncing the repository

```sh
emerge --sync emcyc
```

## Notices

Package-specific caveats, known issues and unusual build requirements. Add a subsection per package.

### net-im/freshgram-desktop

**`translation` and `recognition` crash at runtime with clang and ThinLTO.** Builds with `USE="translation recognition"` compiled by clang with ThinLTO crash at runtime. The cause has not been investigated. Building with both flags disabled works:

```sh
echo "net-im/freshgram-desktop -translation -recognition" >> /etc/portage/package.use/freshgram-desktop
```

**Network access is required while fetching sources.** Upstream does not ship a source tarball with its submodules, so the ebuild fetches the release commit with `git-r3`. This is tracked upstream in [Snowy-Fluffy/freshGram#55](https://github.com/Snowy-Fluffy/freshGram/issues/55).
