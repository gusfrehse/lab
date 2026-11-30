{ lib, modulesPath, ... }:

{
  # This host is a QEMU VM, so it imports the QEMU VM module directly.
  # It does not import the physical host's hardware configuration.
  imports = [
    "${modulesPath}/virtualisation/qemu-vm.nix"
    ../../modules/services/nginx.nix
  ];

  networking.hostName = "vm";
  system.stateVersion = "26.05";

  # Bootloader config used when the opt-in boot path is enabled below. The
  # physical host's bootloader is chosen separately after firmware inspection.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # Keep the serial console usable for headless development.
  boot.kernelParams = [ "console=ttyS0,115200n8" ];

  virtualisation = {
    # Fast default: boot the kernel directly and reuse the host Nix store.
    # Override both to true to exercise the UEFI + systemd-boot path instead.
    useBootLoader = lib.mkDefault false;
    useEFIBoot = lib.mkDefault false;

    # Headless VM; serial console is attached to the terminal.
    graphics = lib.mkDefault false;

    # Defaults are easy to override from the command line or another module.
    memorySize = lib.mkDefault 2048;
    cores = lib.mkDefault 2;

    # QEMU user networking, bound to the host loopback only.
    forwardPorts = [
      {
        from = "host";
        host.address = "127.0.0.1";
        host.port = 19090;
        guest.port = 19090;
      }
      {
        from = "host";
        host.address = "127.0.0.1";
        host.port = 8080;
        guest.port = 80;
      }
      {
        from = "host";
        host.address = "127.0.0.1";
        host.port = 8443;
        guest.port = 443;
      }
    ];
  };

  # Placeholder administrator so the flake evaluates and the VM builds.
  # Replace both values before real use; the placeholder private key was
  # discarded, so this key cannot be used to log in.
  local.admin.username = "change_me";
  local.admin.authorizedKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOI9k6Z/gsOvSPnA8exLQwejB+cor21YzYfCzUv/aP4Q change_me@example.invalid - REPLACE ME"
  ];
}
