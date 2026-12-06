/*
  The shared fish shell config (./fish-shell-init.fish): prompt, greeting,
  and right-prompt status. `programs.fish` is a system-wide NixOS option,
  not per-user, so there is no username here - anyone using fish on the
  machine gets this shellInit.

  Standalone: set mm.dev.fish.enable directly. Or let mm.user.enable turn this
  on for you (mkDefault, so setting mm.dev.fish.enable yourself still wins).
*/
{
  config,
  lib,
  ...
}:
let
  inherit (lib)
    mkIf
    mkEnableOption
    mkOption
    types
    mkMerge
    ;
  cfg = config.mm.dev.fish;
in
{
  options.mm.dev.fish = {
    enable = mkEnableOption "the shared fish shell config";

    shellInit = mkOption {
      description = "fish shellInit contents.";
      type = types.lines;
      default = builtins.readFile ./fish-shell-init.fish;
      defaultText = lib.literalExpression "the contents of ./fish-shell-init.fish";
    };

    useHomeManager = mkEnableOption "use home manager to set fish configs";
  };

  config = mkIf cfg.enable (mkMerge [
    {
      programs.fish = {
        enable = true;
        shellInit = cfg.shellInit;
      };
    }
    (mkIf config.services.tailscale.enable {
      # Accepted subnet routes win over the LAN route on Linux. Turn them off on the LAN
      # that the route covers (home), so LAN traffic goes directly and not through the router node.
      programs.fish.shellAbbrs = {
        ts-away = "sudo tailscale set --accept-routes=true";
        ts-home = "sudo tailscale set --accept-routes=false";
      };
    })
    (mkIf cfg.useHomeManager {
      mm.user.homeManager.config = {
        xdg.configFile."fish/functions".source = ./functions;
      };
    })
    (mkIf (!cfg.useHomeManager) {

    })
  ]);
}
