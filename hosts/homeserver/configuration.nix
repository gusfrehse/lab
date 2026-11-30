{ lib, ... }:

let
  hardwareConfiguration = ./hardware-configuration.nix;
  hasHardwareConfiguration = builtins.pathExists hardwareConfiguration;
in
{
  # Generated on the physical machine with:
  #   nixos-generate-config --root /mnt
  # Do not fabricate this file.
  imports = [ ../../modules/services/nginx.nix ]
    ++ lib.optionals hasHardwareConfiguration [ hardwareConfiguration ];

  config = lib.mkMerge [
    {
      networking.hostName = "homeserver";
      system.stateVersion = "26.05";

      warnings = lib.optional (!hasHardwareConfiguration) ''
        hosts/homeserver/hardware-configuration.nix is missing. The homeserver
        configuration is intentionally incomplete and cannot be installed until
        that file is generated on the physical machine and reviewed.
      '';

      # Deliberately not configured here:
      # - fileSystems: provided by the generated hardware-configuration.nix
      # - boot.loader: depends on the physical machine's firmware mode (UEFI/BIOS)
      #
      # After inspecting the hardware, add the matching bootloader to this file.
      # Examples (choose only one, and only after confirming the firmware mode):
      #   boot.loader.systemd-boot.enable = true;   # UEFI
      #   boot.loader.grub.enable = true;           # BIOS/legacy

      # Placeholder administrator so the flake evaluates. Replace both values
      # before installation; the placeholder private key was discarded, so
      # this key cannot be used to log in.
      local.admin.username = "change_me";
      local.admin.authorizedKeys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOI9k6Z/gsOvSPnA8exLQwejB+cor21YzYfCzUv/aP4Q change_me@example.invalid - REPLACE ME"
      ];
    }

    # While hardware is unknown, keep the configuration evaluable without
    # inventing a root filesystem or bootloader. It is not a bootable system.
    # Once hardware-configuration.nix exists, these overrides disappear and a
    # real bootloader must be configured above.
    (lib.mkIf (!hasHardwareConfiguration) {
      boot.loader.grub.enable = false;
      boot.initrd.enable = false;
    })
  ];
}
