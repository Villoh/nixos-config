{ inputs, pkgs, ... }:

{
  imports = [ inputs.nix-flatpak.homeManagerModules.nix-flatpak ];

  services.flatpak = {
    enable = true;
    uninstallUnmanaged = false;
    # Flatpaks only update with `flatpak update`. Enable ONE:
    # update.onActivation = true; # on every `nh os switch`, so it needs the network
    # update.auto = { enable = true; onCalendar = "weekly"; }; # on its own, once a week
    packages = [
      # PDF text editor; not in nixpkgs.
      "io.github.word_sys.word-sys-pdf-editor"
    ];
  };

  home.packages = with pkgs; [
    # Native, not the Flatpak: the sandbox hides /dev/input and the Hyprland socket, which the
    # Selection Assistant needs on Wayland. XWayland is what selection-hook recommends for
    # Electron there (the flag can't be set from app code). Wrapped, not `.override`, so the
    # cached build is reused instead of compiling Cherry Studio. force_zero_scaling leaves XWayland
    # at 1x, so the scale is forced. shortcut: one value for all outputs, 1.5 fits the external
    # monitors; on the Zenbook's eDP-1 (scale 2) it is too small, upgrade to a per-host value.
    (symlinkJoin {
      name = "cherry-studio-xwayland";
      paths = [ cherry-studio ];
      nativeBuildInputs = [ makeWrapper ];
      postBuild = ''
        wrapProgram $out/bin/cherry-studio \
          --add-flags "--ozone-platform=x11 --force-device-scale-factor=1.5"
      '';
    })
    meli
    himalaya
    telegram-desktop
    nchat
    # `rustdesk` is the legacy Sciter UI, which lacks the third-party login the public server
    # requires; `rustdesk-flutter` is the current one and is in cache.nixos.org.
    rustdesk-flutter
    inputs.himalaya-tui.packages.${pkgs.stdenv.hostPlatform.system}.default
    zapfast
    # PENDING: cache. Source build (764 derivations), swapped for the prebuilt nightly meanwhile.
    # Not the Flatpak: its PID namespace breaks the tray hide (Serein sends Hyprland its sandbox
    # PID). Global shortcuts need a rev with ViceVerse-cz/Serein#906.
    # inputs.serein.packages.${pkgs.stdenv.hostPlatform.system}.serein
    serein-bin
    # Alternative client on trial (egui, unofficial): its mute/deafen keys are forwarded to its
    # window, see discordClients in modules/home/desktop/hyprland/default.nix.
    rustcord-bin
    # Fluxer client (official .deb via a community flake, see flake.nix).
    inputs.fluxer.packages.${pkgs.stdenv.hostPlatform.system}.fluxer
    # Native .deb, not the Flatpak (no clipboard on Wayland, see packages/communication/flectar-mail). Stays
    # until upstream ships a flake.
    flectar-mail
    # Native .deb (beta, Microsoft accounts first); upstream ships no flake.
    mailcraft
  ];
}
