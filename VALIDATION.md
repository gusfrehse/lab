# Validation report

- Date: 2026-11-30
- Development environment: Nix with flakes
- Nix: 2.36.0
- Target system: `x86_64-linux`
- Selected release: NixOS 26.11 beta (`nixos-26.11`)

## Pinned release

`flake.lock` pins the only input to official `nixpkgs`:

```text
github:NixOS/nixpkgs/nixos-26.11
rev 8ffbc60b79e394393670d18a3c9a6b3d72aac6eb
```

The VM system closure built from this revision is
`26.11.20261130.8ffbc60 (Zokor)`.

The target machine was installed from `26.11beta506.113c61690ba6 (Zokor)`.
Applying the flake will update packages to the locked 26.11 beta revision.
26.11 is still beta; move to 26.11 stable when it is released.

## Commands executed

### 1. Update the pinned release

```bash
nix flake update
```

Result: the `nixpkgs` input moved from the previous 26.05 pin to
`8ffbc60b79e394393670d18a3c9a6b3d72aac6eb` (2026-11-30).

### 2. Check the flake

```bash
nix flake check --show-trace
```

Result: `all checks passed!`

New files (`modules/server.nix`, `hosts/homeserver/hardware-configuration.nix`,
and `hosts/_template/configuration.nix`) were `git add`ed first so the flake
could see them.

### 3. Build the physical host closure

```bash
nix build .#nixosConfigurations.homeserver.config.system.build.toplevel
```

Result: built `nixos-system-homeserver-26.11.20261130.8ffbc60`.

The first attempt failed because `mtr-tiny` is not a package name in this
nixpkgs revision. It was replaced with `mtr` (`mtr-0.96`), which is the
available package.

### 4. Build the VM

```bash
nix build .#nixosConfigurations.vm.config.system.build.vm
```

Result: exit 0, producing `result/bin/run-vm-vm`.

### 5. Launch the VM under QEMU

```bash
rm -f vm.qcow2
./result/bin/run-vm-vm
```

The VM uses the default direct kernel boot path (`virtualisation.useBootLoader`
and `useEFIBoot` are `false`), so QEMU boots the kernel/initrd directly and
mounts the host Nix store. The opt-in UEFI + systemd-boot path was not
exercised in this run.

Boot log excerpts:

```text
SeaBIOS (version rel-1.17.0-0-gb52ca86e094d-prebuilt.qemu.org)
Booting initrd of NixOS 26.11 (Zokor) (Initrd).
[  OK  ] Started Serial Getty on ttyS0.
<<< Welcome to NixOS 26.11.20261130.8ffbc60 (x86_64) - ttyS0 >>>
vm login:
[  OK  ] Started SSH Daemon.
[  OK  ] Started Nginx Web Server.
```

Inside the guest, `bootctl status` confirms direct boot:

```text
System:
Not booted with EFI
```

KVM was available and used (`-machine accel=kvm:tcg`, `/dev/kvm` present). The
VM is headless (`virtualisation.graphics = false`) and uses the serial console.

### 6. Verify services, networking, and firewall inside the guest

A temporary SSH key and a temporary `vmtest` administrator were added to the VM
configuration for this test only. They were removed from the final configuration
afterward.

The committed configuration forwards host loopback port `19090` to guest SSH
port `19090`. On the validation host an unrelated process already listened on
`19090`, so this run used host port `19190` for the SSH forward (guest still
`19090`). The `8080` and `8443` forwards were used as committed. The
configuration was reverted to `19090` and rebuilt after validation.

Commands run over SSH (`ssh -p 19190 vmtest@127.0.0.1`):

```text
hostname=vm
nixos_version=26.11.20261130.8ffbc60 (Zokor)
sshd=active/enabled
nginx=active/enabled
fail2ban=active/enabled
firewall=active/enabled
failed_units=0
serial_getty=active
experimental_features=fetch-tree flakes nix-command
eth0=10.0.2.15/24
```

Kernel command line (direct boot):

```text
console=ttyS0,115200n8 root=fstab loglevel=4 net.ifnames=0 lsm=landlock,yama,bpf
init=/nix/store/...-nixos-system-vm-26.11.20261130.8ffbc60/init
regInfo=/nix/.ro-store/...-closure-info/registration console=tty0 console=ttyS0,115200n8
```

Effective `sshd -T` settings:

```text
Port 19090
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
X11Forwarding no
AllowGroups wheel
```

Listening TCP sockets (no `443` listener until a TLS virtual host exists):

```text
LISTEN 0 128 0.0.0.0:19090 0.0.0.0:*
LISTEN 0 511 0.0.0.0:80    0.0.0.0:*
LISTEN 0 128 [::]:19090    [::]:*
LISTEN 0 511 [::]:80       [::]:*
```

Firewall rules (`sudo iptables -S`, backed by iptables-nft):

```text
-A nixos-fw -p tcp -m tcp --dport 80 -j nixos-fw-accept
-A nixos-fw -p tcp -m tcp --dport 443 -j nixos-fw-accept
-A nixos-fw -p tcp -m tcp --dport 19090 -j nixos-fw-accept
-A nixos-fw -p icmp -m icmp --icmp-type 8 -j nixos-fw-accept
-A nixos-fw-log-refuse -m pkttype ! --pkt-type unicast -j nixos-fw-refuse
-A nixos-fw-log-refuse -j nixos-fw-refuse
-A nixos-fw-refuse -j DROP
```

SSH (`19090`), HTTP (`80`), HTTPS (`443`), and ICMP echo are accepted; other
inbound traffic is dropped.

The Nginx default catch-all virtual host returned status `444` for a local HTTP
probe (`curl` reports an empty reply):

```text
curl: (52) Empty reply from server
http_code=000
curl_exit=52
```

The access log recorded the request in the configured `main` format:

```text
127.0.0.1 - - [30/Nov/2026:21:24:43 +0000] "GET / HTTP/1.1" 444 0 "-" "curl/8.23.0" "-" host="127.0.0.1" request_id=54e1f44da3b762da3e80d5ba557ded38 rt=0.000 uct=- uht=- urt=-
```

The error log was empty (0 bytes). The log files are `nginx:nginx` mode `0640`,
so they were read with `sudo`.

Fail2ban's default `sshd` jail was active:

```text
Status for the jail: sshd
|- Filter
|  |- Currently failed: 0
|  |- Total failed: 0
|  `- Journal matches: _SYSTEMD_UNIT=sshd.service + _COMM=sshd + _COMM=sshd-session
`- Actions
   |- Currently banned: 0
   |- Total banned: 0
   `- Banned IP list:
```

Negative authentication checks:

```text
root@127.0.0.1: Permission denied (publickey).
vmtest@127.0.0.1: Permission denied (publickey).
```

The first confirms root SSH login is disabled. The second confirms password
authentication is disabled.

Host-side forward checks:

```text
# curl http://127.0.0.1:8080/  (host -> guest :80, catch-all 444)
curl: (52) Empty reply from server
http_code=000 exit=52

# curl -k https://127.0.0.1:8443/  (host -> guest :443, no TLS listener yet)
curl: (35) Send failure: Broken pipe
http_code=000 exit=35
```

### 7. Rebuild the final configuration

The temporary key/account were removed (the VM config was restored to the
`change_me` placeholder key) and the host SSH forward was restored to `19090`.
The final configuration was then checked and rebuilt:

```bash
nix flake check --show-trace
nix build .#nixosConfigurations.vm.config.system.build.vm
```

Results: both commands exited 0. The final VM configuration has placeholder
administrator values, so SSH starts but no real login is possible until the
owner replaces `local.admin.username` and `local.admin.authorizedKeys`.

The temporary SSH key, `vm.qcow2`, and EFI variable file were removed.

## Not run / not verified

- In-place switch on the physical target. The target already runs NixOS
  26.11beta; the recommended path is `nixos-rebuild build`, `test`, then
  `switch` with `--flake`.
- Physical hardware behavior after switching: wired DHCP, removal of
  NetworkManager/XFCE, SSH on `19090`, and console access.
- The opt-in UEFI + systemd-boot VM boot path.
- Remote deployment over SSH.
- VPS provisioning.
- Data storage/backup layout.

## Remaining tasks requiring the physical machine or owner input

- [ ] Apply the flake to the target with `nixos-rebuild build/test/switch`.
- [ ] Verify physical networking, SSH, firewall, and boot after switching.
- [ ] Confirm console access and set a password for `gus` if desired.
- [ ] Audit old users and wheel membership after switching.
- [ ] Plan persistent data storage and backups.
- [ ] Move from 26.11 beta to 26.11 stable when released.
- [ ] Add a VPS host only when a VPS is actually selected.

## Nginx / Showletra migration (2026-12-01)

Implemented the nginx parity work and the initial Showletra systemd module.
The migration plan is recorded in `docs/nginx-migration-plan.md`.

Commands run:

```bash
nix flake check --show-trace
nix build .#nixosConfigurations.vm.config.system.build.vm
nix build .#nixosConfigurations.homeserver.config.system.build.toplevel
```

Results:

- `nix flake check --show-trace`: `all checks passed!`
- VM build: exit 0.
- Physical host closure: built
  `nixos-system-homeserver-26.11.20261130.8ffbc60`.
- Generated nginx configuration verified:
  - the default virtual host returns `301 http://coxadoi.do`;
  - `coxadoi.do` / `www.coxadoi.do` serve `/var/www/coxadoi.do` with
    `try_files` and an internal `/404.html`;
  - `showletra.coxadoi.do` proxies `/api/` to `127.0.0.1:3000` and `/` to
    `127.0.0.1:3001`, with WebSocket upgrade headers on `/api/`.
- Generated systemd units verified: `showletra-api`, `showletra-web`,
  `showletra-deploy`, and `showletra-restart`.

VM smoke test (`./result/bin/run-vm-vm`, host forward `127.0.0.1:8080`):

```text
Host: probe.invalid        -> 301 Location: http://coxadoi.do/
Host: coxadoi.do           -> 403 (empty /var/www/coxadoi.do in the VM)
Host: showletra.coxadoi.do -> 502 (Showletra is not deployed in the VM)
```

The `403` and `502` are expected: the static site repository and the Showletra
checkout do not exist in the VM.

Not verified yet:

- The first real Showletra deploy (`systemctl start showletra-deploy`), including
  Bun/native dependency behavior on NixOS;
- The static site repository clone into `/var/www/coxadoi.do`;
- HTTPS/ACME;
- Applying the configuration with `nixos-rebuild` on the physical target.
