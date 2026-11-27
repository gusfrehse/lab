{ config, lib, ... }:

let
  cfg = config.homelab.admin;
in
{
  options.homelab.admin = {
    username = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        Administrator username. The owner must set this explicitly; no
        username is invented by the repository.
      '';
    };

    authorizedKeys = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        SSH public keys for the administrator. The owner must supply these
        before key-based SSH access is possible.
      '';
    };
  };

  config = lib.mkIf (cfg.username != null && cfg.authorizedKeys != [ ]) {
    users.users.${cfg.username} = {
      isNormalUser = true;
      extraGroups = [ "wheel" ];
      openssh.authorizedKeys.keys = cfg.authorizedKeys;
    };

    # Password login is disabled, so allow this key-only administrator to use sudo.
    security.sudo.wheelNeedsPassword = false;
  };
}
