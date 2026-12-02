{ pkgs, ... }:

# Menu entry for the OpenVPN profile manager: the DMS plugin ./dms/ovpn (a modal, also on
# SUPER+ALT+V in hyprland/default.nix), backed by the chezmoi `ovpn` script. `dms ipc call` exits 0
# even when the plugin is not loaded, so a missing plugin shows nothing instead of an error.
{
  home.packages = [
    (pkgs.makeDesktopItem {
      name = "ovpn";
      desktopName = "OpenVPN";
      comment = "Search, import, connect and delete OpenVPN profiles";
      exec = "dms ipc call ovpn show";
      icon = "network-vpn";
      categories = [ "Network" ];
    })
  ];
}
