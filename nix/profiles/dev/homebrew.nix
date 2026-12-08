# Development apps, on every machine. GUI apps are casks; CLI tools come
# from nixpkgs unless they need a tap or a faster release cycle
# (docs/packages.md).
{ ... }:

{
  homebrew = {
    casks = [
      # Browsers
      "brave-browser"
      "firefox"
      "google-chrome"

      # Productivity
      "alfred"
      "obsidian"
      "rectangle"

      # Passwords (pass-cli, below, reads the same vaults)
      "proton-pass"

      # Music
      "spotify"

      # Communication
      "signal"
      "slack"
      "whatsapp"

      # Networking (the homelab on a personal Mac)
      "tailscale-app"

      # Dictation (cloud transcription: audio goes to Wispr's servers)
      "wispr-flow"

      # Development
      "claude"
      "claude-code"
      "intellij-idea"
      "visual-studio-code"
      "ghostty"
    ];

    # CLI tools come from nixpkgs (packages.nix); these stay in Homebrew
    # for a reason given per entry.
    brews = [
      # Official taps, not in core Homebrew.
      # Flux CLI: tracks the cluster's controller releases, which stable
      # nixpkgs lags behind.
      "fluxcd/tap/flux"
      # Proton Pass CLI: brew owns updates (its own `pass-cli update` is
      # disabled under Homebrew); onActivation.upgrade picks up new versions.
      "protonpass/tap/pass-cli"

      # An AI coding tool that releases about weekly; stable nixpkgs lags.
      # (OpenSpec, which does too, comes from nixpkgs-unstable instead, built
      # together with its skills: nix/home/agent-workflow.nix.)
      "opencode"
    ];
  };
}
