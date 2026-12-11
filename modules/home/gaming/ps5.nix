{ pkgs, ... }:

{
  # PS5 homebrew tooling (packages/gaming, ps5serve.nix); all of it needs a jailbroken PS5.
  home.packages = with pkgs; [
    # Companion app: file/game transfer, payload sender.
    ps5upload
    # Save downloader/uploader.
    garlic-transfer
    # Serves local payloads.json catalogs, since Payload Manager sources only take a URL.
    (callPackage ./ps5serve.nix { })
  ];
}
