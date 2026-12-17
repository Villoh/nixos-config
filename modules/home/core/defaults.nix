{
  config,
  lib,
  pkgs,
  ...
}:

let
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
    DISCORD = "sunbird";
    # Dictation client bound to Ctrl+Shift+Space: handy or hex.
    DICTATION = "hex";
    # Ask Nix-packaged Electron apps to use native Wayland.
    NIXOS_OZONE_WL = "1";
    # pi's @avifen/computer-use-linux extension would otherwise download its own copy.
    COMPUTER_USE_LINUX_BIN = "${pkgs.computer-use-linux}/bin/computer-use-linux";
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
