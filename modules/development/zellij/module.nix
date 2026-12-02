/*
  Shared Zellij configuration: installs Zellij (including the desktop terminal
  app) and seeds ~/.config/zellij/config.kdl for the configured user.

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
in
{
  options.mm.dev.zellij = {
    enable = mkEnableOption "shared Zellij configuration";

    username = mkOption {
      description = "The user that gets ~/.config/zellij/config.kdl.";
      type = types.nonEmptyStr;
    };

    configText = mkOption {
      description = "Contents of ~/.config/zellij/config.kdl.";
      type = types.lines;
      default = builtins.readFile ./config.kdl;
      defaultText = lib.literalExpression "the contents of ./config.kdl";
    };
  };

  config = mkIf cfg.enable {
    users.users.${cfg.username}.packages = [ pkgs.zellij ];

    # Writable copy replaced on rebuild so Zellij's Settings screen can edit it
    # while rebuilds keep machines in sync.
    systemd.tmpfiles.rules = [
      "d /home/${cfg.username}/.config 0755 ${cfg.username} users -"
      "d /home/${cfg.username}/.config/zellij 0755 ${cfg.username} users -"
      "r /home/${cfg.username}/.config/zellij/config.kdl"
      "C /home/${cfg.username}/.config/zellij/config.kdl 0644 ${cfg.username} users - ${configFile}"
    ];
  };
}
