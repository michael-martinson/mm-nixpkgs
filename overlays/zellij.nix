# Upgrade Zellij to 0.46.1 (Attention Inbox + OSC 7501 agent status) and patch
# host_notification_protocol to support and default to "osc777" for non-Kitty terminals.
final: prev:
let
  version = "0.46.1";
  src = final.fetchFromGitHub {
    owner = "zellij-org";
    repo = "zellij";
    tag = "v${version}";
    hash = "sha256-sLH3ox4DY6JkrQAaI8IxnA7or1458gF4nEKBuPuQPI8=";
  };
in
{
  zellij-unwrapped = prev.zellij-unwrapped.overrideAttrs (old: {
    inherit version src;

    cargoDeps = final.rustPlatform.fetchCargoVendor {
      inherit src;
      name = "zellij-unwrapped-${version}-vendor";
      hash = "sha256-qkXg4Vt+x3r1zka5htPtlO28B6bh+oiKGsinCdBASFA=";
    };

    # Strip vendored_curl (link system libcurl so installCheckPhase passes) and
    # the desktop GUI terminal feature (not needed for headless/SSH multiplexing).
    postPatch = ''
      substituteInPlace Cargo.toml \
        --replace-fail ', "vendored_curl"' "" \
        --replace-fail ', "terminal"' ""
    '';

    patches = (old.patches or [ ]) ++ [ ./zellij-osc777.patch ];
  });
}
