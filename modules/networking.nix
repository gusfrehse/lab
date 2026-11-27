{ ... }:

{
  # Wired home LAN: obtain an address from the local DHCP server.
  # No static address, DNS provider, or router changes are configured.
  networking.useDHCP = true;
}
