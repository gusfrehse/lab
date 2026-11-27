{ lib, ... }:

let
  hardwareConfiguration = ./hardware-configuration.nix;
  hasHardwareConfiguration = builtins.pathExists hardwareConfiguration;
in
{
  # Generated on the physical machine with:
  #   nixos-generate-config --root /mnt
  # Do not fabricate this file.
  imports = lib.optionals hasHardwareConfiguration [ hardwareConfiguration ];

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

      # Before installation, configure administrator access with your own values:
      #   homelab.admin.username = "youruser";
      #   homelab.admin.authorizedKeys = [
      #     "ssh-ed25519 AAAA... your-key-comment"
      #   ];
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
