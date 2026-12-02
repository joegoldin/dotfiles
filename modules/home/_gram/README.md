# Gram on Torrent, Elphael, Volcano Manor and Malenia

`flake.lock` pins Codeberg’s [`main`](https://codeberg.org/GramEditor/gram/src/branch/main), not a release binary. Gram has no root flake. `package.nix` uses the pinned `nixpkgs-unstable` build recipe with Gram’s own source, version and vendored Rust dependencies. To update, run `nix flake update gram`; if the Cargo lock changes, recalculate the `fetchCargoVendor` hash and build on both platforms. The Mac package supplies the CLI and `Gram.app`; Linux uses `app.liten.Gram.desktop`.

Torrent uses Homebrew `cleanup = "none"`. Removing Zed from the cask list does not uninstall an existing `/Applications/Zed.app`. After switching and checking Gram, `brew uninstall --cask zed` removes the old app without zapping personal data.

## What carries over

- Home Manager installs writable `~/.config/gram/settings.jsonc` and `keymap.jsonc`. Edit either in Gram. On switch, a setting changed or removed in Nix wins over an edit to the same setting in Gram. Other UI edits survive. Arrays (including the ordered keymap) are replaced as a unit only when Nix changes them. The last Nix defaults are stored under `$XDG_STATE_HOME/gram/dotfiles` (normally `~/.local/state/gram/dotfiles`). Remove a live file and switch to regenerate it from Nix. This configuration doesn't migrate or delete personal Zed databases, sessions or project `.zed` directories. Gram reads project settings from `.gram/settings.jsonc`.
- On macOS, Home Manager sets Gram as the Finder default for plain text, JSON/JSONC, YAML, XML, and the source and config types that commonly open in Xcode. Xcode projects, workspaces, and IDE-specific formats keep their own associations.
- Home Manager sets Gram as the default for Markdown, plain text, and selected source and structured data files on Linux and macOS. It uses XDG MIME associations on Linux and Launch Services on macOS. Browser, PDF, and media defaults are unchanged.
- Startup uses Gram’s default Launchpad unless you change it in the UI. The JSON language server comes from Nix; opening settings does not require allowing binary downloads.
- VS Code keys, double Shift for files, double Cmd+Q to quit, the terminal toggle, Shift+Enter and Ctrl+S carry over. Tab is left to ordinary completion. `gram --wait` is the editor command.
- Use `gram path:line:column` from a shell. File links such as `file:///path/to/file.md?line=26&column=1` use the same 1-based positions.
- TX02 Nerd Font Mono stays at 15 for buffers, with contextual alternates; the UI stays at 16. The terminal uses TX02. The editor follows the system between One Light and Gruvbox Dark Hard; Catppuccin Mocha **icons** come from the icon extension, not the built-in color theme.
- Gram saves when focus leaves an edited buffer. Format on save, sticky scroll, the minimap, linked edits, final newline, and side-by-side diffs carry over. Gram uses `git.split_diff`, `project_panel.git_status` and `project_panel.show_diagnostics`. Zed-only badge, folder-label and CLI window-opening switches aren't copied.
- No Zed account, AI agent, predictions, telemetry, calls or collaboration settings. Gram has Git, SSH remote development, language servers and DAP debugging. The 14 Zed Git Graph menu tasks are omitted: Gram's documented worktree task variables don't identify a clicked commit or ref. No destructive task is retargeted to HEAD.

## Language and icon extensions

| Source | What is configured |
| --- | --- |
| Built into Gram; no extension installed | Erlang, HTML, INI, Lua, Nix, Scheme, SQL, TOML, XML, Zig |
| Packaged Gram extensions | C#, Git Firefly, Helm, Make, Swift, Terraform, Catppuccin Icons |
| Additional extension sources pinned in `extensions.json` | CSV, Dockerfile, Emacs Lisp, Elixir, Fish, Groovy, Java, Just, Kotlin, LaTeX, NeoCMake, PowerShell, Python Requirements, Rainbow CSV, Ruby |

Gram has OpenTofu support, but its bundled language server is `tofu-ls`, not Terraform's server. The Terraform extension is retained. Both CSV extensions were previously requested: CSV supplies ordinary CSV support and Rainbow CSV adds delimiter-specific color highlighting. Language support is not the same as a running language server: a server may need to be installed or approved separately. On NixOS, Roslyn gets the .NET 10 runtime path explicitly. Gram controls extension permissions; the migration does not authorize arbitrary downloads or executables.

Extensions are linked individually so they can coexist with personal installs. The [Gram extensions flake](https://codeberg.org/niklaskorz/nix-gram-extensions) supplies a WASIp2 toolchain and builders; the additional extensions use their pinned source manifests and grammar revisions. NeoCMake doesn't ship a Cargo.lock, so its lock is kept here.

### Nix injections

In `fish = ''echo $fish_pid'';`, the outer file is Nix but the quoted program is Fish. `nix-injections.scm` tells Gram's Tree-sitter parser to highlight that string as Fish. The other custom attribute names are `bash`, `python` and `python-argparse`. These rules never execute the string. Gram already ships the rules for `writeShellApplication`, `runCommand`, `writeFishBin` and the Python writers; only the additional attribute rules from [the previous fork](https://github.com/joegoldin/zed-extensions-nix) are appended.

### Upstream references

[Migration from Zed](https://gram-editor.com/docs/migrate/zed.html) · [Settings](https://gram-editor.com/docs/configuring-gram.html) · [Languages](https://gram-editor.com/docs/languages.html) · [Extension installation](https://gram-editor.com/docs/extensions/installing-extensions.html) · [Tasks](https://gram-editor.com/docs/tasks.html) · [Git](https://gram-editor.com/docs/git.html) · [Remote development](https://gram-editor.com/docs/remote-development.html)
