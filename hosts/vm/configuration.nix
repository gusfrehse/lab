{ lib, modulesPath, ... }:

{
  # This host is a QEMU VM, so it imports the QEMU VM module directly.
  # It does not import the physical host's hardware configuration.
  imports = [
    "${modulesPath}/virtualisation/qemu-vm.nix"
    ../../modules/server.nix
  ];

  networking.hostName = "vm";
  system.stateVersion = "26.11";

  # Bootloader config used when the opt-in boot path is enabled below. The
  # physical host's bootloader is chosen separately after firmware inspection.
  boot.loader.systemd-boot.enable = false;
  boot.loader.efi.canTouchEfiVariables = false;

  # Keep the serial console usable for headless development.
  boot.kernelParams = [ "console=ttyS0,115200n8" ];

  local.showletra.enable = true;

  virtualisation = {
    # Fast default: boot the kernel directly and reuse the host Nix store.
    # Override both to true to exercise the UEFI + systemd-boot path instead.
    useBootLoader = lib.mkDefault false;
    useEFIBoot = lib.mkDefault false;

    # Headless VM; serial console is attached to the terminal.
    graphics = lib.mkDefault false;

    # Defaults are easy to override from the command line or another module.
    memorySize = lib.mkDefault 4096;
    diskSize = 8192;
    cores = lib.mkDefault 2;

    # QEMU user networking, bound to the host loopback only.
    forwardPorts = [
      {
        from = "host";
        host.address = "127.0.0.1";
        host.port = 19091;
        guest.port = 19090;
      }
      # Bind the same HTTP/HTTPS ports as production so URLs do not need a
      # port. The host must allow unprivileged binding of 80/443, or QEMU must
      # run as root. See the README VM section.
      {
        from = "host";
        host.address = "127.0.0.1";
        host.port = 80;
        guest.port = 80;
      }
      {
        from = "host";
        host.address = "127.0.0.1";
        host.port = 443;
        guest.port = 443;
      }
    ];
  };

  # Placeholder administrator so the flake evaluates and the VM builds.
  # Replace both values before real use; the placeholder private key was
  # discarded, so this key cannot be used to log in.
  local.admin.username = "gus";
  local.admin.authorizedKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPmE+w7RxWUq/dewLpoCd9R443PvzPq0xZ5O9QWgydh6 gus@vesta"
  ];
}
