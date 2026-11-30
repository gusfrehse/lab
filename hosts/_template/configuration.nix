{ ... }:

{
  imports = [
    ../../modules/server.nix
    ./hardware-configuration.nix
  ];

  networking.hostName = "CHANGE_ME";
  system.stateVersion = "26.11";

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  time.timeZone = "UTC";
  i18n.defaultLocale = "en_US.UTF-8";
  console.keyMap = "us";

  local.admin.username = "CHANGE_ME";
  local.admin.authorizedKeys = [
    "ssh-ed25519 AAAA... CHANGE_ME"
  ];
}
