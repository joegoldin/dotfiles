# Personal defaults live in agent-skills; this module supplies host integration.
{ inputs, ... }:
{
  den.aspects.pi.homeManager =
    {
      customPackages,
      lib,
      osConfig,
      ...
    }:
    let
      secrets = osConfig.age.secrets or { };
      ageKey = name: secrets.${name}.path or null;
    in
    {
      imports = [ inputs.agent-skills.homeManagerModules.pi ];

      programs.pi.coding-agent = {
        enable = true;
        runtime = "bolt";
        environment = lib.filterAttrs (_: key: key.file != null) {
          CEREBRAS_API_KEY.file = ageKey "cerebras_api_key";
        };
        voice = {
          enable = true;
          inherit (customPackages) audiomemo;
          keyFiles = lib.filterAttrs (_: path: path != null) {
            ELEVENLABS_API_KEY_FILE = ageKey "elevenlabs_api_key";
            DEEPGRAM_API_KEY_FILE = ageKey "deepgram_api_key";
            OPENAI_API_KEY_FILE = ageKey "openai_api_key";
          };
        };
      };
    };
}
