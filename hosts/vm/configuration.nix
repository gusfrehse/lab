{ lib, modulesPath, ... }:

{
  # This host is a QEMU VM, so it imports the QEMU VM module directly.
  # It does not import the physical host's hardware configuration.
  imports = [ "${modulesPath}/virtualisation/qemu-vm.nix" ];

  networking.hostName = "vm";
  system.stateVersion = "26.05";

  # The VM uses UEFI + systemd-boot. The physical host's bootloader is chosen
  # separately after its firmware mode is inspected.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # Keep the serial console usable for headless development.
  boot.kernelParams = [ "console=ttyS0,115200n8" ];

  virtualisation = {
    # Boot through the bootloader instead of QEMU direct kernel boot.
    useBootLoader = true;

    # Provide UEFI firmware and writable EFI variables for systemd-boot.
    useEFIBoot = true;

    # Headless VM; serial console is attached to the terminal.
    graphics = lib.mkDefault false;

    # Defaults are easy to override from the command line or another module.
    memorySize = lib.mkDefault 2048;
    cores = lib.mkDefault 2;

    # QEMU user networking: host port 2222 -> guest SSH port 22.
    forwardPorts = [
      {
        from = "host";
        host.port = 2222;
        guest.port = 22;
      }
    ];
  };

  # Before using SSH in the VM, uncomment and replace these values with your
  # own username and public key. Without them sshd still runs, but there is no
  # SSH user to log in as; use the serial console instead.
  # homelab.admin.username = "youruser";
  # homelab.admin.authorizedKeys = [
  #   "ssh-ed25519 AAAA... your-key-comment"
  # ];
}
