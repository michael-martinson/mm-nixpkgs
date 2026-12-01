# Add "osc777" to Zellij's host_notification_protocol so desktop notifications
# keep separate title and body fields in OSC 777 terminals (cmux, Ghostty, WezTerm).
_final: prev: {
  zellij-unwrapped = prev.zellij-unwrapped.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./zellij-osc777.patch ];
  });
}
