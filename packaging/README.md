# Packaging

- `deps.json`: what myelin needs (README "Dependencies") and the packages' description, source URLs
  and the fonts release they bundle. `../VERSION`: the version.
- `deps.py`: writes the shell's start-up check list and README's Dependencies from the table
  (`nix run .#update-deps`).
- `distro.py`: writes the AUR and Debian packages' generated parts from the table, `VERSION` and
  `release.sha256` (the release tarball's checksum, written by `--sha256`); `nix run
  .#update-packaging` runs it and then `makepkg --printsrcinfo` for each `.SRCINFO`. Arguments pass
  through (`nix run .#update-packaging -- --sha256 <hex>`).
- `aur/myelin/`, `aur/myelin-git/`: the AUR packages. The block between the marker lines is
  generated; `pkgrel` and the functions below it are not.
- `obs/`: the Debian package for the Open Build Service, built with the build service's
  debtransform from the release tarball that `_service` downloads. Generated: `myelin.dsc`,
  `_service`, `debian/control` and `debian/copyright`, `debian/rules` between its marker lines, a
  new `debian/changelog` entry when `VERSION` changes.

The flake checks `packaging-current`, `aur-srcinfo-current`, `aur-shellcheck` and `debian-lint`
fail when a generated file is stale or a file doesn't parse.

Don't build the AUR packages in this folder: makepkg writes into it (and `pkgver()` rewrites
`myelin-git`'s `pkgver`). Build in a copy, e.g. the AUR clone.

`myelin-git`'s version is `<tag>.r<commits since>.g<hash>` from the newest `v*` tag; before the
first tag it is `0.r<commits>.g<hash>`, below every tagged version, so the first tag is an upgrade.

## A release

1. Write the new version to `VERSION`, set `pkgrel=1` in `aur/myelin/PKGBUILD`, run
   `nix run .#update-packaging` (a new `debian/changelog` entry; the release checksum is a
   placeholder until step 3) and commit.
2. Tag the commit `v<version>` and push the tag to the public repository (`package.homepage` in
   `deps.json`).
3. Download the release tarball (`package.tarball` in `deps.json`, e.g.
   `<homepage>/archive/v<version>.tar.gz`), run
   `nix run .#update-packaging -- --sha256 $(sha256sum < myelin-<version>.tar.gz | cut -d' ' -f1)`
   and commit.
4. AUR: copy `aur/myelin/PKGBUILD` and `.SRCINFO` into the clone of
   `ssh://aur@aur.archlinux.org/myelin.git`, commit and push. `myelin-git` needs a push only when
   its PKGBUILD changes.
5. Open Build Service: in the package's `osc` checkout, put `obs/_service`, `obs/myelin.dsc` and
   `debian.tar.gz` (`tar -C packaging/obs -czf debian.tar.gz debian`), then `osc addremove` and
   `osc commit`. The service downloads the release and the fonts on the server.

A fix of the packaging alone: raise `pkgrel` (AUR) or the Debian revision of `debian/changelog`'s
top entry (`<version>-2`), then `nix run .#update-packaging`.

## Open Build Service project

- Repositories: Debian and Ubuntu releases whose Quickshell is recent enough (README
  "Dependencies"); today Debian Testing and Unstable.
- The project config needs `Preinstall: tar` for Debian Testing and Unstable (debtransform runs
  tar in the build root).
