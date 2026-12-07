/*
  Shared Zellij configuration: installs Zellij (including the desktop terminal
  app) and seeds ~/.config/zellij/config.kdl for the configured user if the
  file does not exist. The user owns the file after that.

  Standalone: set mm.dev.zellij.enable and username directly. Or let
  mm.user.enable turn this on via mkDefault.
*/
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    mkIf
    mkEnableOption
    mkOption
    types
    ;
  cfg = config.mm.dev.zellij;
  configFile = pkgs.writeText "zellij-config.kdl" cfg.configText;
  altAActions = {
    host = "FocusHostSession";
    guest = "FocusGuestSession";
  };
in
{
  options.mm.dev.zellij = {
    enable = mkEnableOption "shared Zellij configuration";

    username = mkOption {
      description = "The user that gets ~/.config/zellij/config.kdl.";
      type = types.nonEmptyStr;
    };

    altAFocus = mkOption {
      description = ''
        The session that Alt+a focuses. Use "host" on the machine that hosts
        nested sessions. Use "guest" on a machine that connects to them.
      '';
      type = types.enum [
        "host"
        "guest"
      ];
      default = "guest";
    };

    configText = mkOption {
      description = "Contents of ~/.config/zellij/config.kdl.";
      type = types.lines;
      default = builtins.replaceStrings [ "@altAAction@" ] [ altAActions.${cfg.altAFocus} ] (
        builtins.readFile ./config.kdl
      );
      defaultText = lib.literalExpression "the contents of ./config.kdl, with the Alt+a action from altAFocus";
    };
  };

  config = mkIf cfg.enable {
    users.users.${cfg.username}.packages = [ pkgs.zellij ];

    # Seed a writable copy only when the file does not exist. Rebuilds keep user edits.
    # Delete the file to get the current default again.
    systemd.tmpfiles.rules = [
      "d /home/${cfg.username}/.config 0755 ${cfg.username} users -"
      "d /home/${cfg.username}/.config/zellij 0755 ${cfg.username} users -"
      "C /home/${cfg.username}/.config/zellij/config.kdl 0644 ${cfg.username} users - ${configFile}"
    ];
  };
}
