{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:

let
  helium = inputs.helium-browser.packages.${pkgs.stdenv.hostPlatform.system}.helium;
  sessionVariables = {
    EDITOR = "zeditor";
    VISUAL = "zeditor";
    BROWSER = "brave-origin";
    TERMINAL = "ghostty";
    EXPLORER = "strata";
    PAGER = "less";
    FILE_MANAGER = "strata";
    # Override UWSM's compositor-derived prefix after its defaults are loaded.
    XDG_MENU_PREFIX = "plasma-";
    DISCORD = "serein";
    # Dictation client bound to Ctrl+Shift+Space: handy or hex.
    DICTATION = "hex";
    # Ask Nix-packaged Electron apps to use native Wayland.
    NIXOS_OZONE_WL = "1";
    # pi-computer-use `launch_browser`: dedicated Chromium with a throwaway CDP profile.
    PI_COMPUTER_USE_MANAGED_BROWSER = "helium";
    PI_COMPUTER_USE_HELIUM_EXECUTABLE = "${helium}/bin/helium";
  };
  uwsmEnvironment =
    lib.concatStringsSep "\n" (
      lib.mapAttrsToList (
        name: value: "export ${name}=${lib.escapeShellArg (toString value)}"
      ) config.home.sessionVariables
    )
    + "\n";
in
{
  home.sessionPath = [
    "${config.home.homeDirectory}/.local/bin"
    "${config.xdg.dataHome}/pnpm/bin"
  ];

  home.sessionVariables = sessionVariables;
  xdg.configFile."uwsm/env".text = uwsmEnvironment;
}
