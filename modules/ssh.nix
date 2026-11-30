{ ... }:

{
  services.openssh = {
    enable = true;
    openFirewall = true;
    ports = [ 19090 ];

    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      AllowGroups = [ "wheel" ];
    };
  };

  services.fail2ban.enable = true;
}
