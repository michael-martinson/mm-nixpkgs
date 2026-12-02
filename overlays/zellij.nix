# Upgrade Zellij to 0.46.1 with the built-in desktop terminal app (`zellij terminal`),
# desktop entry, icons, Attention Inbox, and OSC 7501 agent status tracking
# (removable once nixpkgs ships 0.46.1).
final: prev:
let
  inherit (final) lib stdenv;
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

    # Link system libcurl, libssh2, openssl, and sqlite rather than vendoring curl.
    postPatch = ''
      substituteInPlace Cargo.toml \
        --replace-fail ', "vendored_curl"' ""
    '';

    env = (old.env or { }) // {
      LIBSSH2_SYS_USE_PKG_CONFIG = 1;
      OPENSSL_NO_VENDOR = 1;
    };

    buildInputs =
      (old.buildInputs or [ ])
      ++ [
        final.libssh2
        final.sqlite
      ];

    postInstall =
      (old.postInstall or "")
      + lib.optionalString stdenv.hostPlatform.isLinux ''
        install -Dm644 assets/dev.zellij.Zellij.desktop -t $out/share/applications
        install -Dm644 assets/dev.zellij.Zellij.metainfo.xml -t $out/share/metainfo

        for size in 128 256 512 1024; do
          install -Dm644 zellij-utils/assets/icons/logo''${size}.png \
            $out/share/icons/hicolor/''${size}x''${size}/apps/dev.zellij.Zellij.png
        done
      '';

    postFixup =
      (old.postFixup or "")
      + lib.optionalString stdenv.hostPlatform.isLinux ''
        # winit/glutin and system font discovery load these libraries via dlopen.
        patchelf --add-rpath ${
          lib.makeLibraryPath [
            final.fontconfig
            final.libGL
            final.libx11
            final.libxcursor
            final.libxi
            final.libxkbcommon
            final.wayland
          ]
        } $out/bin/zellij
      '';
  });
}
