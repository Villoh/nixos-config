{ inputs, pkgs, ... }:

let
  llm-agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  home.packages = with pkgs; [
    yazi
    # Tools the Yazi config in chezmoi calls: archive previews and compression (ouch),
    # Markdown previews (glow), media previews (mediainfo), EXIF (reveal opener) and
    # browsing a KDE Connect phone (sshfs, used by kdeconnect.yazi).
    ouch
    glow
    mediainfo
    exiftool
    sshfs
    superfile
    # SFTP/SCP/FTP/S3 client with two panes in the terminal.
    termscp
    # Logos of the herdr-agent-usage sidebar; Sheprd maps them via `[sidebar] fallback`.
    herdr-agent-icons

    # Modern workspaces under evaluation; keep the ones that stay and drop the rest.
    warp-terminal
    # herdr-app and herdr-core come from the same flake (llm-agents), so their versions match.
    llm-agents.herdr-app
    # On PATH so Sheprd (its flake build bundles none) can start it for Herdr 2 terminals.
    llm-agents.herdr-core
    # PENDING: cache. Source build, swapped for the prebuilt release meanwhile.
    # inputs.sheprd.packages.${pkgs.stdenv.hostPlatform.system}.default
    sheprd-bin
  ];
}
