{ pkgs, ... }:

{
  # PS5 homebrew tooling (packages/ps5); all of it needs a jailbroken PS5.
  home.packages = with pkgs; [
    # Companion app: file/game transfer, payload sender.
    ps5upload
    # Save downloader/uploader.
    garlic-transfer
    # Serves local payloads.json catalogs, since Payload Manager sources only take a URL.
    ps5serve
  ];
}
