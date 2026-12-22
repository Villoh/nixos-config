# Packages that are not in nixpkgs (or run ahead of it). Every one carries
# `passthru.updateScript`, so `nix-update --flake <name>` bumps version and hashes,
# except hyprgrass and hyprglass (tags that track the Hyprland version).
# Exposed as `packages.<system>.*` and, through `overlays.default`, as `pkgs.<name>`.
pkgs:
rec {
  flectar-mail = pkgs.callPackage ./communication/flectar-mail/package.nix { };
  # Mail clients on trial: not installed by any module, try with `nix run .#<name>`.
  nimbra = pkgs.callPackage ./communication/nimbra/package.nix { };
  penguin-mail = pkgs.callPackage ./communication/penguin-mail/package.nix { };
  mailcraft = pkgs.callPackage ./communication/mailcraft/package.nix { };
  tunnel-agent = pkgs.callPackage ./development/tunnel-agent/package.nix { };
  # Linux desktop control MCP server for agents (pi, opencode): not in nixpkgs, static prebuilt.
  computer-use-linux = pkgs.callPackage ./development/computer-use-linux/package.nix { };
  google-sans-flex = pkgs.callPackage ./desktop/google-sans-flex/package.nix { };
  # Helium browser: not in nixpkgs, prebuilt .deb. Replaces the oxcl/nix-flake-helium-browser input.
  helium = pkgs.callPackage ./helium/package.nix { };
  # Shadows nixpkgs' aube on purpose: nixpkgs runs behind upstream.
  # PENDING: cache. Source build, swapped for the prebuilt release (aube-bin) meanwhile.
  # aube = pkgs.callPackage ./development/aube/package.nix { };
  aube-bin = pkgs.callPackage ./development/aube/bin.nix { };
  # Music player under evaluation: prebuilt release, upstream ships no flake.
  meiro = pkgs.callPackage ./media/meiro/package.nix { };
  # Keyboard sound simulator: not in nixpkgs, prebuilt .deb (needs the `input` group).
  mechvibes = pkgs.callPackage ./media/mechvibes/package.nix { };
  # Gamepad polling/latency testers: not in nixpkgs. The fork needs freesimpleguiqt for its GUI.
  gamepadla = pkgs.callPackage ./gaming/gamepadla/package.nix { };
  gamepadla-plus = pkgs.callPackage ./gaming/gamepadla/plus.nix { };
  # Shadows nixpkgs' parabolic on purpose: nixpkgs ships the old C++ release, upstream is C# now.
  parabolic = pkgs.callPackage ./media/parabolic/parabolic.nix { };
  # Shadows nixpkgs' varia on purpose: nixpkgs runs behind upstream.
  aria2-next = pkgs.callPackage ./media/aria2-next/package.nix { };
  varia = pkgs.callPackage ./media/varia/package.nix { inherit aria2-next; };
  # Tauri frontend for yt-dlp (imsyy): prebuilt .deb, yt-dlp and Deno taken from nixpkgs.
  yt-dlp-gui = pkgs.callPackage ./media/yt-dlp-gui/yt-dlp-gui.nix { };
  # PS5 companion app (Tauri): prebuilt .deb. Needs a jailbroken PS5.
  ps5upload = pkgs.callPackage ./gaming/ps5upload/package.nix { };
  # PS5 save downloader/uploader (Electron + Python backend): prebuilt .deb.
  garlic-transfer = pkgs.callPackage ./gaming/garlic-transfer/package.nix { };
  # MinGW gcc for Rust's x86_64-pc-windows-gnu target; not a runnable app.
  mingw-w64-rust = pkgs.callPackage ./development/mingw-w64-rust/package.nix { };
  # Agent harness for learning (Electron): not in nixpkgs, prebuilt .deb.
  learnharness = pkgs.callPackage ./desktop/learnharness/package.nix { };
  # DeepTutor desktop app: prebuilt .deb. Unpacks its own Python/Node runtime on first launch (needs nix-ld).
  deeptutor = pkgs.callPackage ./desktop/deeptutor/package.nix { };
  # Sunbird (Discord Phoenix client mod) plus the official Discord Phoenix, in an FHS env.
  sunbird = pkgs.callPackage ./desktop/sunbird/package.nix { };
  # Touchscreen gestures plugin, built against the Hyprland of this nixpkgs.
  hyprgrass = pkgs.callPackage ./desktop/hyprgrass/package.nix { };
  # Liquid Glass plugin, built against the Hyprland of this nixpkgs.
  hyprglass = pkgs.callPackage ./desktop/hyprglass/package.nix { };
  # Prebuilt upstream Linux releases (`-bin`) of apps whose source builds compile locally, no
  # binary cache yet. TEMPORARY: see docs/maintenance/updates.md, "Prebuilt releases".
  arca-bin = pkgs.callPackage ./desktop/arca/package.nix { };
  hex-bin = pkgs.callPackage ./desktop/hex/package.nix { };
  strata-bin = pkgs.callPackage ./desktop/strata/package.nix { };
  codewhale-bin = pkgs.callPackage ./development/codewhale/package.nix { };
  sheprd-bin = pkgs.callPackage ./development/sheprd/package.nix { };
  workmux-bin = pkgs.callPackage ./development/workmux/package.nix { };
  # Aeri (YouTube Music client): upstream's flake has no cache. Repo and binary are still ytm-rs.
  aeri-bin = pkgs.callPackage ./media/aeri/package.nix { };
  yapfast-bin = pkgs.callPackage ./communication/yapfast/package.nix { };
  # Stencil's Tern terminal: no source build here (needs a pinned nightly), so plain prebuilt.
  # `-bin` also keeps it apart from nixpkgs' unrelated `tern`.
  tern-bin = pkgs.callPackage ./development/tern/package.nix { };
}
