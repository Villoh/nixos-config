{ pkgs, ... }:

let
  # OBS zoom-to-mouse for Hyprland (xevrion fork of BlankSourceCode/obs-zoom-to-mouse), audited
  # 2026-11-28: its only popen is `hyprctl cursorpos`; the UDP remote listener is opt-in. The
  # script hardcodes /usr/bin/hyprctl, which NixOS lacks.
  obsZoomToMouse =
    pkgs.runCommandLocal "obs-zoom-to-mouse-wayland.lua"
      {
        src = pkgs.fetchFromGitHub {
          owner = "xevrion";
          repo = "obs-zoom-to-mouse-wayland";
          rev = "39d606a525bd4adaf7cd682a229aab5584c37fe5";
          hash = "sha256-IHLzlI80RgmqkvDRB6Ji0a0Z1sYuF83Sl40HzT62ASY=";
        };
      }
      ''
        substitute $src/obs-zoom-to-mouse-wayland.lua $out \
          --replace-fail /usr/bin/hyprctl /run/current-system/sw/bin/hyprctl
      '';
in
{
  # Stable path for OBS: Tools > Scripts > + (once). Store path would change on every bump.
  xdg.configFile."obs-studio/scripts/obs-zoom-to-mouse-wayland.lua".source = obsZoomToMouse;
}
