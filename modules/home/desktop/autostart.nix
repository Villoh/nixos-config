{
  config,
  lib,
  pkgs,
  ...
}:

let
  # Only the dictation client picked by DICTATION starts at login.
  dictation = config.home.sessionVariables.DICTATION;

  # Start these after DMS is ready (dms.service is Type=notify and only reports ready once
  # the tray exists) so they do not compete with it for CPU while it loads. Names are the
  # autostart .desktop ids, systemd-escaped (`-` is `\x2d`).
  afterDms = lib.listToAttrs (
    map
      (id: {
        name = "systemd/user/app-${id}@autostart.service.d/after-dms.conf";
        value.text = ''
          [Unit]
          After=dms.service
        '';
      })
      [
        "Handy"
        "anomaly.hex"
        "zapfast"
        "sunbird"
        "tunnelagent"
        "org.kde.kdeconnect.daemon"
      ]
  );
in
{
  # The AT-SPI bus starts with IsEnabled=false and Hyprland has no gsettings/GNOME to flip it,
  # so computer-use-linux would see no UI trees. Toolkits pick the change up at runtime.
  systemd.user.services.at-spi-enable = {
    Unit = {
      Description = "Enable AT-SPI accessibility";
      Requires = [ "at-spi-dbus-bus.service" ];
      After = [ "at-spi-dbus-bus.service" ];
      # The flag lives in the bus, so re-run whenever the bus restarts.
      PartOf = [ "at-spi-dbus-bus.service" ];
    };
    Service = {
      Type = "oneshot";
      RemainAfterExit = true; # PartOf only restarts active units
      ExecStart = "${pkgs.systemd}/bin/busctl --user set-property org.a11y.Bus /org/a11y/bus org.a11y.Status IsEnabled b true";
    };
    Install.WantedBy = [
      "default.target"
      "at-spi-dbus-bus.service"
    ];
  };

  # App-generated autostarts bypass Nix wrappers and lose their runtime environment.
  xdg.configFile = afterDms // {
    "autostart/Handy.desktop" = lib.mkIf (dictation == "handy") {
      text = ''
        [Desktop Entry]
        Type=Application
        Version=1.0
        Name=Handy
        Comment=Handystartup script
        Exec=${pkgs.handy}/bin/handy
        StartupNotify=false
        Terminal=false
      '';
    };
    # `hex start` runs it in the background without opening the window.
    "autostart/anomaly.hex.desktop" = lib.mkIf (dictation == "hex") {
      text = ''
        [Desktop Entry]
        Type=Application
        Version=1.0
        Name=Hex
        Comment=Start Hex voice dictation at login
        Exec=${pkgs.hex}/bin/hex start
        StartupNotify=false
        Terminal=false
      '';
    };
    "autostart/zapfast.desktop".text = ''
      [Desktop Entry]
      Type=Application
      Version=1.0
      Name=ZapFast
      Comment=Start ZapFast at login
      # Ordered after dms.service (above), which is ready once the tray exists.
      Exec=${lib.getExe pkgs.zapfast} --start-hidden
      StartupNotify=false
      Terminal=false
    '';
    # Discord Phoenix with the Sunbird mod (packages/desktop/sunbird). Leave Discord's own
    # "open on startup" off: it writes an entry that bypasses the Nix wrapper and the loader.
    "autostart/sunbird.desktop".text = ''
      [Desktop Entry]
      Type=Application
      Version=1.0
      Name=Sunbird
      Comment=Start Discord Phoenix with Sunbird at login
      Exec=${lib.getExe pkgs.sunbird} --start-minimized
      StartupNotify=false
      Terminal=false
    '';
    # Reuse the launcher's FHS wrapper, which provides ICU for Tunnel Agent.
    "autostart/tunnelagent.desktop".text = ''
      [Desktop Entry]
      Type=Application
      Version=1.0
      Name=Tunnel Agent
      Comment=Start Tunnel Agent at login
      Exec=${config.xdg.desktopEntries.tunnel-agent.exec} --start-in-tray
      Terminal=false
      X-GNOME-Autostart-enabled=true
    '';
  };
}
