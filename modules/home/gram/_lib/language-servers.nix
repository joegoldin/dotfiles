{ pkgs }:
let
  server = path: arguments: { binary = { inherit path arguments; }; };
  stdio = path: server path [ "--stdio" ];
  vscode = "${pkgs.vscode-langservers-extracted}/bin";
  tailwind = pkgs.tailwindcss-language-server;
in
{
  bash-language-server = server "${pkgs.bash-language-server}/bin/bash-language-server" [ "start" ];
  basedpyright = stdio "${pkgs.basedpyright}/bin/basedpyright-langserver";
  clangd = server "${pkgs.clang-tools}/bin/clangd" [ ];
  docker-language-server = server "${pkgs.docker-language-server}/bin/docker-language-server" [
    "start"
    "--stdio"
  ];
  dockerfile-language-server = stdio "${pkgs.dockerfile-language-server}/bin/docker-langserver";
  elp = server "${pkgs.erlang-language-platform}/bin/elp" [ "server" ];
  eslint = stdio "${vscode}/vscode-eslint-language-server";
  gleam = server "${pkgs.gleam}/bin/gleam" [ "lsp" ];
  gopls = server "${pkgs.gopls}/bin/gopls" [ "-mode=stdio" ];
  json-language-server = stdio "${vscode}/vscode-json-language-server";
  lemminx = server "${pkgs.lemminx}/bin/lemminx" [ ];
  lua-language-server = server "${pkgs.lua-language-server}/bin/lua-language-server" [ ];
  nil = server "${pkgs.nil}/bin/nil" [ ];
  nixd = server "${pkgs.nixd}/bin/nixd" [ ];
  ols = server "${pkgs.ols}/bin/ols" [ ];
  package-version-server = server "${pkgs.package-version-server}/bin/package-version-server" [ ];
  pylsp = server "${pkgs.python3Packages.python-lsp-server}/bin/pylsp" [ ];
  pyright = stdio "${pkgs.pyright}/bin/pyright-langserver";
  ruff = server "${pkgs.ruff}/bin/ruff" [ "server" ];
  rust-analyzer = server "${pkgs.rust-analyzer}/bin/rust-analyzer" [ ];
  superhtml = server "${pkgs.superhtml}/bin/superhtml" [ "lsp" ];
  tailwindcss-language-server = stdio "${tailwind}/bin/tailwindcss-language-server";
  # The CSS companion ships inside the package but isn't linked into bin/.
  tailwindcss-intellisense-css = stdio "${tailwind}/lib/tailwindcss-language-server/packages/tailwindcss-language-server/bin/css-language-server";
  taplo = server "${pkgs.taplo}/bin/taplo" [
    "lsp"
    "stdio"
  ];
  tinymist = server "${pkgs.tinymist}/bin/tinymist" [ "lsp" ];
  tofu-ls = server "${pkgs.tofu-ls}/bin/tofu-ls" [ "serve" ];
  tombi = server "${pkgs.tombi}/bin/tombi" [
    "lsp"
    "-v"
  ];
  ty = server "${pkgs.ty}/bin/ty" [ "server" ];
  typescript-language-server = stdio "${pkgs.typescript-language-server}/bin/typescript-language-server";
  vscode-css-language-server = stdio "${vscode}/vscode-css-language-server";
  vscode-html-language-server = stdio "${vscode}/vscode-html-language-server";
  vtsls = stdio "${pkgs.vtsls}/bin/vtsls";
  yaml-language-server = stdio "${pkgs.yaml-language-server}/bin/yaml-language-server";
  zk = server "${pkgs.zk}/bin/zk" [ "lsp" ];
  zls = server "${pkgs.zls}/bin/zls" [ ];
}
