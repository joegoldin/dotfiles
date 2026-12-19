# Gram maps secondary to Command on macOS and Ctrl on Linux.
[
  {
    context = "Workspace";
    bindings = {
      "shift shift" = "file_finder::Toggle";
      "secondary-p" = "command_palette::Toggle";
      "ctrl-`" = "terminal_panel::ToggleFocus";
      "ctrl-shift-`" = "terminal_panel::ToggleFocus";
    };
  }
  {
    context = "Editor && mode == full";
    bindings = {
      # Override JetBrains signature help in the more specific editor context.
      "secondary-p" = "command_palette::Toggle";
      "secondary-shift-p" = "editor::ShowSignatureHelp";
      "secondary-shift-r" = "editor::Format";
    };
  }
  {
    context = "Terminal";
    bindings = {
      "shift-enter" = [
        "terminal::SendText"
        (builtins.fromJSON ''"\u001b\r"'')
      ];
      "ctrl-s" = [
        "terminal::SendKeystroke"
        "ctrl+s"
      ];
    };
  }
  {
    bindings = {
      "secondary-q" = null;
      "secondary-q secondary-q" = "gram::Quit";
    };
  }
]
