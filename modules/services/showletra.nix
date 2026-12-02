{ config, lib, pkgs, ... }:

let
  cfg = config.local.showletra;
in
{
  options.local.showletra = {
    enable = lib.mkEnableOption "Showletra API and web frontend";

    user = lib.mkOption {
      type = lib.types.str;
      default = "showletra";
      description = "System user that runs Showletra.";
    };

    group = lib.mkOption {
      type = lib.types.str;
      default = "showletra";
      description = "System group that runs Showletra.";
    };

    packageDir = lib.mkOption {
      type = lib.types.str;
      default = "/srv/showletra";
      description = "Location of the Showletra git checkout.";
    };

    stateDir = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/showletra";
      description = "Persistent state directory, including the SQLite database.";
    };

    repositoryUrl = lib.mkOption {
      type = lib.types.str;
      default = "https://github.com/gusfrehse/showletra.git";
      description = "Public git remote used by the deploy service.";
    };

    domain = lib.mkOption {
      type = lib.types.str;
      default = "showletra.coxadoi.do";
      description = "Public hostname used by the web frontend.";
    };

    httpProtocol = lib.mkOption {
      type = lib.types.str;
      default = "http";
      description = "Protocol baked into the frontend build. Change to https with TLS.";
    };

    wsProtocol = lib.mkOption {
      type = lib.types.str;
      default = "ws";
      description = "WebSocket protocol baked into the frontend build. Change to wss with TLS.";
    };
  };

  config = lib.mkIf cfg.enable {
    # Run the internet-facing app as a dedicated unprivileged user. The admin
    # account is in wheel with passwordless sudo, so running the app as the
    # admin would turn an app compromise into root.
    users.groups.${cfg.group} = { };

    users.users.${cfg.user} = {
      isSystemUser = true;
      group = cfg.group;
      home = cfg.stateDir;
      createHome = true;
      shell = "${pkgs.bash}/bin/bash";
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.packageDir} 0755 ${cfg.user} ${cfg.group} -"
      "d ${cfg.stateDir} 0750 ${cfg.user} ${cfg.group} -"
    ];

    systemd.services.showletra-api = {
      description = "Showletra API server";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      unitConfig.ConditionPathExists = "${cfg.packageDir}/apps/api/index.ts";
      serviceConfig = {
        Type = "simple";
        User = cfg.user;
        Group = cfg.group;
        WorkingDirectory = cfg.stateDir;
        ExecStart = "${pkgs.bun}/bin/bun run ${cfg.packageDir}/apps/api/index.ts";
        Environment = [
          "NODE_ENV=production"
          "HOME=${cfg.stateDir}"
        ];
        Restart = "on-failure";
        RestartSec = 5;
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectHome = true;
        ProtectSystem = "strict";
        ReadWritePaths = [ cfg.stateDir ];
      };
    };

    systemd.services.showletra-web = {
      description = "Showletra web frontend";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      unitConfig.ConditionPathExists = "${cfg.packageDir}/apps/web/.next/BUILD_ID";
      serviceConfig = {
        Type = "simple";
        User = cfg.user;
        Group = cfg.group;
        WorkingDirectory = "${cfg.packageDir}/apps/web";
        ExecStart = "${pkgs.bun}/bin/bun run start";
        Environment = [
          "NODE_ENV=production"
          "HOME=${cfg.stateDir}"
          "NEXT_TELEMETRY_DISABLED=1"
          "NEXT_PUBLIC_SERVER_URL=${cfg.domain}/api"
          "NEXT_PUBLIC_HTTP_PROTOCOL=${cfg.httpProtocol}"
          "NEXT_PUBLIC_WS_PROTOCOL=${cfg.wsProtocol}"
        ];
        Restart = "on-failure";
        RestartSec = 5;
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectHome = true;
        ProtectSystem = "strict";
        ReadWritePaths = [ cfg.stateDir cfg.packageDir ];
      };
    };

    # Manual deploy: sudo systemctl start showletra-deploy
    # The restart unit runs after a successful deploy because the deploy
    # service itself runs as the unprivileged Showletra user.
    systemd.services.showletra-deploy = {
      description = "Deploy Showletra from git";
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      unitConfig.OnSuccess = [ "showletra-restart.service" ];
      path = [ pkgs.git pkgs.bun pkgs.coreutils ];
      serviceConfig = {
        Type = "oneshot";
        User = cfg.user;
        Group = cfg.group;
        WorkingDirectory = cfg.packageDir;
        Environment = [
          "HOME=${cfg.stateDir}"
          "NEXT_TELEMETRY_DISABLED=1"
          "NEXT_PUBLIC_SERVER_URL=${cfg.domain}/api"
          "NEXT_PUBLIC_HTTP_PROTOCOL=${cfg.httpProtocol}"
          "NEXT_PUBLIC_WS_PROTOCOL=${cfg.wsProtocol}"
        ];
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectHome = true;
        ProtectSystem = "strict";
        ReadWritePaths = [ cfg.packageDir cfg.stateDir ];
      };
      script = ''
        set -eu

        if [ ! -d .git ]; then
          ${pkgs.git}/bin/git clone ${lib.escapeShellArg cfg.repositoryUrl} .
        else
          ${pkgs.git}/bin/git pull --ff-only
        fi

        ${pkgs.bun}/bin/bun install --frozen-lockfile
        cd apps/web
        ${pkgs.bun}/bin/bun run build
      '';
    };

    systemd.services.showletra-restart = {
      description = "Restart Showletra after a successful deploy";
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${pkgs.systemd}/bin/systemctl restart showletra-api.service showletra-web.service";
      };
    };
  };
}
