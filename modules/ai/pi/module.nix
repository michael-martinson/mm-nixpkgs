{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    mkIf
    mkOption
    mkEnableOption
    mkPackageOption
    mkMerge
    types
    attrsets
    ;
  inherit (config) sops;
  inherit (attrsets) optionalAttrs;
  cfg = config.mm.pi;

  extensionNames = builtins.attrNames (builtins.readDir ./extensions);

  gmailScopeUrls = {
    readonly = "https://www.googleapis.com/auth/gmail.readonly";
    modify = "https://www.googleapis.com/auth/gmail.modify";
    compose = "https://www.googleapis.com/auth/gmail.compose";
    settings = "https://www.googleapis.com/auth/gmail.settings.basic";
    labels = "https://www.googleapis.com/auth/gmail.labels";
  };

in
{
  options.mm.pi = {
    enable = mkEnableOption "Pi, the AI coding agent harness (pi.dev)";

    username = mkOption {
      description = "The user that gets Pi.";
      type = types.nonEmptyStr;
    };

    package = mkPackageOption pkgs "pi" { };

    models = {
      defaultProvider = mkOption {
        description = "settings.json defaultProvider - the startup AI provider.";
        type = types.nullOr types.str;
        default = null;
      };

      defaultModel = mkOption {
        description = "settings.json defaultModel - the startup model ID. Just the initial pick, switch anytime with /model.";
        type = types.nullOr types.str;
        default = null;
      };

      providerBaseUrls = mkOption {
        description = "models.json providers.<id>.baseUrl - routes a built-in provider through a proxy/gateway, keeping its own models and auth.";
        type = types.attrsOf types.str;
        default = { };
      };
    };

    slack = {
      enable = mkEnableOption "slack-cli and its skill, so pi can read Slack (run `slack-cli login` once)";
      package = mkPackageOption pkgs "slack-cli" { };
    };

    mcp = {
      enable = mkEnableOption "pi mcp.json file";
      gmail = {
        enable = mkEnableOption "gmail MCP server for pi";
        scopes = mkOption {
          description = ''
            Gmail access that pi asks for at sign-in.

            * readonly: read mail. 
            * modify: labels, trash, spam.
            * compose: drafts and sending. settings: create filters.
            * settings: create filter
            * labels: create and edit labels.
          '';
          type = types.listOf (types.enum (builtins.attrNames gmailScopeUrls));
          default = [ "readonly" ];
        };
      };
    };
  };

  config = mkIf cfg.enable (mkMerge [
    {
      environment.systemPackages = [ cfg.package ];

      environment.etc = lib.listToAttrs (
        map (name: {
          name = "mm-pi/extensions/${name}";
          value.source = ./extensions/${name};
        }) extensionNames
      );

      systemd.tmpfiles.rules = [
        "d /home/${cfg.username}/.pi 0755 ${cfg.username} users -"
        "d /home/${cfg.username}/.pi/agent 0755 ${cfg.username} users -"
        "d /home/${cfg.username}/.pi/agent/extensions 0755 ${cfg.username} users -"
      ]
      ++ map (
        name:
        "L+ /home/${cfg.username}/.pi/agent/extensions/mm-${name} - - - - /etc/mm-pi/extensions/${name}"
      ) extensionNames;
    }
    (mkIf cfg.slack.enable {
      environment.systemPackages = [ cfg.slack.package ];

      systemd.tmpfiles.rules = [
        "d /home/${cfg.username}/.agents 0755 ${cfg.username} users -"
        "d /home/${cfg.username}/.agents/skills 0755 ${cfg.username} users -"
        "L+ /home/${cfg.username}/.agents/skills/slack-cli - - - - ${cfg.slack.package}/share/skills/slack-cli"
      ];
    })
    (mkIf (cfg.models.defaultProvider != null || cfg.models.defaultModel != null) {
      # A real writable copy, not a symlink - Pi locks (mkdir) next to its
      # config files on some operations, which needs a writable directory.
      systemd.tmpfiles.rules = [
        "r /home/${cfg.username}/.pi/agent/settings.json"
        "C /home/${cfg.username}/.pi/agent/settings.json 0600 ${cfg.username} users - ${
          pkgs.writeText "settings.json" (
            builtins.toJSON (
              optionalAttrs (cfg.models.defaultProvider != null) { defaultProvider = cfg.models.defaultProvider; }
              // optionalAttrs (cfg.models.defaultModel != null) { defaultModel = cfg.models.defaultModel; }
            )
          )
        }"
      ];
    })
    (mkIf (cfg.models.providerBaseUrls != { }) {
      systemd.tmpfiles.rules = [
        "r /home/${cfg.username}/.pi/agent/models.json"
        "C /home/${cfg.username}/.pi/agent/models.json 0600 ${cfg.username} users - ${
          pkgs.writeText "models.json" (
            builtins.toJSON {
              providers = lib.mapAttrs (_name: baseUrl: { inherit baseUrl; }) cfg.models.providerBaseUrls;
            }
          )
        }"
      ];
    })
    (mkIf cfg.mcp.enable {
      sops.templates."pi-mcp.json" = {
        owner = cfg.username;
        content = builtins.toJSON {
          mcpServers =
            { }
            // optionalAttrs (cfg.mcp.gmail.enable) {
              gmail = {
                url = "https://gmailmcp.googleapis.com/mcp/v1";
                description = "Manage Gmail";
                oauth = {
                  clientId = sops.placeholder.gmail-mcp-client-id;
                  clientSecret = sops.placeholder.gmail-mcp-client-secret;
                  callbackPort = 8765;
                  scope = lib.concatStringsSep " " (map (name: gmailScopeUrls.${name}) cfg.mcp.gmail.scopes);
                };
              };
            };
        };
      };

      systemd.tmpfiles.rules = [
        "L+ /home/${cfg.username}/.pi/agent/mcp.json - - - - ${config.sops.templates."pi-mcp.json".path}"
      ];
    })
  ]);
}
