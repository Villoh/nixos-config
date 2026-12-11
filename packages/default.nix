# Packages that are not in nixpkgs (or run ahead of it). Every one carries
# `passthru.updateScript`, so `nix-update --flake <name>` bumps version and hashes,
# except herdr-agent-icons (a single font file pinned to a commit), and hyprgrass and
# hyprglass (tags that track the Hyprland version).
# Exposed as `packages.<system>.*` and, through `overlays.default`, as `pkgs.<name>`.
pkgs:
let
  # TEMPORARY prebuilt releases, see prebuilt/default.nix.
  prebuilt = import ./prebuilt pkgs;
in
rec {
  flectar-mail = pkgs.callPackage ./communication/flectar-mail/package.nix { };
  mailcraft = pkgs.callPackage ./communication/mailcraft/package.nix { };
  tunnel-agent = pkgs.callPackage ./development/tunnel-agent/package.nix { };
  google-sans-flex = pkgs.callPackage ./desktop/google-sans-flex/package.nix { };
  # Herdr App under evaluation: a prebuilt release, so nothing is compiled.
  herdr-core = pkgs.callPackage ./terminals/herdr-core/package.nix { };
  herdr-app = pkgs.callPackage ./terminals/herdr-app/package.nix { inherit herdr-core; };
  herdr-agent-icons = pkgs.callPackage ./terminals/herdr-agent-icons/package.nix { };
  # Shadows nixpkgs' aube on purpose: nixpkgs runs behind upstream.
  # PENDING: cache. Source build, swapped for the prebuilt release (aube-bin) meanwhile.
  # aube = pkgs.callPackage ./development/aube/package.nix { };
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
  # Launchers for the community GTA VI PC ports (you bring your own game copy).
  # ViceLauncher: GTK 4 + Python, plain source tarball.
  # Americas Launcher (Linux build): Avalonia/.NET, prebuilt single-file release.
  vicelauncher = pkgs.callPackage ./gaming/vicelauncher/package.nix { };
  americas-launcher = pkgs.callPackage ./gaming/americas-launcher/package.nix { };
  # MinGW gcc for ViceLauncher's source builds (Rust x86_64-pc-windows-gnu); not a runnable app.
  mingw-w64-rust = pkgs.callPackage ./development/mingw-w64-rust/package.nix { };
  # Agent harness for learning (Electron): not in nixpkgs, prebuilt .deb.
  learnharness = pkgs.callPackage ./desktop/learnharness/package.nix { };
  # DeepTutor desktop app: prebuilt .deb. Unpacks its own Python/Node runtime on first launch (needs nix-ld).
  deeptutor = pkgs.callPackage ./desktop/deeptutor/package.nix { };
  # Touchscreen gestures plugin, built against the Hyprland of this nixpkgs.
  hyprgrass = pkgs.callPackage ./desktop/hyprgrass/package.nix { };
  # Liquid Glass plugin, built against the Hyprland of this nixpkgs.
  hyprglass = pkgs.callPackage ./desktop/hyprglass/package.nix { };
}
// prebuilt
