{ lib, ... }:

# NordVPN's own client: the `nordvpn` CLI and its GUI (nixpkgs' module, GPL-3.0 sources), next to the
# NetworkManager/OpenVPN profiles that DMS and the `ovpn` script use. It logs in with the
# Nord Account (`nordvpn login`, or `nordvpn login --token <token>`), not with the OpenVPN service
# credentials, and uses NordLynx (WireGuard) by default. The closed nordwhisper protocol and
# Meshnet are not supported by the package.
#
# After `nh os test`: `nordvpn login`, then `nordvpn connect`. The group below needs a new login
# session (or `newgrp nordvpn`) before the CLI can reach the daemon.
{
  services.nordvpn.enable = true;

  # Start on demand via nordvpnd.socket instead of at boot.
  systemd.services.nordvpnd.wantedBy = lib.mkForce [ ];

  # Its routing marks fail strict reverse-path filtering (nixpkgs module docs).
  networking.firewall.checkReversePath = "loose";

  users.users.mikel.extraGroups = [ "nordvpn" ];
}
