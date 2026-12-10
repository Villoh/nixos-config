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
  flectar-mail = pkgs.callPackage ./flectar-mail/package.nix { };
  mailcraft = pkgs.callPackage ./mailcraft/package.nix { };
  tunnel-agent = pkgs.callPackage ./tunnel-agent/package.nix { };
  google-sans-flex = pkgs.callPackage ./google-sans-flex/package.nix { };
  # Herdr App under evaluation: a prebuilt release, so nothing is compiled.
  herdr-core = pkgs.callPackage ./herdr-core/package.nix { };
  herdr-app = pkgs.callPackage ./herdr-app/package.nix { inherit herdr-core; };
  herdr-agent-icons = pkgs.callPackage ./herdr-agent-icons/package.nix { };
  # Shadows nixpkgs' aube on purpose: nixpkgs runs behind upstream.
  # PENDING: cache. Source build, swapped for the prebuilt release (aube-bin) meanwhile.
  # aube = pkgs.callPackage ./aube/package.nix { };
  # Music player under evaluation: prebuilt release, upstream ships no flake.
  meiro = pkgs.callPackage ./meiro/package.nix { };
  # Keyboard sound simulator: not in nixpkgs, prebuilt .deb (needs the `input` group).
  mechvibes = pkgs.callPackage ./mechvibes/package.nix { };
  # Gamepad polling/latency testers: not in nixpkgs. The fork needs freesimpleguiqt for its GUI.
  gamepadla = pkgs.callPackage ./gamepadla/package.nix { };
  gamepadla-plus = pkgs.callPackage ./gamepadla/plus.nix { };
  # Shadows nixpkgs' parabolic on purpose: nixpkgs ships the old C++ release, upstream is C# now.
  parabolic = pkgs.callPackage ./parabolic/parabolic.nix { };
  # Tauri frontend for yt-dlp (imsyy): prebuilt .deb, yt-dlp and Deno taken from nixpkgs.
  yt-dlp-gui = pkgs.callPackage ./yt-dlp-gui/yt-dlp-gui.nix { };
  # PS5 companion app (Tauri): prebuilt .deb. Needs a jailbroken PS5.
  ps5upload = pkgs.callPackage ./ps5/ps5upload/package.nix { };
  # PS5 save downloader/uploader (Electron + Python backend): prebuilt .deb.
  garlic-transfer = pkgs.callPackage ./ps5/garlic-transfer/package.nix { };
  # Local server for Payload Manager sources (it only takes a URL). A script, so no updateScript.
  ps5serve = pkgs.callPackage ./ps5/payload-serve/package.nix { };
  # Agent harness for learning (Electron): not in nixpkgs, prebuilt .deb.
  learnharness = pkgs.callPackage ./learnharness/package.nix { };
  # DeepTutor desktop app: prebuilt .deb. Unpacks its own Python/Node runtime on first launch (needs nix-ld).
  deeptutor = pkgs.callPackage ./deeptutor/package.nix { };
  # Touchscreen gestures plugin, built against the Hyprland of this nixpkgs.
  hyprgrass = pkgs.callPackage ./hyprgrass/package.nix { };
  # Liquid Glass plugin, built against the Hyprland of this nixpkgs.
  hyprglass = pkgs.callPackage ./hyprglass/package.nix { };
}
// prebuilt
