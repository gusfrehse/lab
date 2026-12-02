# NixOS Self-Hosting Repository

Reproducible, flake-based NixOS configuration for a home server. The result can
be developed and tested on any system with Nix and QEMU, and the same shared
modules are used by the physical host and the VM.

The configuration includes Nginx as the web server and reverse-proxy entry
point. It serves the static `coxadoi.do` site from `/var/www` and proxies
`showletra.coxadoi.do` to the Showletra API and web frontend. Showletra itself
is deployed from its own git repository and runs under systemd; see
[Showletra](#showletra) below.

## Repository structure

```text
.
├── flake.nix                         # flake inputs and nixosConfigurations
├── flake.lock                        # pinned nixpkgs (commit this file)
├── README.md
├── VALIDATION.md                     # commands actually run and their results
├── docs/
│   └── nginx-migration-plan.md       # plan for the nginx/Showletra migration
├── .gitignore
│
├── hosts/
│   ├── homeserver/
│   │   ├── configuration.nix         # physical host: boot, admin, host settings
│   │   └── hardware-configuration.nix # generated on the physical machine
│   ├── vm/
│   │   └── configuration.nix         # QEMU VM; imports qemu-vm, no physical hardware
│   └── _template/
│       └── configuration.nix         # copy for a new machine
│
└── modules/
    ├── server.nix                    # shared server profile: imports all modules below
    ├── base.nix                      # Nix flakes support + firewall
    ├── networking.nix                # DHCP for a wired home LAN
    ├── ssh.nix                       # OpenSSH, key-only, root login disabled
    ├── admin.nix                     # configurable administrator account
    └── services/
        ├── nginx.nix                 # web server, virtual hosts, access logs
        ├── showletra.nix             # Showletra API/web systemd services
        └── README.md                 # service-module conventions
```

Each host imports `modules/server.nix`, which bundles the baseline and service
modules. The VM imports the same profile as the physical host for parity.
Host-specific settings stay in `hosts/<name>/configuration.nix`.

## Flake and pinned release

- Input: `github:NixOS/nixpkgs/nixos-26.11`
- The target machine runs NixOS 26.11 beta, so the flake follows
  `nixos-26.11` to match the installed system. 26.11 is still beta; move to
  26.11 stable when it is released.
- Target system: `x86_64-linux`, verified on the target.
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

## Administrator access

The physical host is configured for user `gus` with the owner's SSH public key.
The VM keeps `change_me` placeholder values so it can be tested before a real
key is added.

```nix
local.admin.username = "gus";
local.admin.authorizedKeys = [
  "ssh-ed25519 AAAA... gus@host"
];
```

For a new machine, copy `hosts/_template/configuration.nix` and replace the
placeholders. The matching private key stays off the repository and out of the
Nix store.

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
the guest: `19091`→SSH `19090`, `80`→HTTP `80`, and `443`→HTTPS `443`.

Ports 80 and 443 are privileged. Stop any host web server already using them,
then either run QEMU as root (not recommended) or allow your user to bind
privileged ports on the development host:

```bash
sudo sysctl -w net.ipv4.ip_unprivileged_port_start=80
```

To persist the setting, write it to a sysctl configuration file and reload.

After changing the configuration, rebuild and relaunch:

```bash
nix build .#nixosConfigurations.vm.config.system.build.vm
./result/bin/run-vm-vm
```

Removing `vm.qcow2` is optional. It discards the VM's mutable state, including
deployed services and databases, so keep it to preserve Showletra data and the
static site. Delete it only when you intentionally want a clean disk.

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
   ssh -p 19091 youruser@localhost
   ```

   Use `-i /path/to/private-key` if the key is not in your SSH agent/default
   location.

The NixOS firewall allows guest ports 19090, 80, and 443. QEMU forwards host
loopback ports `19091`→`19090` (SSH), `80`→`80` (HTTP), and `443`→`443`
(HTTPS). All forwards bind to `127.0.0.1`, so only the host can reach them.
HTTPS is only useful once a TLS virtual host exists.

### Browser testing against the VM

The VM uses the same HTTP/HTTPS ports as production, so URLs do not need a
port. Add only the IPv4 loopback entries:

```text
127.0.0.1 coxadoi.do
127.0.0.1 showletra.coxadoi.do
```

Then open:

```text
http://coxadoi.do/
http://showletra.coxadoi.do/
```

Do not add `::1` entries for this test: QEMU forwards only on `127.0.0.1`, so
an IPv6 connection attempt cannot reach the VM.

## Nginx

`modules/services/nginx.nix` provides:

- recommended optimisation, gzip, proxy, and TLS settings are enabled;
- `server_tokens` is disabled;
- the default catch-all virtual host redirects unknown hosts to
  `http://coxadoi.do` with status `301`;
- `coxadoi.do` and `www.coxadoi.do` serve static content from
  `/var/www/coxadoi.do`, with `index.html`, a custom internal `404.html`, and
  `try_files`;
- `showletra.coxadoi.do` proxies `/api/` to `http://127.0.0.1:3000/` (prefix
  stripped) and `/` to `http://127.0.0.1:3001`;
- `/api/` enables WebSocket upgrades and long proxy timeouts for
  `/api/join/:room`;
- TLS defaults are enabled for future virtual hosts, but no certificate or TLS
  listener is configured yet;
- TCP ports 80 and 443 are opened in the NixOS firewall; router forwarding is
  managed outside this repository (see `AGENTS.md` for the exposure policy);
- access logs use a `main` format at `/var/log/nginx/access.log`, including
  request timing, upstream timing, host, and request ID;
- error logs go to `/var/log/nginx/error.log` at `warn` or higher;
- NixOS logrotate rotates both logs.

NixOS listens on IPv4 and IPv6, and its global `client_max_body_size` default is
10m. No monitoring stack is installed. Future monitoring can read these logs or
add a localhost-only status page or exporter when needed.

## Static site

`/var/www/coxadoi.do` is intentionally mutable and is **not** stored in the
Nix store. The site lives in a separate git repository:

1. Create the repository and push the contents of `/var/www/coxadoi.do`.
2. Clone it on the target:

   ```bash
   sudo git clone <site-repo-url> /var/www/coxadoi.do
   ```

   NixOS creates the directory with a `tmpfiles` rule; remove the empty
   directory first if the clone refuses to use it.

3. Update it with:

   ```bash
   sudo git -C /var/www/coxadoi.do pull --ff-only
   ```

Back up `/var/www/coxadoi.do` separately. A NixOS generation rollback does not
restore static content.

## Showletra

Showletra is a separate Bun monorepo (`gusfrehse/showletra`) with a Bun API on
port 3000 and a Next.js frontend on port 3001. It is enabled per host:

```nix
local.showletra.enable = true;
```

The module `modules/services/showletra.nix` provides:

- a `showletra` system user/group;
- a git checkout at `/srv/showletra` and persistent state at
  `/var/lib/showletra` (SQLite database `showletra.db`);
- `showletra-api.service` and `showletra-web.service`, which are skipped until
  the checkout and build artifacts exist;
- `showletra-deploy.service`, a manual oneshot that pulls, installs, builds,
  and restarts the services.

The dedicated user is deliberate. Showletra is internet-facing through nginx,
and the admin account is in `wheel` with passwordless sudo, so running the app
as the admin would turn an app compromise into root.

The `showletra` repository is public, so the deploy service clones it over
HTTPS without credentials. Run:

```bash
sudo systemctl start showletra-deploy
```

If the repository ever becomes private again, add deploy credentials at that
point; do not preconfigure them now.

The deploy service runs as the unprivileged `showletra` user and builds with:

```text
NEXT_PUBLIC_SERVER_URL=showletra.coxadoi.do/api
NEXT_PUBLIC_HTTP_PROTOCOL=http
NEXT_PUBLIC_WS_PROTOCOL=ws
```

When TLS is added, change `local.showletra.httpProtocol` to `https` and
`wsProtocol` to `wss`, redeploy, and add the ACME configuration. Back up
`/var/lib/showletra/showletra.db` separately; rollback does not restore it.

## Applying to the existing machine

The repository includes the target machine's
`hosts/homeserver/hardware-configuration.nix` and is installable as-is. The
target is a UEFI machine with systemd-boot, one rotational disk, ext4 root, vfat
`/boot`, and swap.

On the target:

1. Back up the old configuration:

   ```bash
   sudo cp -a /etc/nixos /etc/nixos.bak-$(date +%F)
   ```

2. Clone the repository:

   ```bash
   git clone <remote-url> /home/gus/homeserver
   cd /home/gus/homeserver
   ```

3. Check and build:

   ```bash
   nix flake check --show-trace
   sudo nixos-rebuild build --flake /home/gus/homeserver#homeserver
   ```

4. Test before making it permanent:

   ```bash
   sudo nixos-rebuild test --flake /home/gus/homeserver#homeserver
   ```

   This stops NetworkManager, starts wired DHCP, removes the XFCE desktop, and
   moves SSH to port `19090`. Keep console access while testing.

5. From another machine, verify the new SSH and HTTP behavior:

   ```bash
   ssh -p 19090 gus@<target-ip>
   curl -sS -o /dev/null -w '%{http_code}\n' http://<target-ip>/
   ```

6. Make it the boot default:

   ```bash
   sudo nixos-rebuild switch --flake /home/gus/homeserver#homeserver
   sudo reboot
   ```

7. After reboot, verify services, firewall, and boot:

   ```bash
   systemctl status sshd nginx fail2ban
   ss -tlnp | grep -E ':19090|:80|:443'
   sudo iptables -S
   sudo nix-env --list-generations --profile /nix/var/nix/profiles/system
   ```

   Set a console password if needed with `sudo passwd gus`. SSH uses the key;
   the password is for the physical console.

8. If anything breaks, select the previous generation in systemd-boot or run
   `sudo nixos-rebuild switch --rollback`.

## Clean install on a new machine

The repository is also a template for a fresh install. The current target is
already installed; these steps are for a future machine.

1. Download and flash the official NixOS installer ISO.
2. Boot from the USB installer and inspect the actual hardware: architecture,
   firmware mode, disks, and NICs.
3. Confirm the target disk may be erased, then partition and format it. Mount
   the filesystems at `/mnt`.
4. Generate the hardware configuration:

   ```bash
   nixos-generate-config --root /mnt
   ```

5. Copy `hosts/_template/` to `hosts/<name>/`, put the generated
   `hardware-configuration.nix` there, and review it.
6. Add the host to `flake.nix` as a new `nixosConfigurations.<name>` entry.
7. Add the matching bootloader and administrator key to the new host config.
   Do not guess the firmware mode or disk device.
8. Make the repository available in the installer and install:

   ```bash
   nixos-install --flake /path/to/repo#<name>
   ```

9. Reboot and verify local login, networking, SSH, firewall, and boot.

Never run `mkfs`, `wipefs`, or other destructive storage commands without
first identifying the target disk and obtaining explicit owner confirmation.
This repository does not contain ready-to-run destructive disk commands or
guessed device names/UUIDs.

### Physical host TODOs

- [x] Verify the target is `x86_64-linux`.
- [x] Inspect firmware mode and choose systemd-boot (UEFI).
- [x] Inspect disks and confirm the intended disk/layout.
- [x] Generate and review `hardware-configuration.nix` on the target.
- [x] Supply the administrator username (`gus`) and SSH public key.
- [ ] Plan persistent data storage and backups.
- [ ] Move from 26.11 beta to 26.11 stable when released.

## Remote deployment (future, not tested here)

After the target is reachable over SSH on port `19090`, use the
`nixos-rebuild` installed on the NixOS host:

```bash
ssh -p 19090 gus@server-address
sudo nixos-rebuild switch --flake /path/to/repo#homeserver
```

Alternatively, copy the repository to the host and run the same command there.
If deployment from a non-NixOS development machine becomes a real requirement,
decide explicitly whether to add a deployment helper from official nixpkgs.
Prefer SSH key authentication and least privilege. This workflow has not been
tested yet.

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
- 26.11 is a beta release; move to 26.11 stable when it is available.
- The target disk is rotational, so `fstrim` is intentionally not enabled.
- Firewall is enabled; SSH (`19090`) and the Nginx HTTP/HTTPS ports (`80`/`443`)
  are opened.
- `fail2ban` is enabled for SSH.
- Router port forwarding is permitted for the services the owner chooses to
  expose (SSH, HTTP/HTTPS, and future services). Add each forwarded port
  deliberately and keep it documented. Changing the SSH port is obscurity, not
  a security control.
- Nginx serves the static `coxadoi.do` site and proxies Showletra. Showletra
  runtime state (`/var/lib/showletra/showletra.db`) and the static site
  (`/var/www/coxadoi.do`) are mutable data and must be backed up separately.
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
