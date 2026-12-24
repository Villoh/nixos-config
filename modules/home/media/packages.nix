{ inputs, pkgs, ... }:

let
  # affinity-nix's own pinned nixpkgs, unfree allowed: same derivations as cache.forall.systems.
  affinity =
    (import inputs.affinity-nix.inputs.nixpkgs {
      system = pkgs.stdenv.hostPlatform.system;
      config.allowUnfree = true;
      overlays = [ inputs.affinity-nix.overlays.default ];
    }).affinity-v3;
in
{
  # JDownloader is not in nixpkgs. It is the one with a VikingFile extractor (Varia, KGet and Gopeed
  # only fetch direct links). Needs the nix-flatpak import in ../communication/packages.nix.
  services.flatpak.packages = [ "org.jdownloader.JDownloader" ];
  # Java AWT draws a blank window under Hyprland (non-reparenting WM) without this.
  services.flatpak.overrides.settings."org.jdownloader.JDownloader".Environment._JAVA_AWT_WM_NONREPARENTING =
    "1";

  home.packages = [
    inputs.ytm-player.packages.${pkgs.stdenv.hostPlatform.system}.ytm-player-full
    # Aeri (YouTube Music, egui): prebuilt release (packages/media/aeri), its flake has no cache.
    pkgs.aeri-bin
    inputs.sonora.packages.${pkgs.stdenv.hostPlatform.system}.sonora
    # Affinity on Wine; needs the Serif installer from archive.org, fetched at build time.
    affinity
    # Native Rust image editor (PSD/PSB); photocraft-cli also serves MCP (photocraft-cli mcp).
    pkgs.photocraft
    # Rest of the ArtCraft "Crafting Apps" suite (early alpha, native Rust).
    pkgs.pdfcraft
    pkgs.gridcraft
    pkgs.deckcraft
    pkgs.wordcraft
    pkgs.filmcraft
    pkgs.soundcraft
    # Keyboard sound simulator (packages/media/mechvibes); needs the `input` group (users/mikel).
    pkgs.mechvibes
    pkgs.imv
    pkgs.mpv
    pkgs.wf-recorder
    # Screen recorder with auto-zoom and cursor effects (also exports GIF).
    pkgs.recordly
    # Simple Wayland recorder that writes GIF directly.
    pkgs.kooha
    pkgs.kdePackages.kdenlive
    pkgs.ffmpeg
    pkgs.frame-media-converter
    pkgs.aria2
    # fuckingfast.co link resolver for aria2 (./ffx.nix): `ffx URL`.
    (pkgs.callPackage ./ffx.nix { })
    pkgs.transmission_4-gtk
    # GTK4 frontend for aria2 and yt-dlp.
    pkgs.varia
    pkgs.yt-dlp
    # yt-dlp frontends on trial (packages/media/parabolic, packages/media/yt-dlp-gui): keep one. Both use the
    # yt-dlp and Deno from nixpkgs, not their own downloads.
    pkgs.parabolic
    pkgs.yt-dlp-gui
    pkgs.imagemagick
    pkgs.img2pdf
    pkgs.tesseract
    pkgs.zbar
    # DMS Screen Capture Toolbar: capture, region selection, editor and notifications.
    pkgs.grim
    pkgs.slurp
    pkgs.satty
    pkgs.libnotify
  ];
}
