{
  pkgs,
  lib,
  unstable,
  extraPackages ? (_ps: [ ]),
  ...
}:
let
  pythonBase = unstable.python3;

  # Standard packages from nixpkgs
  nixPythonPackages =
    with pythonBase.pkgs;
    [
      anthropic
      beautifulsoup4
      black
      brotli
      brotlipy
      colorama
      cryptography
      dbus-python
      extruct
      fake-useragent
      faker
      flake8
      flask
      isort
      llm
      llm-anthropic
      llm-deepseek
      llm-gemini
      llm-grok
      llm-perplexity
      lxml
      msgpack
      numpy
      ollama
      openai
      # pdoc3
      pandas
      pip
      playwright
      playwright-stealth
      pytest
      requests
      scrapy
      sentry-sdk
      setuptools
      soupsieve
      tabulate
      watchdog
      wheel
      wxpython
      zlib-ng
    ]
    ++ lib.optionals (!pkgs.stdenv.hostPlatform.isDarwin) (
      with pythonBase.pkgs;
      [
        screeninfo
        xcffib
      ]
    );

  pythonWithPackages = pythonBase.withPackages (ps: nixPythonPackages ++ extraPackages ps);

  # Create an FHS environment for Python
  pythonFHSEnv = pkgs.buildFHSEnv {
    name = "python-fhs-env";
    targetPkgs = pkgs: [
      pythonWithPackages
    ];
    runScript = "bash";
    extraBuildCommands = ''
      # Create standard Python symlinks
      mkdir -p usr/bin
      ln -s ${pythonWithPackages}/bin/python usr/bin/python
      ln -s ${pythonWithPackages}/bin/python3 usr/bin/python3
    '';
  };
in
{
  packages = pythonWithPackages;
  fhs = pythonFHSEnv;
}
