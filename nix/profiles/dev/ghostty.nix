# Ghostty, the terminal (a cask, homebrew.nix): its config,
# ~/.config/ghostty/config, a read-only store symlink. Edit it here, not
# through Ghostty's Settings menu.
#
# No font-family: Ghostty embeds JetBrains Mono and the Nerd Font symbols,
# so a patched Nerd Font adds nothing.
{ ... }:

{
  programs.ghostty = {
    enable = true;
    # The app comes from the cask; one tool, one source.
    package = null;

    settings = {
      # Follows the macOS light/dark setting.
      theme = "light:Catppuccin Latte,dark:Catppuccin Mocha";
      font-size = 13;

      window-padding-x = 14;
      window-padding-y = 14;
      window-padding-balance = true;
      confirm-close-surface = false;

      cursor-style = "block";
      cursor-style-blink = false;

      shell-integration = "detect";
      shell-integration-features = "no-cursor,ssh-env";

      keybind = [
        "shift+insert=paste_from_clipboard"
        "control+insert=copy_to_clipboard"
        # Shift-Enter as its own key (CSI u), distinct from Enter.
        "shift+enter=csi:13;2u"
      ];
    };
  };
}
