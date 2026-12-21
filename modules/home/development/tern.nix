{ lib, pkgs, ... }:

# Tern comes from packages/development/tern (prebuilt release, read-only in the store, so its
# self-updater has nothing to replace: bump the package instead).
let
  tern = pkgs.tern-bin;
in
{
  home.packages = [ tern ];

  # Replaces the entry Tern writes itself, whose Exec bypasses the wrapper. It
  # must live in ~/.local/share/applications (not a profile) because that dir
  # shadows XDG_DATA_DIRS; force overwrites Tern's regular file.
  xdg.dataFile."applications/so.stencil.tern.desktop" = {
    force = true;
    text = ''
      [Desktop Entry]
      Type=Application
      Name=Tern
      Comment=Multiplexing terminal
      Exec=${lib.getExe tern}
      Icon=so.stencil.tern
      StartupWMClass=so.stencil.tern
      Terminal=false
      Categories=System;TerminalEmulator;
      X-TerminalArgExec=-e
    '';
  };
}
