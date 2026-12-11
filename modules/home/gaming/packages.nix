{ lib, pkgs, ... }:

{
  home.packages = with pkgs; [
    # Hide nixpkgs' "Unsupported Environment" popup (Bottles is not sandboxed here).
    (bottles.override { removeWarningPopup = true; })
    faugus-launcher
    heroic
    hydralauncher
    ludusavi
    lutris
    umu-launcher
    protonup-qt
    protonplus
    # Launchers for the community GTA VI PC ports (packages/gaming); they run against your own game copy.
    vicelauncher
    americas-launcher
    # Same wrapper trick as nixpkgs' programs.steam.protontricks: protontricks
    # runs outside Steam, so it does not see the STEAM_EXTRA_COMPAT_TOOLS_PATHS
    # that only Steam's own wrapper sets (see steam.nix). Without this it fails
    # with "Could not find configured Proton installation" for GE-Proton.
    (protontricks.override {
      extraCompatPaths = lib.makeSearchPathOutput "steamcompattool" "" [ proton-ge-bin ];
    })
    mangohud
    goverlay
    # DS4Windows-like tools: dualsensectl (LED, triggers, battery CLI), antimicrox (button remap).
    dualsensectl
    antimicrox
    # Gamepad polling rate testers (packages/gaming/gamepadla). gamepadla-plus is the CLI and GUI
    # fork and uploads only with --upload; gamepadla is the original and always uploads.
    gamepadla
    gamepadla-plus
    # Mouse polling rate tester (sudo evhz, or add yourself to the input group).
    evhz
    wineWow64Packages.stable
    winetricks
    # PlayStation Remote Play client. The global QT_STYLE_OVERRIDE=breeze makes its QML UI
    # fail to load ("module breeze is not installed") and the app exits silently, so unset
    # it for this app only.
    (symlinkJoin {
      name = "chiaki-ng";
      paths = [ chiaki-ng ];
      nativeBuildInputs = [ makeWrapper ];
      postBuild = "wrapProgram $out/bin/chiaki --unset QT_STYLE_OVERRIDE";
    })
  ];

  # umu-run outside Steam: PROTONPATH points it at the Nix-managed GE-Proton
  # instead of letting it download its own copy into ~/.local/share/umu.
  home.sessionVariables.PROTONPATH = "${pkgs.proton-ge-bin.steamcompattool}";

  # ViceLauncher starts Windows ports with `<Proton>/proton waitforexitandrun|runinprefix <exe>`.
  # Valve's Proton cannot do that on NixOS (its container fails with "bwrap: execvp true"), so offer a
  # "Proton" whose script hands the exe to umu-run with the Nix GE-Proton. ViceLauncher lists it as
  # GE-Proton-umu (it needs the toolmanifest.vdf to accept the folder).
  home.file.".local/share/Steam/compatibilitytools.d/GE-Proton-umu/toolmanifest.vdf".text = ''
    "manifest"
    {
      "version" "2"
      "commandline" "/proton %verb%"
    }
  '';
  home.file.".local/share/Steam/compatibilitytools.d/GE-Proton-umu/proton".source =
    pkgs.writeShellScript "proton-umu" ''
      case "$1" in waitforexitandrun | runinprefix) shift ;; esac
      # With a Unix path umu starts the exe through its own umu.exe and the program's stdout is lost
      # (ViceLauncher shows it in its log), so give it a Z: path.
      case "$1" in
        /*)
          exe="Z:$(printf %s "$1" | tr / '\\')"
          shift
          set -- "$exe" "$@"
          ;;
      esac
      PATH=${lib.makeBinPath [ pkgs.coreutils ]}:$PATH
      # umu makes `pfx/pfx -> .` in the prefix, which ntfs3 (the games drive) refuses (EINVAL): keep the
      # prefix in the home folder there. Same prefix per compat folder, so it persists between launches.
      prefix="$STEAM_COMPAT_DATA_PATH/pfx"
      mkdir -p "$prefix"
      if ln -s . "$prefix/.symlink-test" 2>/dev/null; then
        rm -f "$prefix/.symlink-test"
      else
        prefix="$HOME/.local/share/GE-Proton-umu/$(printf %s "$STEAM_COMPAT_DATA_PATH" | sha1sum | cut -c1-12)"
      fi
      export WINEPREFIX="$prefix" GAMEID=umu-0 PROTONPATH="${pkgs.proton-ge-bin.steamcompattool}"
      # The port draws its key caps with Windows fonts: it asks for Segoe UI, and a fresh prefix maps it to
      # Times New Roman, so the keys come out in serif. Map it to Tahoma (Wine has it) once per prefix.
      if [ ! -e "$prefix/.segoe-ui-tahoma" ]; then
        ${lib.getExe pkgs.umu-launcher} reg add 'HKCU\Software\Wine\Fonts\Replacements' /v 'Segoe UI' /d Tahoma /f >/dev/null 2>&1 \
          && touch "$prefix/.segoe-ui-tahoma"
      fi
      exec ${lib.getExe pkgs.umu-launcher} "$@"
    '';

  # Alternative, not enabled: link GE-Proton where Steam and third-party tools
  # (Heroic, ProtonUp-Qt...) look for compatibility tools, so no variable is
  # needed. It is a workaround rather than the intended nixpkgs path, and tools
  # that look under ~/.steam/root need Steam to have run once to create it.
  # https://discourse.nixos.org/t/using-proton-ge-bin-package-outside-of-steam/77598
  #
  # home.file.".local/share/Steam/compatibilitytools.d/GE-Proton".source =
  #   pkgs.proton-ge-bin.steamcompattool;
}
