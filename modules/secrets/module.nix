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
    secrets = mkOption {
      type = listOf str;
      default = [ ];
    };
  };
  config = {
    sops = {
      defaultSopsFile = ../../secrets/secrets.yaml;
      age.sshKeyPaths = [ "/home/${cfg.username}/.ssh/id_ed25519" ];
      secrets = lib.attrsets.genAttrs cfg.secrets (_: { });
    };
  };
}
