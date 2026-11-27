{ ... }:

{
  # Keep the installed system able to consume this same flake workflow.
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  # Headless home server: firewall on, no ports opened here.
  networking.firewall.enable = true;
}
