inputs:
let
  inherit (inputs.nixpkgs) lib;

  inherit (lib.fixedPoints) composeManyExtensions;

  inherit (lib.attrsets) filterAttrs;

  library = final: prev: {
    myLibrary = inputs.self.library;
  };

  zen = final: _prev: {
    zen-browser = inputs.zen-browser.packages.${final.stdenv.hostPlatform.system}.default;
  };

  # slack-cli plus its agent skill, which lives in the same repo.
  slack-cli = final: _prev: {
    slack-cli = inputs.slack-cli.packages.${final.stdenv.hostPlatform.system}.default.overrideAttrs (old: {
      postInstall = (old.postInstall or "") + ''
        mkdir -p $out/share/skills
        cp -r $src/.claude/skills/slack-cli $out/share/skills/
      '';
    });
  };

  disabledOverlays = [
  ];

  # Only *.nix files are overlays - a sibling file (a .lua config read via
  # builtins.readFile, say) is not one to import.
  localOverlays = composeManyExtensions (
    map (f: import ./${f}) (
      builtins.attrNames (
        filterAttrs (
          f: t:
          t == "regular"
          && f != "default.nix"
          && lib.hasSuffix ".nix" f
          && !(builtins.elem f disabledOverlays)
        ) (builtins.readDir ./.)
      )
    )
  );

  # Exposes every ../packages/<name>/package.nix as pkgs.<name> - add a
  # package by adding a folder, nothing to wire up here.
  packages =
    final: _prev:
    lib.filesystem.packagesFromDirectoryRecursive {
      callPackage = final.callPackage;
      directory = ../packages;
    };

  default = composeManyExtensions [
    localOverlays
    library
    zen
    slack-cli
    # packages - enable when we add another package
    inputs.pi.overlays.default
  ];
in
{
  inherit default;
}
