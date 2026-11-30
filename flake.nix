{
  description = "Michael Martinson's common Nix library, overlays, and modules";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=26.05";

    home-manager = {
      url = "github:nix-community/home-manager?ref=release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    pi = {
      url = "github:earendil-works/pi";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    slack-cli = {
      url = "git+ssh://git@ghe.anduril.dev/anduril/slack-cli";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    zen-browser = {
      url = "github:youwen5/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs: {
    library = import ./library inputs;
    devShells = import ./dev-shells inputs;
    legacyPackages = import ./legacy-packages inputs;
    overlays = import ./overlays inputs;
    nixosModules = (import ./modules inputs);
  };
}
