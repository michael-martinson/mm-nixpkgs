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

    # Omit vendored_curl (link system libcurl) and desktop GUI terminal feature
    # (not needed for headless/SSH multiplexing and avoids GUI dlopen deps).
    postPatch = "";
    buildNoDefaultFeatures = true;
    buildFeatures = [
      "plugins_from_target"
      "web_server_capability"
    ];

    patches = (old.patches or [ ]) ++ [ ./zellij-osc777.patch ];
  });
}
