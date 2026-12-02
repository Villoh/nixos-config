{ lib, pkgs, ... }:

# terminal-browser and tode (terminal-code) are prebuilt Electron apps installed by hand
# (~/.local/share/terminal-browser, ~/.local/lib/tode) from their official installers. This only
# supplies the Chromium libraries they need, scoped to these two wrappers instead of the global
# programs.nix-ld.libraries. Requires programs.nix-ld.enable.
# The installers also drop copies in ~/.local/bin, which come first in PATH and would bypass the
# wrappers; remove them after installing or upgrading.
let
  libs = with pkgs; [
    glib
    nspr
    nss
    atk
    at-spi2-atk
    at-spi2-core
    cups
    dbus
    cairo
    pango
    gtk3
    gdk-pixbuf
    expat
    alsa-lib
    systemd # libudev
    libgbm
    libdrm
    libglvnd
    mesa
    vulkan-loader
    fontconfig
    freetype
    libxkbcommon
    libxcb
    libx11
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxrandr
    libxi
    libxtst
    libxcursor
    libxrender
  ];

  libPath = lib.makeLibraryPath libs;

  wrap = name: target:
    pkgs.writeShellScriptBin name ''
      export NIX_LD_LIBRARY_PATH=${libPath}''${NIX_LD_LIBRARY_PATH:+:$NIX_LD_LIBRARY_PATH}
      exec "$HOME/${target}" "$@"
    '';
in
{
  home.packages = [
    (wrap "terminal-browser" ".local/share/terminal-browser/app/bin/terminal-browser")
    (wrap "tode" ".local/lib/tode/bin/tode")
  ];
}
