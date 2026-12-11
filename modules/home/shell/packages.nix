{ pkgs, ... }:

{
  home.packages = with pkgs; [
    usbutils
    lsof
    lftp
    evtest
    wl-clipboard
    git
    git-lfs
    nix-index
    gh
    glab # GitLab CLI, the gh equivalent for gitlab.com
    tea # Gitea/Forgejo CLI, works against codeberg.org
    forgejo-cli # fj: Forgejo-native CLI, browser login for codeberg.org
    chezmoi
    gum
    rtk
    ripgrep
    fd
    fzf
    eza
    bat
    jq
    yq
    sd
    dust
    procs
    btop
    tree
    trash-cli # trash-put/trash-list/trash-restore: freedesktop trash, same one Dolphin uses
    libarchive # bsdtar: opens .rar (RAR5 too) and .zip; imperivm-resurrected tools/wrap-map.js needs it
    # Packers Krusader looks for in $PATH (zip/unzip, 7z, rar); unrar needs allowUnfree.
    zip
    unzip
    p7zip
    unrar
    poppler-utils # pdftotext, pdfinfo, pdfimages, pdffonts, pdftoppm
    qpdf # inspect/repair PDF structure (--qdf, --json)
    ghostscript # gs: flatten/compress/rewrite PDFs
    tealdeer
    fastfetch
  ];
}
