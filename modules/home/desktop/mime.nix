{ pkgs, ... }:

{
  xdg.mimeApps = {
    enable = true;

    # Registers each package as default for every type its .desktop declares.
    # Wildcards (image/*, video/*) are ignored by xdg-mime, so list real types.
    defaultApplicationPackages = [
      pkgs.imv
      pkgs.mpv
    ];

    # imv-dir (opens the whole folder) sorts before imv, so it wins. To make plain
    # imv win, add `lib` to the args and merge explicit entries into
    # defaultApplications (explicit entries come first, packages are appended):
    #   lib.genAttrs
    #     (map (t: "image/${t}") [ "png" "jpeg" "gif" "bmp" "webp" "avif" "svg+xml" ])
    #     (_: [ "imv.desktop" ])
    #   // { ... }
    defaultApplications = {
      "inode/directory" = [ "io.github.lgse.Strata.desktop" ];
      # Strata browses trash:/// but its .desktop doesn't declare the scheme.
      "x-scheme-handler/trash" = [ "io.github.lgse.Strata.desktop" ];
      # Dux Files also declares rar and Dolphin picked it over Ark (no explicit default); it fails on them.
      "application/vnd.rar" = [ "org.kde.ark.desktop" ];
      "application/pdf" = [ "okularApplication_pdf.desktop" ];
      "x-scheme-handler/http" = [ "brave-origin.desktop" ];
      "x-scheme-handler/https" = [ "brave-origin.desktop" ];
      "x-scheme-handler/chrome" = [ "brave-origin.desktop" ];
      "text/html" = [ "brave-origin.desktop" ];
      "text/plain" = [ "dev.zed.Zed.desktop" ];
      "application/json" = [ "dev.zed.Zed.desktop" ];
      "application/xhtml+xml" = [ "brave-origin.desktop" ];
      "x-scheme-handler/codex" = [ "chatgpt.desktop" ];
      "x-scheme-handler/about" = [ "brave-origin.desktop" ];
      "x-scheme-handler/unknown" = [ "brave-origin.desktop" ];
    };

    associations.added = {
      "x-scheme-handler/http" = [ "brave-origin.desktop" ];
      "x-scheme-handler/https" = [ "brave-origin.desktop" ];
      "text/html" = [ "brave-origin.desktop" ];
      "x-scheme-handler/chrome" = [ "brave-origin.desktop" ];
    };
  };
}
