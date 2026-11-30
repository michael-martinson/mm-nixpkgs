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

  # Wrapped only if authTokenCommand is set - exports the resolved token as
  # an env var fresh on every launch (the SDK reads it directly, bypassing
  # auth.json entirely - see authTokenCommand's description for why).
  effectivePackage =
    if cfg.authTokenCommand == null then
      cfg.package
    else
      pkgs.symlinkJoin {
        name = "pi-with-auth-token";
        paths = [ cfg.package ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/pi --run 'export ${cfg.authTokenEnvVar}="$(${lib.concatStringsSep " " cfg.authTokenCommand})"'
        '';
      };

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

    authTokenCommand = mkOption {
      description = "Command that prints a bearer token, exported as authTokenEnvVar fresh on every Pi launch (bypasses auth.json, which has no short-lived-token credential type).";
      type = types.nullOr (types.listOf types.str);
      default = null;
    };

    authTokenEnvVar = mkOption {
      description = "Env var authTokenCommand's resolved token is exported as.";
      type = types.str;
      default = "ANTHROPIC_AUTH_TOKEN";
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
      environment.systemPackages = [ effectivePackage ];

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
    (mkIf (cfg.defaultProvider != null || cfg.defaultModel != null) {
      # A real writable copy, not a symlink - Pi locks (mkdir) next to its
      # config files on some operations, which needs a writable directory.
      systemd.tmpfiles.rules = [
        "r /home/${cfg.username}/.pi/agent/settings.json"
        "C /home/${cfg.username}/.pi/agent/settings.json 0600 ${cfg.username} users - ${pkgs.writeText "settings.json" (
          builtins.toJSON (
            optionalAttrs (cfg.defaultProvider != null) { defaultProvider = cfg.defaultProvider; }
            // optionalAttrs (cfg.defaultModel != null) { defaultModel = cfg.defaultModel; }
          )
        )}"
      ];
    })
    (mkIf (cfg.providerBaseUrls != { }) {
      systemd.tmpfiles.rules = [
        "r /home/${cfg.username}/.pi/agent/models.json"
        "C /home/${cfg.username}/.pi/agent/models.json 0600 ${cfg.username} users - ${pkgs.writeText "models.json" (
          builtins.toJSON {
            providers = lib.mapAttrs (_name: baseUrl: { inherit baseUrl; }) cfg.providerBaseUrls;
          }
        )}"
      ];
    })
    (mkIf (cfg.authTokenCommand != null) {
      # An orphaned auth.json credential would override authTokenEnvVar -
      # Pi passes a stored credential straight to the SDK instead of
      # falling back to the ambient environment.
      systemd.tmpfiles.rules = [ "r /home/${cfg.username}/.pi/agent/auth.json" ];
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
