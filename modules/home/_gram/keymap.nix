[
  {
    context = "Workspace";
    bindings = {
      "shift shift" = "file_finder::Toggle";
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
      "ctrl-shift-`" = "terminal_panel::ToggleFocus";
      "cmd-q" = null;
      "cmd-q cmd-q" = "gram::Quit";
    };
  }
]
