{ pkgs, sfxDir }:
{
  name = "sfx";
  desc = "Play a sound effect";
  params = [
    {
      name = "NAME";
      desc = "Sound effect to play";
      completions = "sfx --list";
    }
  ];
  examples = [
    {
      cmd = "sfx --list";
      desc = "List available sounds";
    }
    {
      cmd = "sfx level-up";
      desc = "Play level-up sound";
    }
    {
      cmd = "sfx timer -V 0.5";
      desc = "Play timer at 50% volume";
    }
  ];
  flags = [
    {
      name = "--list";
      bool = true;
      desc = "List available sounds";
    }
    {
      name = "--volume";
      short = "-V";
      arg = "VOL";
      desc = "Volume 0-1.0 (default 1.0)";
      default = "1.0";
    }
  ];
  fish = ''
    set -l sound_dir ${
      if sfxDir == null then ''"$HOME/dotfiles/assets/sfx"'' else pkgs.lib.escapeShellArg sfxDir
    }
    if set -q _flag_list
      for file in "$sound_dir"/*.ogg
        path change-extension "" (path basename -- "$file")
      end
      exit 0
    end

    test (count $argv) -eq 1; or die "expected one sound name; run sfx --list"
    set -l file "$sound_dir/$argv[1].ogg"
    if string match -q '*/*' -- "$argv[1]"; or not test -f "$file"
      die "unknown sound '$argv[1]'; run sfx --list"
    end
    if not test "$_flag_volume" -ge 0 2>/dev/null; or not test "$_flag_volume" -le 1 2>/dev/null
      die "volume must be between 0 and 1"
    end

    ${
      if pkgs.stdenv.hostPlatform.isDarwin then
        ''${pkgs.lib.getExe' pkgs.ffmpeg "ffplay"} -nodisp -autoexit -loglevel error -af "volume=$_flag_volume" "$file" &''
      else
        ''
          command -q pw-play; or die "pw-play is required to play sounds on Linux"
          pw-play --volume "$_flag_volume" "$file" &
        ''
    }
  '';
}
