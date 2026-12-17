{ pkgs, ... }:

let
  # PENDING: cache. Source build with RAR support, swapped for the prebuilt release meanwhile
  # (no RAR: the official binary omits non-free UnRAR). Its helpers live in
  # modules/nixos/desktop/packages.nix.
  # rarSupport pulls in non-free UnRAR (allowUnfree is set in modules/nixos/core/nix.nix).
  # strata = pkgs.callPackage "${inputs.strata}/package.nix" { rarSupport = true; };
  strata = pkgs.strata-bin;
in
{
  home.packages = [
    strata
    # Registers org.freedesktop.FileManager1 (what the previous in-tree package did).
    strata.fileManagerService
    pkgs.wealthfolio
    # Learning apps (packages/desktop/learnharness, packages/desktop/deeptutor): prebuilt .deb. Bring your own model
    # key. DeepTutor unpacks its Python runtime on first launch and needs nix-ld.
    pkgs.learnharness
    pkgs.deeptutor
    # Discord Phoenix (official, bundled) with the Sunbird mod. Needs early access on the account.
    pkgs.sunbird
    # PENDING: cache. Source build, swapped for the prebuilt release meanwhile.
    # inputs.arca.packages.${pkgs.stdenv.hostPlatform.system}.default
    pkgs.arca-bin
  ]
  ++ (with pkgs; [
    papirus-icon-theme
    tela-icon-theme
    fluent-icon-theme
    kdePackages.dolphin
    krusader # two-pane commander with SFTP over KIO and a transfer queue
    # Optional tools Krusader looks for in $PATH: file diff and batch rename.
    kdiff3
    krename
    kdePackages.kio-extras
    kdePackages.kde-cli-tools
    kdePackages.plasma-workspace
    kdePackages.ark
    kdePackages.okular
    qalculate-qt # standalone calculator (units, currency)
    libqalculate # qalc CLI: optional engine of the DMS Calculator plugin
    dbeaver-bin
    onlyoffice-desktopeditors
    libreoffice-fresh # fallback office suite; Draw edits PDF text
    freerdp # xfreerdp CLI
    remmina # RDP/VNC client
    handy
    hex
    wtype
  ]);
}
