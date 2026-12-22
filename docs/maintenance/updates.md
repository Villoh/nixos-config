# Update system and applications

Packages declared in NixOS or Home Manager change when you update the flake
inputs and rebuild the configuration. Do not bump versions by hand: `nixup` does it.

Updates go through [nixup](https://github.com/Villoh/nixup), itself a flake input
installed system-wide (`modules/nixos/core/nix.nix`). It covers four sources: flake
inputs, the packages in `packages/`, Flatpak and `nix profile`.

## See what is pending

```bash
nixup check            # everything outdated, one table
nixup check --all      # up-to-date rows too
nixup check nixpkgs    # one name
nixup check --review   # add the upstream changes of each outdated row
nixup list             # everything it watches, offline
nixup search <name>    # nixpkgs, own packages, inputs and Flatpak
```

Rows marked `major` are likely breaking jumps: read the upstream notes first. A weekly
GitHub issue (`.github/workflows/updates.yml`) lists the same table and opens a new
issue only when a name appears that was not pending before.

## Update

```bash
nixup update                        # everything, asking before each step
nixup update nixpkgs home-manager   # only these names
nixup update --test                 # then nh os test on the host
```

For each input that moved, `update` shows the upstream commits and release notes, asks,
and writes `flake.lock`. For each package it shows the same review, asks, runs nix-update
pinned to that version and builds the package; a failed build restores its files.
nixup never commits.

- `--build` also builds the host in a scratch copy before writing `flake.lock`, with nh's
  diff of what changes. `--test`, `--switch` and `--boot` imply it, then run `nh os
  <verb>`. Without them, a `flake.lock` that does not build is only found at `nh os test`.
- `--source input,package` leaves Flatpak and `nix profile` alone (both install on yes).
- `--report <file>` appends the review as Markdown.
- `-H <host>` picks the host to build and activate (default: every `nixosConfiguration`;
  today only `desktop` exists).
- `--allow-dirty` updates over uncommitted changes in `flake.nix` or a package; `-y`
  applies without asking (CI).

Then validate and activate with [nh](nh.md), unless `--test` already did:

```bash
nix flake check
nh os test . -H desktop
```

Verify graphical session, network, audio, Bluetooth, and Wayland portals. Only
after testing the result, apply it as the default generation. When the kernel or the
NVIDIA driver changes, use `boot` and reboot instead of `switch`: a running system would
keep the old module next to the new libraries.

```bash
nh os switch . -H desktop   # or: nh os boot . -H desktop && reboot
```

Do not use `switch` to skip validation or testing. Review the diff before
applying changes; do not discard local changes that are not yours.

## Flake inputs

Inputs that publish releases are pinned to their tag in `flake.nix`
(`github:owner/repo/v1.2.1`): `nixup check` shows their version, and `nixup update <name>`
moves the tag and asks first when the jump is likely breaking. The rest follow a
branch, and the table shows the locked commit and its age.

- `goopdl`, `handy`, `holded-tt`, `masamune`, `nixup`, `omarchy`, `omarchy-dms`, `sonora`,
  `strata`, `ytm-player`, `dms` and `lanzaboote` are tags.
- `dms` provides only Dux Shell's HM module; the shell is nixpkgs' `dux-shell`. Its
  `# nixup: follows nixpkgs#dux-shell` marker makes nixup move the tag to nixpkgs'
  version (after `nixup update nixpkgs`), and show a newer upstream tag only as `info`.
- `acid-boot` is a public mirror (`github:Villoh/nix-acid-boot`) of the deleted upstream,
  carrying the eGPU relayout fix, so hosts use its module as is. It follows the default
  branch: update it with `nix flake update acid-boot`.
- `himalaya-tui` keeps its own nixpkgs (nixos-25.11), the one upstream tests: with unstable's
  `cargoSetupHook` its `-sys` crates need libraries its derivation does not list.
- Noctalia's plugin inputs are trusted Luau code: review their diff before updating them.

## Own packages (`packages/`)

Packages that are not in nixpkgs (or run ahead of it) live in `packages/<category>/<name>/package.nix`, with the same categories as `modules/home`
(`communication`, `desktop`, `development`, `gaming`, `media`, `terminals`).
The flake exposes them as `packages.<system>.*` and, through `overlays.default`, as
`pkgs.<name>`. `nix flake update` does not touch them: their version is written in the
file, and `passthru.updateScript` says how nix-update finds the next one. nixup reads
those flags, so `nixup update <name>` follows the same rules:

- `--use-github-releases`: published releases instead of tags (google-sans-flex).
- `--version=unstable`: prereleases count (flectar-mail, yapfast-bin).
- `--version-regex`: one tag series out of several (meiro's `desktop-v*`).
- `passthru.nixup.versionUrl`: a URL that serves the latest version, for a project whose
  GitHub tags mix release channels (none here now; brave-origin used it while it was out
  of nixpkgs).
- `passthru.nixup.pinned`: kept where it is on purpose (hyprgrass, whose
  tag `hl-<version>` must match Hyprland: bump `rev`, `tag` and the hash by hand when a
  Hyprland update fails to load the plugin).

A matching hash does not prove the new version runs: build it and try it before `switch`.

## Temporary nixpkgs workarounds

One: `filen-desktop` is built against `electron_43` (`modules/home/cloud/packages.nix`)
because nixpkgs' default Electron removed an API it calls at load. Drop the override when
upstream fixes it. When nixpkgs breaks a package you use, override it where it is used, with
a `PENDING` comment naming the nixpkgs fix, and remove it once that fix reaches
nixos-unstable (the channel moves only after Hydra builds the commit). An overridden
package is never in cache.nixos.org, so it compiles here: prefer an override that applies
only while the package still lacks the fix and warns once it is there, as was done for
rustdesk-flutter when `cargoSetupHook` started forcing Rust `-sys` crates onto system
libraries (nixpkgs 44cddf9, 2026-10-12).

## Prebuilt releases (`-bin` packages, temporary)

`aeri`, `arca`, `aube`, `hex`, `sheprd`, `strata`, `workmux` and `yapfast` (they live in `packages/<category>/` with the rest) are upstream's prebuilt Linux releases, named `<name>-bin`, because their source builds
compile locally (no binary cache yet). They are bumped like the packages above, with
`nixup update workmux-bin`.

Each module line that uses one carries a `PENDING: cache` comment next to the original
source-built line, and the matching flake input is commented out in `flake.nix` with the same
note, so it is not in `flake.lock`. To go back to a source build, uncomment both. `aube` also has a source package (`packages/development/aube`,
copied from nixpkgs, which runs behind upstream), commented out in
`packages/default.nix` until then (its prebuilt is `packages/development/aube/bin.nix`). `hex` is swapped in the overlay, so `pkgs.hex`
keeps working; the modules use the other `-bin` packages by their own name.
Once a binary cache serves the source builds, revert those lines and delete the `-bin` packages.

`strata-bin` has no RAR support (the official release omits UnRAR) and is built for Arch: it
finds ffmpeg, ffmpegthumbnailer, imagemagick, bubblewrap and the other helpers only in system
directories, so they are in `environment.systemPackages`. Its update marker (`install-source.toml`)
is installed by the package, and the in-app updater and runtime integrations are compile-time
switches that stay on. Reverting to the source build means restoring the `callPackage` lines in
`modules/home/desktop/packages.nix` and `modules/nixos/desktop/portals.nix` and removing the
helpers.

`handy` is not in this folder: its upstream flake now has a Cachix cache
(`handy-computer.cachix.org`, trusted in `modules/nixos/core/nix.nix`), so it is a flake input
again, without `nixpkgs.follows` (the cache only matches the nixpkgs its own `flake.lock` pins).

Kopuz was a flake input (GPUI, following `master`, cache at `kopuz.cachix.org`) until
2026-12-22. It was removed because it is not used: the cache only holds some commits and the
locked one was missing, so it compiled on an empty store. To bring it back, check the new head's
output in `kopuz.cachix.org` first. Meiro was also dropped from the home packages, but
`packages/media/meiro` is kept.

`yapfast-bin` is the nightly Arch package (upstream publishes only pre-releases, tagged
`v0.6.0-nightly.YYYYMMDD.N`), used as an archive, so it needs `--version=unstable`. Its global
shortcuts register as `io.github.yapfast.Yapfast:keybind-<id>`, one per row of Settings >
Keybinds; keep the rows, their ids would change.

`sunbird` (packages/desktop/sunbird) is Discord Phoenix, Discord's native client, plus the
Sunbird mod, in an FHS env. Its one version is Sunbird's release: the Discord build is read from
`web/discord.json` at that tag (the build the loader is tested with), and only the loader keeps
a hash of its own (`--subpackage loader`). `nixup update sunbird` moves all of it. Do not move
Discord ahead of Sunbird: the loader finds its hooks by scanning the binary. Phoenix builds
expire after 14 days; Sunbird's loader turns that off (`patch_build_expiry` in
`~/.local/share/discord-phoenix/sunbird/launcher.conf`), the banner still shows. Leave its
"Start on login" and "Auto-update" off: both need the launcher script of the upstream
installer, which this package replaces. Login start is `autostart/sunbird.desktop` in
`modules/home/desktop/autostart.nix`.

## Package formats: flake, binary or Flatpak

An app outside nixpkgs reaches the system in one of three ways:

- **Flake (source)**: a flake input or `packages/<category>/<name>/package.nix` that builds from source.
  Pinned by `flake.lock`, patchable, but it compiles here unless a binary cache serves it.
  The flake can also expose a prebuilt output (Sonora's `sonora-bin`).
- **Binary**: upstream's release repackaged under `packages/` (see above). Nothing compiles;
  `nixup update` bumps version and hash.
- **Flatpak**: declared in `services.flatpak.packages` (nix-flatpak). Nothing compiles and
  nothing enters the Nix store or a Nix cache, it installs at activation and updates with
  `flatpak update`. It is as opaque as a binary: no overrides or patches, plus a sandbox.

Legend: yes = available, no = not available, `?` = not checked. "Current" is what the
configuration installs today. Release availability was checked on 2026-11-08.

| Package | Flake (source) | Binary | Flatpak | Current |
|---|---|---|---|---|
| workmux | yes (364 crates) | yes (tar.gz) | no | Binary |
| zapfast | yes (864 crates), and nixpkgs (cached) | yes (tar.gz) | yes (release bundle, app ID not checked) | nixpkgs |
| arca | yes (477 crates) | yes (tar.gz) | no | Binary |
| sheprd | yes (1,177 crates) | yes (tar.gz) | no | Binary |
| hex | yes (767 crates) | yes (.deb) | no | Binary |
| handy | yes (own flake, handy-computer.cachix.org) | yes (.deb) | no | Flake (cached) |
| wealthfolio | nixpkgs (cached, one patch behind upstream) | yes (.deb) | no | nixpkgs |
| aube | nixpkgs (1.32, behind), and `packages/development/aube` (2.10, builds with 4 sandbox tests skipped) | yes (static musl tar.gz) | no | Binary |
| kopuz | yes (about 2,200 derivations) | nightly only (GPUI, same commit as the lock); the stable release is the legacy WebKit app | Flathub 0.67.1 is the legacy Dioxus app (`dx build`), not GPUI | Flake (cached, master); removed 2026-12-22, not used |
| sonora | yes (`sonora-src`) | yes, `sonora-bin` in the same flake | yes (official repo) | Flake, binary output |
| meiro | no (Bazel) | yes (minimal tarball, `packages/media/meiro`; ffmpeg, yt-dlp and Node from nixpkgs) | yes (release bundle; sign-in needs `--talk-name=org.freedesktop.Flatpak`) | Binary; no longer installed, package kept |
| strata | yes (442 crates, `rarSupport = true`) | yes (tar.gz), but the official release omits non-free UnRAR and embeds no Nix store paths | no | Binary (no RAR); its helpers are in `environment.systemPackages` |
| dux-calendar | nixpkgs module (`programs.dux-calendar`) | yes (`dcal`) | no | nixpkgs |
| himalaya-tui | yes (482 crates) | no | no | Flake |
| nixup | yes (own flake) | no | no | Flake |
| yapfast | yes (about 10 min measured) | yes (pkg.tar.zst, nightly) | no | Binary |
| flectar-mail | no (no flake found, not in nixpkgs) | yes (`.deb` 33 MiB with a native binary and `libpdfium`, AppImage, `.rpm`), `packages/communication/flectar-mail` | yes (release bundle), but alpha.7's has no clipboard on Wayland (flectar/mail#108, fixed on main, not released) | Binary (`.deb`), until upstream ships a flake |
| nimbra | no (GPUI plus WPE WebKit, not tried) | yes (tarball with its own WPE WebKit, `.deb`, `.rpm`, AppImage), `packages/communication/nimbra` | no | Binary (tarball), on trial; its self-updater cannot write to the store |
| penguin-mail | yes (579 crates, about 5 min; upstream's `packaging/nix`, `packaging-nix` feature) | yes (tarball, `.deb`, `.rpm`, AppImage, Flatpak), but the Nix build has no self-update | yes (own repository, not Flathub) | Source via `packages/communication/penguin-mail`, on trial; bump `tag` and hash by hand |
| rustdesk | nixpkgs `rustdesk` is the legacy Sciter UI; `rustdesk-flutter` is the current UI | yes (`.deb`, AppImage) | yes (Flathub) | nixpkgs `rustdesk-flutter` |
| cherry-studio | nixpkgs 2.2.3 (Electron 45, cached) | ? | yes (Flathub), but its sandbox hides /dev/input and the Hyprland socket the Selection Assistant needs | nixpkgs, wrapped for XWayland |

"Crates" is the size of the project's `Cargo.lock`, a rough proxy for compile cost. Only
kopuz (2,184 derivations) was measured.

Rule of thumb: flake when compiling is cheap or the app needs patches or options; binary
when the flake is expensive and the app needs no deep host integration; Flatpak only with an
official repo, no host integration and no wish to pin it from the flake.

### Other third-party apps (current format only, alternatives not checked)

| Package | Current format | Source |
|---|---|---|
| ytm-player | Flake | `ytm-player` input |
| Aeri (ytm-rs) | Binary, upstream release (its flake has no cache) | `packages/media/aeri` (`nix-update --flake aeri-bin`) |
| zen-browser | Flake, upstream tarball repackaged (Home Manager module) | `zen-browser` input (`modules/home/desktop/zen.nix`) |
| helium | Binary, upstream `.deb` repackaged | `packages/helium` (`nix-update --flake helium`) |
| claude-desktop | Flake, official `.deb` repackaged | `llm-agents` input |
| t3code-desktop | Flake | `llm-agents` input |
| codex-desktop | Flake (Home Manager module) | `codex-desktop-linux` input |
| holded-tt, goopdl, masamune | Flake, own tools | `holded-tt`, `goopdl`, `masamune` inputs |
| omarchy-dms | Flake, own tool | `omarchy-dms` input |
| waydroid-nvidia | Flake, community packaging | `waydroid-nvidia-nix` input |
| lanzaboote | Flake (NixOS module) | `lanzaboote` input |
| tunnel-agent | Binary, AppImage | `packages/development/tunnel-agent` |
| herdr-app, herdr-core | `llm-agents` input | `modules/home/terminals/packages.nix` |
| filen-desktop | nixpkgs | `modules/home/cloud/packages.nix` |

## Manual Nix profiles

`nix profile` installs packages outside NixOS and Home Manager. Use it only for
apps that are deliberately not declared in this repository. First see what
profiles contain:

```bash
nix profile list
```

Preview the upgrade of the current profile's packages before running it:

```bash
nix profile upgrade --all --dry-run
nix profile upgrade --all
```

Install manually only if declaring it is not appropriate:

```bash
nix profile install nixpkgs#hello
```

If `nix profile list` shows no entries, no apps were installed through that
profile. Upgrading the profile does not update the system configuration. `nixup update`
covers it too, as its last step.

## Flatpak

Flatpak is updated separately from the flake, with `nixup update --source flatpak` (it
shows what would change and prints how to roll each ref back) or directly:

```bash
flatpak update
```

See [Cleanup](cleanup.md) to remove unused Flatpak runtimes.
