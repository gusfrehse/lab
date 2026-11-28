{ ... }:

{
  services.nginx = {
    enable = true;

    recommendedOptimisation = true;
    recommendedGzipSettings = true;
    recommendedProxySettings = true;
    recommendedTlsSettings = true;

    serverTokens = false;
    logError = "/var/log/nginx/error.log warn";

    commonHttpConfig = ''
      log_format main '$remote_addr - $remote_user [$time_local] "$request" '
                      '$status $body_bytes_sent "$http_referer" '
                      '"$http_user_agent" "$http_x_forwarded_for" '
                      'host="$host" request_id=$request_id '
                      'rt=$request_time uct=$upstream_connect_time '
                      'uht=$upstream_header_time urt=$upstream_response_time';

      access_log /var/log/nginx/access.log main;
    '';

    virtualHosts."_" = {
      default = true;
      locations."/" = {
        return = "444";
      };
    };
  };

  networking.firewall.allowedTCPPorts = [ 80 443 ];
}
