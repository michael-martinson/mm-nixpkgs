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

  mcpServers =
    (removeAttrs cfg.mcp [ "presets" ])
    // optionalAttrs cfg.mcp.presets.gmail.enable {
      gmail = {
        url = "https://gmailmcp.googleapis.com/mcp/v1";
        description = "Manage Gmail";
        oauth = {
          clientId = cfg.mcp.presets.gmail.clientId;
          clientSecret = cfg.mcp.presets.gmail.clientSecret;
          callbackPort = 8765;
          scope = lib.concatStringsSep " " (map (name: gmailScopeUrls.${name}) cfg.mcp.presets.gmail.scopes);
        };
      };
    };

  defaultSettings = {
    defaultTools = [ "+codemode" ];
    notices.cacheMisses = true;
  };

  settings = lib.recursiveUpdate (
    defaultSettings
    // optionalAttrs (cfg.models.defaultProvider != null) {
      defaultProvider = cfg.models.defaultProvider;
    }
    // optionalAttrs (cfg.models.defaultModel != null) { defaultModel = cfg.models.defaultModel; }
  ) cfg.settings;

  settingsFile = pkgs.writeText "pi-settings.json" (builtins.toJSON settings);

in
{
  options.mm.pi = {
    enable = mkEnableOption "Pi, the AI coding agent harness (pi.dev)";

    username = mkOption {
      description = "The user that gets Pi.";
      type = types.nonEmptyStr;
    };

    package = mkPackageOption pkgs "pi" { };

    clipboardOsc52 = mkOption {
      description = ''
        Also send copied text to the terminal as OSC 52 (PI_CLIPBOARD_OSC52=1), so it reaches
        the clipboard of the machine you type on. Pi does this over SSH by default, but not in a
        multiplexer session (e.g. Zellij) started locally and attached over SSH later: that
        session has no SSH variables. Harmless locally: Pi still writes the local clipboard first.
      '';
      type = types.bool;
      default = true;
    };

    settings = mkOption {
      description = ''
        Extra settings merged over the defaults (defaultTools = [ "+codemode" ],
        notices.cacheMisses = true) and seeded into ~/.pi/agent/settings.json
        when the file does not exist yet. Pi owns the file afterward so
        interactive changes survive rebuilds.
      '';
      type = (pkgs.formats.json { }).type;
      default = { };
    };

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

      providers = mkOption {
        description = "models.json providers.<id> entries for custom or proxied providers.";
        type = types.attrsOf (pkgs.formats.json { }).type;
        default = { };
      };
    };

    mcp = mkOption {
      description = ''
        MCP servers for ~/.pi/agent/mcp.json. Every attribute except `presets` is an
        mcp.json mcpServers entry: `mcp.<name> = { url = ...; }`.
        Values can use sops placeholders.
      '';
      default = { };
      type = types.submodule {
        freeformType = (pkgs.formats.json { }).type;
        options = {
          presets = {
            gmail = {
              enable = mkEnableOption "gmail MCP server for pi";
              clientId = mkOption {
                description = "OAuth client ID.";
                type = types.nonEmptyStr;
              };
              clientSecret = mkOption {
                description = "OAuth client secret.";
                type = types.nonEmptyStr;
              };
              scopes = mkOption {
                description = ''
                  Gmail access that pi asks for at sign-in.

                  * readonly: read mail.
                  * modify: labels, trash, spam.
                  * compose: drafts and sending.
                  * settings: create filters.
                  * labels: create and edit labels.
                '';
                type = types.listOf (types.enum (builtins.attrNames gmailScopeUrls));
                default = [ "readonly" ];
              };
            };
          };
        };
      };
    };
  };

  config = mkIf cfg.enable (mkMerge [
    {
      environment.systemPackages = [ cfg.package ];
      environment.sessionVariables = optionalAttrs cfg.clipboardOsc52 { PI_CLIPBOARD_OSC52 = "1"; };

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
        "C /home/${cfg.username}/.pi/agent/settings.json 0600 ${cfg.username} users - ${settingsFile}"
      ]
      ++ map (
        name:
        "L+ /home/${cfg.username}/.pi/agent/extensions/mm-${name} - - - - /etc/mm-pi/extensions/${name}"
      ) extensionNames;
    }
    (mkIf (cfg.models.providers != { }) {
      systemd.tmpfiles.rules = [
        "r /home/${cfg.username}/.pi/agent/models.json"
        "C /home/${cfg.username}/.pi/agent/models.json 0600 ${cfg.username} users - ${
          pkgs.writeText "models.json" (
            builtins.toJSON {
              providers = cfg.models.providers;
            }
          )
        }"
      ];
    })
    (mkIf (mcpServers != { }) {
      sops.templates."pi-mcp.json" = {
        owner = cfg.username;
        content = builtins.toJSON {
          inherit mcpServers;
        };
      };

      systemd.tmpfiles.rules = [
        "L+ /home/${cfg.username}/.pi/agent/mcp.json - - - - ${config.sops.templates."pi-mcp.json".path}"
      ];
    })
  ]);
}
