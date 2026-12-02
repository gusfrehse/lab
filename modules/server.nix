{ pkgs, ... }:

{
  imports = [
    ./base.nix
    ./networking.nix
    ./ssh.nix
    ./admin.nix
    ./services/nginx.nix
    ./services/showletra.nix
  ];

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  environment.systemPackages = with pkgs; [
    git
    curl
    htop
    tmux
    vim
    rsync
    jq
    lsof
    ncdu
    dnsutils
    mtr
    tcpdump
  ];
}
