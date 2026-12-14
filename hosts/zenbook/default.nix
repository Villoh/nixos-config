{ config, inputs, lib, pkgs, ... }:

{
  # Generate this host's hardware-configuration.nix on the Zenbook before
  # adding this host to flake.nix. Do not reuse desktop hardware settings.
  imports = [
    ./hardware-configuration.nix
    ../../modules/nixos/core
    # The RTX 3080 moves to a Thunderbolt eGPU; the Arc iGPU drives the desktop.
    ../../modules/nixos/hardware/egpu-nvidia.nix
    ../../modules/nixos/hardware/monitor-input.nix
    ../../modules/nixos/hardware/logitech-receiver.nix
    ../../modules/nixos/hardware/usb-oc.nix
    ../../modules/nixos/hardware/astro-mixamp.nix
    ../../modules/nixos/hardware/storage-tools.nix
    # Optional desktop services, selected by this host rather than the profile.
    ../../modules/nixos/services/docker.nix
    ../../modules/nixos/services/libvirt.nix
    ../../modules/nixos/services/flatpak.nix
    ../../modules/nixos/services/printing.nix
    ../../modules/nixos/services/nordvpn.nix
    ../../modules/nixos/services/tailscale.nix
    ../../modules/nixos/services/kdeconnect.nix
    ../../profiles/laptop.nix
    ../../profiles/gaming.nix
    # Every `nh os boot`/`switch` also copies the CachyOS EAC chain to the ESP and creates a
    # "CachyOS EAC" firmware entry (BootOrder is not changed); `nh os test` does not.
    ../../modules/nixos/gaming/easy-anti-cheat.nix
    ../../users/mikel
    ../../users/mikel/al68.nix
    ../../modules/nixos/home-manager.nix
    ./display.nix
    ./keyboard.nix
    ./touchscreen.nix
    inputs.acid-boot.nixosModules.default
    inputs.lanzaboote.nixosModules.lanzaboote
  ];

  home-manager.users.mikel.imports = [ ../../modules/home/gaming ];

  # Avalonia (Tunnel Agent) is X11-only; with force_zero_scaling it needs per-output scale.
  # shortcut: connector names depend on the port; if a monitor changes port its entry stops
  # matching, so update the names (`hyprctl monitors`).
  home-manager.users.mikel.home.sessionVariables.AVALONIA_SCREEN_SCALE_FACTORS = "eDP-1=2;HDMI-A-2=1.5;DP-3=1.5";

  # ArtCraft apps (PhotoCraft, GridCraft...): winit opens them on XWayland and finds no scale
  # there. shortcut: one value for all outputs, 1.5 fits the external monitors; on eDP-1 (scale 2)
  # they look 25 % small, so use a per-app wrapper if that bothers.
  home-manager.users.mikel.home.sessionVariables.WINIT_X11_SCALE_FACTOR = "1.5";

  # Vice's window is Qt (QtWebEngine). Whenever the NVIDIA driver is loaded it forces
  # QT_QPA_PLATFORM=xcb (Chromium's GBM path on NVIDIA gave a black window), so it runs on
  # XWayland and, with force_zero_scaling, draws a tiny UI. Here the desktop renders on the Arc
  # iGPU, and native Wayland works (tested 2026-11-28, Hyprland 0.57, driver 595): crisp, scaled
  # per output. Its own override, for vice-app only. If the window ever comes up black, drop this.
  services.vice.package = pkgs.symlinkJoin {
    inherit (pkgs.vice-clipper) pname version meta;
    paths = [ pkgs.vice-clipper ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/vice-app --set VICE_WEBVIEW_PLATFORM wayland
    '';
  };

  networking.hostName = "nixos-zenbook";
  system.stateVersion = "26.05";

  # TEMPORARY: find who asks for the unexplained suspend with the lid closed on the desk
  # (2026-11-24). Remove once the cause is found; it makes logind noisy.
  systemd.services.systemd-logind.environment.SYSTEMD_LOG_LEVEL = "debug";

  # Secure Boot via Lanzaboote (replaces the stock systemd-boot installer but keeps the
  # systemd-boot menu). Keys live in /var/lib/sbctl and must exist before the first rebuild.
  # Windows (WinToGo on an external SSD) is not in this menu: boot it with BootNext or the
  # firmware menu. See docs/secure-boot.md.
  boot.loader = {
    systemd-boot.enable = lib.mkForce false;
    efi.canTouchEfiVariables = true;
  };
  boot.lanzaboote = {
    enable = true;
    pkiBundle = "/var/lib/sbctl";
    configurationLimit = 5;
  };
  # `sudo boot-windows`: boot the Windows To Go SSD once, through the firmware entry that points
  # at its own ESP. systemd-boot cannot chain-load another disk's ESP, and a copy of
  # EFI/Microsoft under /boot fails with 0xc000000e. See docs/dual-boot-windows.md.
  environment.systemPackages = [
    pkgs.sbctl
    (pkgs.writeShellApplication {
      name = "boot-windows";
      runtimeInputs = [
        pkgs.efibootmgr
        pkgs.gawk
        pkgs.util-linux
      ];
      text = ''
        esp=3b30f580-380a-4a52-a1d8-e37f2d6d1a5b # PARTUUID of the SSD's ESP
        [ "$(id -u)" -eq 0 ] || exec sudo "$0" "$@"

        entry=$(efibootmgr -v | awk -v g="$esp" 'tolower($0) ~ g && /Windows Boot Manager/ { print substr($1, 5, 4); exit }')
        [ -n "$entry" ] || { echo "no firmware entry for the Windows ESP $esp" >&2; exit 1; }

        # The link is negotiated at power-on; Windows dies with 0x7B when it fell back to USB 2.
        disk=$(lsblk -no PKNAME "/dev/disk/by-partuuid/$esp")
        usbdev=$(readlink -f "/sys/block/$disk" | grep -oE '/[0-9]+-[0-9.]+/[0-9]+-[0-9.]+:1\.0' | head -n1 | sed -E 's|/[0-9.-]+:1\.0||; s|^/||')
        speed=$(cat "/sys/bus/usb/devices/$usbdev/speed")
        [ "$speed" -ge 5000 ] || { echo "SSD linked at $speed Mbit/s, not SuperSpeed: reseat the cable" >&2; exit 1; }

        efibootmgr -n "$entry" > /dev/null
        echo "Booting Windows once (firmware entry $entry, SSD at $speed Mbit/s)"
        systemctl reboot
      '';
    })
    # Needs a terminal for the sudo password; the window stays open after it exits so errors can be
    # read (e.g. SSD not SuperSpeed).
    (pkgs.makeDesktopItem {
      name = "boot-windows";
      desktopName = "Restart PC into Windows (To Go)";
      comment = "Boot the Windows To Go SSD once";
      exec = "ghostty --wait-after-command=true -e boot-windows";
      icon = "system-reboot";
      categories = [ "System" ];
    })
  ];

  # Unlocks the swap partition declared in hardware-configuration.nix; the installer
  # kept this entry in /etc/nixos/configuration.nix, which the flake does not import.
  boot.initrd.luks.devices."luks-ad6ce096-c480-4d2f-84e7-551d22c89eae".device =
    "/dev/disk/by-uuid/ad6ce096-c480-4d2f-84e7-551d22c89eae";

  # Hibernate (S4) so the dock NIC can wake the laptop from a full power-off; swap is the
  # LUKS partition above, unlocked in the initrd before resume runs.
  boot.resumeDevice = "/dev/mapper/luks-ad6ce096-c480-4d2f-84e7-551d22c89eae";

  acidBoot = {
    enable = true;
    palette = "nix-blue";
  };

  # Early KMS for the Arc iGPU: without it Plymouth draws on simpledrm (the UEFI
  # framebuffer) and the LUKS prompt can come out stretched. mei_gsc_proxy must load
  # with it, or i915 waits 20 s for the GSC proxy and logs "GSC proxy component didn't
  # bind within the expected timeout".
  boot.initrd.kernelModules = [
    "i915"
    "mei_me"
    "mei_gsc_proxy"
  ];

  users.users.mikel.extraGroups = [
    "docker"
    "libvirtd"
  ];

  # Intel thermal daemon (Core Ultra); works alongside power-profiles-daemon.
  services.thermald.enable = true;

  # Firmware updates from LVFS (BIOS, NVMe, Thunderbolt...): `fwupdmgr get-updates`.
  services.fwupd.enable = true;

  # Always on AC (eGPU + hub): cap charge at 80% to cut high-voltage wear. The BIOS
  # has no such setting; asus-wmi exposes it through sysfs. Re-applied after resume and
  # on every AC plug/unplug: the firmware can reset it. No RemainAfterExit, so each
  # start really reruns.
  systemd.services.battery-charge-limit = {
    wantedBy = [
      "multi-user.target"
      "post-resume.target"
    ];
    after = [ "post-resume.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "/bin/sh -c 'echo 80 > /sys/class/power_supply/BAT0/charge_control_end_threshold'";
    };
  };

  # Wake-on-LAN (magic packet) on the dock's USB NIC. Matched by driver, not name: the
  # enp0s13f0u1u4u2 name follows the USB port path and changes if the dock moves port.
  services.udev.extraRules = ''
    ACTION=="change", SUBSYSTEM=="power_supply", KERNEL=="AC0", TAG+="systemd", ENV{SYSTEMD_WANTS}+="battery-charge-limit.service"
    ACTION=="add", SUBSYSTEM=="net", DRIVERS=="r8152", RUN+="${pkgs.ethtool}/bin/ethtool -s $name wol g"
  '';

  # Fixed address for the Android WoL status check, which needs an IP. DHCP stays on
  # (other networks keep working); the /32 adds no route. Matched by MAC, not name.
  # shortcut: .250 is only likely outside the router's DHCP pool, reserve it there to be sure.
  # TODO: .250 only works on the home LAN. A Tailscale IP (`tailscale up`, currently logged
  # out) would be the same everywhere, so this profile could go.
  networking.networkmanager.ensureProfiles.profiles.dock-ethernet = {
    connection = {
      id = "dock-ethernet";
      type = "ethernet";
      autoconnect-priority = 10; # wins over the autogenerated "Wired connection 1"
    };
    ethernet.mac-address = "6C:1F:F7:CB:E8:56";
    ipv4 = {
      method = "auto";
      address1 = "192.168.1.250/32";
      # The Wi-Fi profile (ADAMO-0922) has route-metric 100 too, the same as a wired default, and
      # with equal metrics the kernel takes the first default route, wlo1: all traffic, NordVPN's
      # tunnel included, left over Wi-Fi with the cable plugged in. Lower wins.
      route-metric = 50;
    };
    ipv6 = {
      method = "auto";
      route-metric = 50;
    };
  };

  # One shared login appearance, imported by nixpkgs before greetd starts. Missing
  # source files (fresh home) are skipped, so the greeter keeps its defaults.
  services.displayManager.dux-greeter.configHome = config.users.users.mikel.home;
}
