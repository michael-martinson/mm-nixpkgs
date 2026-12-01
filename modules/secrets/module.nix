{ config, lib, ... }:
let
  inherit (lib) mkEnableOption mkOption types;
  cfg = config.mm.secrets;
in
{
  options.mm.secrets = with types; {
    enable = mkEnableOption "default secrets module";
    username = mkOption {
      type = str;
    };
    defaultSopsFile = mkOption {
      type = path;
    };
    secrets = mkOption {
      type = listOf str;
      default = [ ];
    };
  };
  config = {
    sops = {
      defaultSopsFile = cfg.defaultSopsFile;
      age.sshKeyPaths = [
        "/home/${cfg.username}/.ssh/id_ed25519"
        "/etc/ssh/ssh_host_ed25519_key"
      ];
      secrets = lib.attrsets.genAttrs cfg.secrets (_: { });
    };
  };
}
