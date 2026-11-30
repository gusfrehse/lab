# AGENTS.md — NixOS Self-Hosting Repository

## Repository structure

- Root: `flake.nix` + `flake.lock` at `/`
- Layout: `hosts/homeserver/`, `hosts/vm/`, `hosts/_template/`, `modules/server.nix`, `modules/base.nix`, `modules/networking.nix`, `modules/ssh.nix`, `modules/admin.nix`, `modules/services/nginx.nix`
- `flake.nix` declares `nixosConfigurations.homeserver` and `nixosConfigurations.vm`
- **Never** invent hardware details — `hardware-configuration.nix` is generated on the physical host and committed only after review

## Developer commands (development machine)

- Enable flakes: `experimental-features = nix-command flakes` in nix config
- Check flake: `nix flake check --show-trace`
- Build VM: `nix build .#nixosConfigurations.vm.config.system.build.vm`
- Launch VM: `./result/bin/run-vm-vm`
- Rebuild & launch: `nix build .#nixosConfigurations.vm.config.system.build.vm && ./result/bin/run-vm-vm`
- Stop VM: `Ctrl+C` or `systemctl poweroff` inside guest

## Git workflow

- **New files must be `git add`ed** before the flake can consume them, even if uncommitted
- Commit after `nix flake check` passes, not before

## VM test workflow

Verify these succeed:
- `nix flake check --show-trace` compiles without error
- VM builds: `nix build .#nixosConfigurations.vm.config.system.build.vm`
- VM boots to login prompt, correct hostname, SSH started, firewall allows local access (replace the placeholder `local.admin` key to log in over SSH)
- **Do not** claim physical hardware is verified by VM testing

## Physical installation

The current target is already installed; prefer an in-place switch:

```bash
sudo nixos-rebuild build --flake /path/to/repo#homeserver
sudo nixos-rebuild test --flake /path/to/repo#homeserver
sudo nixos-rebuild switch --flake /path/to/repo#homeserver
```

Use the official NixOS installer ISO for a new machine. Do not guess disk identifiers or run destructive commands without owner confirmation. Key steps:

1. Flash installer ISO, boot from USB
2. Inspect actual hardware (disks, firmware mode, NICs)
3. Partition/formatting only after explicit confirmation
4. `nixos-generate-config --root /mnt`
5. Copy `hosts/_template/` to `hosts/<name>/`, add the generated `hardware-configuration.nix`, and add the host to `flake.nix`
6. Install via flake: `nixos-install --flake /path/to/repo#<name>`

## Security & constraints

- **No plaintext secrets** in `.nix` files, Git, flake inputs, or command history
- Do not commit private keys, age keys, tokens, or unencrypted `.env` files
- `.gitignore` build outputs (`result`, VM disks, editor artifacts) — **do not** ignore `flake.lock`
- Router port forwarding is permitted for the services the owner chooses to expose (SSH, HTTP/HTTPS, and future services). Add each forwarded port deliberately and keep it documented
- Exposed SSH must stay key-only (`PasswordAuthentication = false`, `PermitRootLogin = "no"`) with `services.fail2ban.enable = true`
- Changing the SSH port is obscurity, not a security control; do not rely on it
- Internet-facing hosts must be kept patched (rebuild from an updated `nixpkgs` regularly)
- The target currently runs NixOS 26.11 beta; move to 26.11 stable when available
- Generation rollback does NOT restore service databases, media, or mutable application state

## Future VPS path (document only, not implemented)

- `hosts/vps/configuration.nix` and `hosts/vps/hardware-configuration.nix` when a VPS is selected
- Reuse common modules; define own boot, networking, storage, provider settings
- `nixos-anywhere` for initial remote provisioning (not daily rebuilds)
- `SOPS-Nix` for encrypted secrets when real requirements exist

## Deliverables (agent should produce)

1. Complete initial repo structure per spec
2. Readable `flake.nix` and committed `flake.lock`
3. Shared baseline modules + separate physical/VM host configs
4. VM that builds/boots under QEMU
5. `README.md` with prerequisites, structure, flake enable, Git staging, VM test commands, install steps, remote deployment, rollback notes, TODOs
6. Validation report of actually-run commands and results