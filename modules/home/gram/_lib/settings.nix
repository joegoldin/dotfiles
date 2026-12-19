{ profileDirectory }:
{
  base_keymap = "JetBrains";
  icon_theme = "Catppuccin Mocha";

  ui_font_size = 16;
  buffer_font_size = 15;
  buffer_font_family = "TX02 Nerd Font Mono";
  buffer_font_features = {
    calt = true;
  };

  terminal = {
    shell.program = "${profileDirectory}/bin/fish";
    font_family = "TX02 Nerd Font Mono";
    toolbar = {
      breadcrumbs = false;
    };
  };

  theme = {
    mode = "system";
    light = "One Light";
    dark = "Gruvbox Dark Hard";
  };

  minimap = {
    show = "auto";
  };

  tabs = {
    file_icons = true;
    show_diagnostics = "errors";
  };
  preview_tabs.enable_preview_from_file_finder = true;
  double_click_in_multibuffer = "open";
  autosave = "on_focus_change";
  format_on_save = "on";
  hover_popover_delay = 750;
  auto_indent_on_paste = true;
  linked_edits = true;

  confirm_quit = true;
  ensure_final_newline_on_save = true;
  colorize_brackets = true;

  which_key = {
    enabled = true;
  };

  sticky_scroll = {
    enabled = true;
  };

  git = {
    split_diff = true;
    inline_blame = {
      show_commit_summary = false;
    };
  };

  project_panel = {
    show_diagnostics = "all";
    dock = "left";
    git_status = true;
  };

  outline_panel = {
    dock = "left";
  };

  file_types = {
    "Shell Script" = [ ".env*" ];
    Elixir = [ "*.ex" ];
  };

  git_panel = {
    collapse_untracked_diff = false;
    dock = "left";
    tree_view = true;
  };
}
