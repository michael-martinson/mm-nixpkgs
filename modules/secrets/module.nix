{ config, lib, ... }:
let
  inherit (lib)
    mkEnableOption
    mkOption
    types
    mergeAttrsList
    attrsets
    ;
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
      type = listOf (oneOf [
        str
        attrs
      ]);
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
      secrets =
        let
          defaultKeys = attrsets.genAttrs (builtins.filter builtins.isString cfg.secrets) (_: { });
          moreSecrets = mergeAttrsList (builtins.filter builtins.isAttrs cfg.secrets);
        in
        defaultKeys // moreSecrets;
    };
  };
}
