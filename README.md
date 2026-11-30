# NixOS Self-Hosting Repository

Reproducible, flake-based NixOS configuration for a home server. The result can
be developed and tested on any system with Nix and QEMU, and the same shared
modules are used by the physical host and the VM.

The configuration includes Nginx as a minimal web server and reverse-proxy
entry point. No application services or reverse-proxy upstreams are configured.

## Repository structure

```text
.
├── flake.nix                         # flake inputs and nixosConfigurations
├── flake.lock                        # pinned nixpkgs (commit this file)
├── README.md
├── VALIDATION.md                     # commands actually run and their results
├── .gitignore
│
├── hosts/
│   ├── homeserver/
│   │   └── configuration.nix         # physical host; deliberately incomplete
│   │   # hardware-configuration.nix  # generated on the physical machine only
│   │
│   └── vm/
│       └── configuration.nix         # QEMU VM; imports qemu-vm, no physical hardware
│
└── modules/
    ├── base.nix                      # Nix flakes support + firewall
    ├── networking.nix                # DHCP for a wired home LAN
    ├── ssh.nix                       # OpenSSH, key-only, root login disabled
    ├── admin.nix                     # configurable administrator account
    └── services/
        ├── nginx.nix                 # safe baseline web server + access logs
        └── README.md                 # service-module conventions
```

Baseline modules are listed once in `flake.nix` and imported by both hosts.
Service modules are imported by each host that should run them; the VM imports
the same services as the physical host for parity.
Host-specific settings stay in `hosts/<name>/configuration.nix`.

## Flake and pinned release

- Input: `github:NixOS/nixpkgs/nixos-26.05`
- `nixos-26.05` is the current stable release used here. The `nixos-26.11`
  branch existed but was still a beta at the time of implementation, so it was
  not selected.
- Target system: `x86_64-linux`, provisional. Verify the old computer's
  architecture before finalizing the physical host.
- `flake.lock` is generated and must be committed. Do not ignore it.
- `nixosConfigurations.homeserver` and `nixosConfigurations.vm` are exposed.
- The only flake input is official `nixpkgs`; there are no third-party flake
  inputs.
- The VM is built with a direct `nix build` because its host configuration
  already imports the QEMU VM module.

## Prerequisites

1. Install Nix.
2. Enable flakes and the new CLI in `/etc/nix/nix.conf` or
   `~/.config/nix/nix.conf`:

   ```ini
   experimental-features = nix-command flakes
   ```

3. Optional but recommended: make `/dev/kvm` available to your user for KVM
   acceleration. Without KVM, QEMU falls back to slower software emulation.
4. QEMU does **not** need to be installed system-wide. The NixOS VM derivation
   provides its own QEMU package.
5. `nixos-rebuild` does **not** need to be installed globally. The VM uses
   direct `nix build`, the physical install uses the installer's
   `nixos-install`, and future remote deployment uses the `nixos-rebuild`
   installed on the NixOS host.

## Git staging requirement

If this directory is a Git checkout, Nix flakes only see files known to Git.
Add new or changed files before evaluating the flake, even if you have not
committed yet:

```bash
git add flake.nix flake.lock .gitignore AGENTS.md hosts modules README.md VALIDATION.md
```

Do not commit build outputs (`result`, `result-*`, `*.qcow2`) or secrets.

## Administrator access (replace the placeholders)

The repository ships placeholder administrator values so that
`nix flake check` and the VM build succeed out of the box:

```nix
local.admin.username = "change_me";
local.admin.authorizedKeys = [
  "ssh-ed25519 AAAA... change_me@example.invalid - REPLACE ME"
];
```

They are set in `hosts/vm/configuration.nix` and
`hosts/homeserver/configuration.nix`. The matching private key was discarded,
so the placeholder key cannot be used to log in. **Replace both values with
your own before installing or exposing the host.**

The `local.admin` options are required: `username` must be set (an undefined
option fails evaluation), and `authorizedKeys` must contain at least one key
(an empty list fails an explicit assertion). OpenSSH is key-only:

- root SSH login is disabled;
- password and keyboard-interactive SSH authentication are disabled;
- only members of `wheel` may log in.

Keep private keys off the repository and out of the Nix store.

## VM development workflow

The commands below were exercised during validation; see
[`VALIDATION.md`](VALIDATION.md) for details.

Check the flake:

```bash
nix flake check --show-trace
```

Build the VM directly:

```bash
nix build .#nixosConfigurations.vm.config.system.build.vm
```

The VM host imports `qemu-vm.nix` directly, so `nixos-rebuild build-vm` is
intentionally not used here: it would layer the QEMU VM module on top again.
Building `system.build.vm` directly is the supported workflow for this
configuration.

Launch the generated VM (the exact script name is `run-vm-vm`):

```bash
./result/bin/run-vm-vm
# equivalent: ./result/bin/run-*-vm
```

The VM uses direct kernel boot and the host's Nix store by default, which is
faster than installing a bootloader. Set `virtualisation.useBootLoader = true`
and `virtualisation.useEFIBoot = true` to test the UEFI + systemd-boot path
instead. The VM is headless and uses the serial console, so the terminal shows
the boot log and the `vm login:` prompt. QEMU forwards loopback host ports to
the guest: `19090`→SSH `19090`, `8080`→HTTP `80`, and `8443`→HTTPS `443`.

After changing the configuration, rebuild and relaunch:

```bash
nix build .#nixosConfigurations.vm.config.system.build.vm
rm -f vm.qcow2          # start from a clean disk so the new system is booted
./result/bin/run-vm-vm
```

Removing `vm.qcow2` discards the VM's mutable state. It is necessary for a
clean test because the disk image is a full installation, not just a live
image.

Stop the VM with `Ctrl+C` in the terminal running QEMU, or from inside the
guest:

```bash
sudo systemctl poweroff
```

### SSH into the VM

1. Replace the placeholder `local.admin.username` and
   `local.admin.authorizedKeys` in `hosts/vm/configuration.nix`.
2. Rebuild and start the VM as above.
3. Connect from the host:

   ```bash
   ssh -p 19090 youruser@localhost
   ```

   Use `-i /path/to/private-key` if the key is not in your SSH agent/default
   location.

The NixOS firewall allows guest ports 19090, 80, and 443. QEMU forwards host
loopback ports `19090`→`19090` (SSH), `8080`→`80` (HTTP), and `8443`→`443`
(HTTPS). All forwards bind to `127.0.0.1`, so only the host can reach them.
HTTPS is only useful once a TLS virtual host exists.

## Nginx

`modules/services/nginx.nix` provides a minimal, safe baseline:

- recommended optimisation, gzip, proxy, and TLS settings are enabled;
- `server_tokens` is disabled;
- the default catch-all virtual host rejects unknown hosts with status `444`;
- TLS defaults are enabled for future virtual hosts, but no certificate or TLS
  listener is configured yet;
- TCP ports 80 and 443 are opened in the NixOS firewall; router forwarding is
  managed outside this repository (see `AGENTS.md` for the exposure policy);
- access logs use a `main` format at `/var/log/nginx/access.log`, including
  request timing, upstream timing, host, and request ID;
- error logs go to `/var/log/nginx/error.log` at `warn` or higher;
- NixOS logrotate rotates both logs.

No monitoring stack is installed. Future monitoring can read these logs or add
a localhost-only status page or exporter when needed. For example,
`services.nginx.statusPage = true;` adds a localhost-only `nginx_status`
endpoint when monitoring is introduced. Add real virtual hosts under
`services.nginx.virtualHosts` only when a service exists.

## Physical installation (requires the actual machine)

The physical host is intentionally incomplete until its hardware is inspected.
`hosts/homeserver/configuration.nix` imports
`hosts/homeserver/hardware-configuration.nix` only when that file exists, and
it warns while the file is missing. While missing, root filesystem and
bootloader support are intentionally disabled so the flake remains evaluable;
the `homeserver` configuration is **not installable** in that state.

The selected plan is to use the whole disk for NixOS. Back up any data that
must be kept before starting. NixOS is the Linux distribution being installed,
so no separate Linux distribution needs to be installed first, and no custom
ISO is required. If the target disk must be shared with another operating
system, update this section before touching the disk.

Procedure, to be performed on the physical machine:

1. Download and flash the official minimal NixOS installer ISO. A custom ISO
   is not required.
2. Boot the old computer from the USB installer.
3. Inspect the actual hardware: CPU architecture, firmware mode (UEFI/BIOS),
   disks, network interfaces, and available boot devices.
4. Confirm that the entire target disk may be erased and confirm the intended
   layout. Only then partition and format it.
5. Mount the target filesystems at `/mnt`.
6. Generate the hardware configuration:

   ```bash
   nixos-generate-config --root /mnt
   ```

7. Copy the generated file into this repository as
   `hosts/homeserver/hardware-configuration.nix`, review it, and `git add` it.
8. Add the matching bootloader to `hosts/homeserver/configuration.nix` based on
   the confirmed firmware mode, for example systemd-boot for UEFI or GRUB for
   legacy BIOS. Do not guess.
9. Replace the placeholder `local.admin.username` and
   `local.admin.authorizedKeys` with your own values.
10. Make the repository available in the installer environment and install:

    ```bash
    nixos-install --flake /path/to/repo#homeserver
    ```

11. Reboot and verify local login, networking, SSH access, and the resulting
    NixOS generation.

Never run `mkfs`, `wipefs`, or other destructive storage commands without
first identifying the target disk and obtaining explicit owner confirmation.
This repository does not contain ready-to-run destructive disk commands or
guessed device names/UUIDs.

### Physical host TODOs

- [ ] Verify the old computer is `x86_64-linux` (or change the flake system).
- [ ] Inspect firmware mode and choose systemd-boot (UEFI) or GRUB (BIOS).
- [ ] Inspect disks and confirm the intended disk/layout with the owner.
- [ ] Generate and review `hardware-configuration.nix` on the physical machine.
- [ ] Supply the administrator username and SSH public key.
- [ ] Add a data/storage and backup plan after inspecting the disks.

## Remote deployment (future, not tested here)

After the physical host is installed and reachable over SSH, use the
`nixos-rebuild` installed on the NixOS host:

```bash
ssh youruser@server-address
sudo nixos-rebuild switch --flake /path/to/repo#homeserver
```

Alternatively, copy the repository to the host and run the same command there.
If deployment from a non-NixOS development machine becomes a real requirement,
decide explicitly whether to add a deployment helper from official nixpkgs.
Prefer SSH key authentication and least privilege. This workflow has not been
tested because no physical host is installed yet.

## Rollback

NixOS keeps system generations:

```bash
sudo nix-env --list-generations --profile /nix/var/nix/profiles/system
sudo nixos-rebuild switch --rollback
```

You can also select an older generation from the bootloader menu. Rollback
restores the system configuration only; it does **not** restore service
databases, media, uploads, or other mutable application data.

## Security and constraints

- No plaintext secrets in `.nix` files, Git, flake inputs, or command history.
- Do not commit private keys, age keys, tokens, or unencrypted `.env` files.
- Firewall is enabled; SSH (`19090`) and the Nginx HTTP/HTTPS ports (`80`/`443`)
  are opened.
- `fail2ban` is enabled for SSH.
- Router port forwarding is permitted for the services the owner chooses to
  expose (SSH, HTTP/HTTPS, and future services). Add each forwarded port
  deliberately and keep it documented. Changing the SSH port is obscurity, not
  a security control.
- Nginx is the only service; no application services or reverse-proxy upstreams
  are configured.
- No TLS certificate or dynamic DNS is configured yet.
- VPS support is documented as a future extension, not implemented.

## Future VPS path (not implemented)

When a VPS is selected, add `hosts/vps/configuration.nix` and its hardware or
declarative disk configuration, reusing the shared modules. Consider
`nixos-anywhere` for initial provisioning and SOPS-Nix for encrypted secrets
only when real requirements exist. Do not add these frameworks preemptively.

## References

- NixOS manual: <https://nixos.org/manual/nixos/stable/>
- NixOS flakes: <https://nix.dev/concepts/flakes>
- Nginx log module: <https://nginx.org/en/docs/http/ngx_http_log_module.html>
