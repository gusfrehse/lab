{ config, lib, ... }:

let
  cfg = config.local.admin;
in
{
  options.local.admin = {
    username = lib.mkOption {
      type = lib.types.str;
      description = ''
        Administrator username. Required: every host importing this module
        must set it. The repository ships a `change_me` placeholder that must
        be replaced before real use.
      '';
    };

    authorizedKeys = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      description = ''
        SSH public keys for the administrator. Required and must not be empty.
        The repository ships a placeholder key that must be replaced before
        real use.
      '';
    };
  };

  config = {
    assertions = [
      {
        assertion = cfg.authorizedKeys != [ ];
        message = "local.admin.authorizedKeys must contain at least one SSH public key.";
      }
    ];

    users.users.${cfg.username} = {
      isNormalUser = true;
      extraGroups = [ "wheel" ];
      openssh.authorizedKeys.keys = cfg.authorizedKeys;
    };

    # Password login is disabled, so allow this key-only administrator to use sudo.
    security.sudo.wheelNeedsPassword = false;
  };
}
