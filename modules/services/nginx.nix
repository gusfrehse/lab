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

    virtualHosts = {
      # Unknown hosts are redirected to the canonical static site.
      "_" = {
        default = true;
        serverName = "_";
        locations."/".return = "301 http://coxadoi.do";
      };

      "coxadoi.do" = {
        serverName = "coxadoi.do";
        serverAliases = [ "www.coxadoi.do" ];
        root = "/var/www/coxadoi.do";
        extraConfig = ''
          error_page 404 /404.html;
        '';
        locations = {
          "/" = {
            index = "index.html";
            tryFiles = "$uri $uri/ =404";
          };
          "= /404.html" = {
            extraConfig = "internal;";
          };
        };
      };

      "showletra.coxadoi.do" = {
        serverName = "showletra.coxadoi.do";
        locations = {
          "/api/" = {
            proxyPass = "http://127.0.0.1:3000/";
            proxyWebsockets = true;
            extraConfig = ''
              proxy_read_timeout 3600s;
              proxy_send_timeout 3600s;
              client_max_body_size 10m;
            '';
          };
          "/" = {
            proxyPass = "http://127.0.0.1:3001";
          };
        };
      };
    };
  };

  # Mutable static content. The site itself is deployed from a separate git
  # repository and is not stored in the Nix store.
  systemd.tmpfiles.rules = [
    "d /var/www/coxadoi.do 0755 root root -"
  ];

  networking.firewall.allowedTCPPorts = [ 80 443 ];
}
