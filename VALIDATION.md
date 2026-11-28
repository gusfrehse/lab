# Validation report

- Date: 2026-11-28
- Development environment: Nix with flakes
- Nix: 2.36.0
- Target system: `x86_64-linux` (provisional)
- Selected release: NixOS 26.05 (`nixos-26.05`)

## Release verification

- Checked `refs/heads/nixos-26.05` and `refs/heads/nixos-26.11` on the NixOS
  nixpkgs repository.
- `https://channels.nixos.org/nixos-26.05` redirected to a stable release:
  `nixos-26.05.15079.0dc498bfe49b`.
- `https://channels.nixos.org/nixos-26.11` redirected to a beta:
  `nixos-26.11beta177.3115e401b5d1`.
- Therefore 26.05 was selected, not the 26.11 beta branch.

## Commands executed

### 1. Regenerate the lock file

```bash
nix flake lock --update-input nixpkgs
```

Result: success. `flake.lock` changed from `nixos-24.11` to:

```text
github:NixOS/nixpkgs/nixos-26.05
rev 0dc498bfe49baeb18b0f9891e800b53bb2603193
```

### 2. Check the flake

```bash
nix flake check --show-trace
```

Result: `all checks passed!`

It evaluates both `nixosConfigurations.homeserver` and
`nixosConfigurations.vm`. The homeserver evaluation prints the expected warning
that `hardware-configuration.nix` is missing.

### 3. Build the VM

```bash
nix build .#nixosConfigurations.vm.config.system.build.vm
```

Result: exit 0, producing `result/bin/run-vm-vm`.

`nixos-rebuild build-vm` is intentionally not used: the VM host already
imports `qemu-vm.nix` directly, and `nixos-rebuild build-vm` would layer the
QEMU VM module on top again. Building `system.build.vm` directly is the
supported workflow.

The VM derivation includes UEFI firmware, a systemd-boot bootloader, an ext4
root filesystem on a QEMU disk image, the NixOS 26.05 system closure with the
Nginx baseline, and the QEMU runner.

### 4. Launch the VM under QEMU

```bash
./result/bin/run-vm-vm
```

Result: the VM booted through UEFI. The firmware loaded systemd-boot:

```text
BdsDxe: loading Boot0002 "Linux Boot Manager" from HD(1,GPT,...)/\EFI\systemd\systemd-bootx64.efi
```

It then reached:

```text
<<< Welcome to NixOS 26.05.20261122.0dc498b (x86_64) - ttyS0 >>>
vm login:
```

Inside the guest, `bootctl status` reported:

```text
Product: systemd-boot 260.5
```

KVM was available and used (`/dev/kvm`, QEMU `-machine accel=kvm:tcg`).
The VM is headless (`virtualisation.graphics = false`) and uses the serial
console.

### 5. Verify hostname, SSH, Nginx, networking, and firewall inside the guest

A temporary SSH key and a temporary `vmtest` administrator were added to the
VM configuration for this test only. The key and account were removed from the
final configuration afterward.

The NixOS version, SSH, systemd, and bootloader values below were recorded in
the earlier validation run and are unchanged. The Nginx, listener, firewall,
and log checks were re-run after adding Nginx.

Commands run over SSH (`ssh -p 2222 vmtest@localhost`):

```text
hostname=vm
nixos_version=26.05.20261122.0dc498b (Yarara)
sshd=active
sshd_enabled=enabled
nginx=active
nginx_enabled=enabled
firewall=active
failed_units=0
serial_getty=active
experimental_features=fetch-tree flakes nix-command
boot_loader=Product: systemd-boot 260.5
```

Listening TCP sockets:

```text
LISTEN 0 511 0.0.0.0:80 0.0.0.0:*
LISTEN 0 128 0.0.0.0:22 0.0.0.0:*
LISTEN 0 511 [::]:80    [::]:*
LISTEN 0 128 [::]:22    [::]:*
```

DHCP address (QEMU user networking):

```text
eth0  inet 10.0.2.15/24 scope global dynamic
```

Firewall rules (`sudo iptables -S`, backed by iptables-nft):

```text
-A nixos-fw -i lo -j nixos-fw-accept
-A nixos-fw -m conntrack --ctstate RELATED,ESTABLISHED -j nixos-fw-accept
-A nixos-fw -p tcp -m tcp --dport 22 -j nixos-fw-accept
-A nixos-fw -p tcp -m tcp --dport 80 -j nixos-fw-accept
-A nixos-fw -p tcp -m tcp --dport 443 -j nixos-fw-accept
-A nixos-fw -p icmp -m icmp --icmp-type 8 -j nixos-fw-accept
-A nixos-fw -j nixos-fw-log-refuse
-A nixos-fw-refuse -j DROP
```

SSH, HTTP (80), HTTPS (443), and ICMP echo are accepted; other inbound traffic
is dropped. QEMU forwards only guest SSH port 22 to host port 2222.

The Nginx default catch-all virtual host returned status `444` for a local HTTP
probe, and the access log recorded the request in the configured `main` format:

```text
127.0.0.1 - - [28/Nov/2026:13:48:12 +0000] "GET / HTTP/1.1" 444 0 "-" "curl/8.23.0" "-" host="127.0.0.1" request_id=df02bc89c19e9a660a81c3fea5196bbc rt=0.000 uct=- uht=- urt=-
```

The error log was empty. No monitoring stack is installed; the access and error
logs are the current monitoring hooks.

Negative authentication checks:

```text
root@127.0.0.1: Permission denied (publickey).
vmtest@127.0.0.1: Permission denied (publickey).
```

The first confirms root SSH login is disabled. The second confirms password
authentication is disabled.

### 6. Verify the final configuration after removing the temporary test key

The temporary key/account were removed, then the final configuration was
checked and rebuilt:

```bash
nix flake check --show-trace
nix build .#nixosConfigurations.vm.config.system.build.vm
```

Results: both commands exited 0. A fresh VM boot from the final configuration
reached `vm login:` on `ttyS0` and the serial log showed:

```text
[  OK  ] Started Serial Getty on ttyS0.
[  OK  ] Reached target Login Prompts.
[  OK  ] Started Nginx Web Server.
[  OK  ] Started SSH Daemon.
[  OK  ] Reached target Multi-User System.
```

The final configuration has no administrator account or SSH key; the owner
must add their own before using SSH.

## Not run / not verified

- Physical installation on the old computer.
- Physical hardware configuration, firmware mode, disks, UUIDs, and
  bootloader choice.
- Remote deployment over SSH.
- VPS provisioning.
- Data storage/backup layout.

These require the physical machine or owner input and are intentionally left
as documented TODOs.

## Remaining tasks requiring the physical machine or owner input

- [ ] Confirm the physical machine's CPU architecture (`x86_64-linux` is
      provisional).
- [ ] Inspect firmware mode and choose systemd-boot (UEFI) or GRUB (BIOS).
- [ ] Inspect disks and confirm which disk/layout may be used.
- [ ] Generate and review `hosts/homeserver/hardware-configuration.nix` on the
      physical machine.
- [ ] Add the chosen bootloader to `hosts/homeserver/configuration.nix`.
- [ ] Supply the administrator username and SSH public key.
- [ ] Install with `nixos-install --flake ...#homeserver`.
- [ ] Verify physical networking, SSH, firewall, and boot after installation.
- [ ] Plan persistent data storage and backups.
- [ ] Add a VPS host only when a VPS is actually selected.
