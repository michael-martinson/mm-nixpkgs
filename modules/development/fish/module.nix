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
        # Abbreviations expand when you type space or enter, so the full command shows in history.
        # mkDefault: a machine can override any of them in programs.fish.shellAbbrs.
        shellAbbrs = lib.mapAttrs (_: lib.mkDefault) {
          # git
          g = "git";
          gst = "git status";
          ga = "git add";
          gaa = "git add --all";
          gc = "git commit";
          gcm = "git commit -m";
          gca = "git commit --amend";
          gd = "git diff";
          gds = "git diff --staged";
          gl = "git log --oneline --graph --decorate -20";
          gp = "git push";
          gpl = "git pull --ff-only";
          gsw = "git switch";
          gb = "git branch";
          gsta = "git stash";
          lg = "lazygit";

          # editor and multiplexer
          v = "nvim";
          zj = "zellij";
          za = "zellij attach";
          zls = "zellij list-sessions";

          # nix (nixos-rebuild --flake . uses the configuration named after the hostname)
          nrs = "sudo nixos-rebuild switch --flake .";
          nrb = "sudo nixos-rebuild boot --flake .";
          nrt = "sudo nixos-rebuild test --flake .";
          nfu = "nix flake update";
          nfc = "nix flake check";
          nb = "nix build";
          nd = "nix develop";
          ngc = "sudo nix-collect-garbage --delete-older-than 14d";

          # systemd
          sc = "sudo systemctl";
          scs = "systemctl status";
          scr = "sudo systemctl restart";
          scu = "systemctl --user";
          failed = "systemctl --failed";
          jf = "journalctl -f -u";
          jb = "journalctl -b -u";
          jfu = "journalctl --user -f -u";

          # network
          ipa = "ip -br -c addr";
          ports = "sudo ss -tulpn";
        };
      };
    }
    (mkIf config.services.tailscale.enable {
      # Accepted subnet routes win over the LAN route on Linux. Turn them off on the LAN
      # that the route covers (home), so LAN traffic goes directly and not through the router node.
      programs.fish.shellAbbrs = lib.mapAttrs (_: lib.mkDefault) {
        ts = "tailscale";
        tss = "tailscale status";
        tsp = "tailscale ping";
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
