{ ... }:

{
  imports = [
    ../../modules/server.nix
    ./hardware-configuration.nix
  ];

  networking.hostName = "homeserver";
  system.stateVersion = "26.11";

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.blacklistedKernelModules = [ "nouveau" ];

  time.timeZone = "America/Sao_Paulo";
  i18n.defaultLocale = "en_US.UTF-8";
  console.keyMap = "br-abnt2";

  local.admin.username = "gus";
  local.admin.authorizedKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPmE+w7RxWUq/dewLpoCd9R443PvzPq0xZ5O9QWgydh6 gus@vesta"
  ];

  local.showletra.enable = true;
}
