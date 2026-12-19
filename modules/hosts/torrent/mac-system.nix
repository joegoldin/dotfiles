{ inputs, ... }:
let
  meta = import ../../_lib/meta.nix;
  username = meta.username;
in
{
  den.aspects.torrent.darwin =
    { pkgs, ... }:
    let
      timedWatchId = pkgs.callPackage ./_pam-watchid {
        pamWatchidSource = inputs.pam-watchid-src;
      };
    in
    ###################################################################################
    #
    #  macOS's System configuration
    #
    #  All the configuration options are documented here:
    #    https://daiderd.com/nix-darwin/manual/index.html#sec-options
    #  Incomplete list of macOS `defaults` commands :
    #    https://github.com/yannbertrand/macos-defaults
    #
    ###################################################################################
    {
      system = {
        # activationScripts are executed every time you boot the system or run `nixos-rebuild` / `darwin-rebuild`.
        activationScripts.activateSettings.text = ''
          # activateSettings -u will reload the settings from the database and apply them to the current session,
          # so we do not need to logout and login again to make the changes take effect.
          /System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u
        '';

        # Strip the macOS quarantine attribute from the chromedriver binary installed
        # by the homebrew cask, so Gatekeeper does not block execution.
        activationScripts.chromedriverUnquarantine.text = ''
          for d in /opt/homebrew/Caskroom/chromedriver /usr/local/Caskroom/chromedriver; do
            if [ -d "$d" ]; then
              /usr/bin/find "$d" -name chromedriver -type f \
                -exec /usr/bin/xattr -d com.apple.quarantine {} \; 2>/dev/null || true
            fi
          done
        '';

        primaryUser = username;

        defaults = {
          # menuExtraClock.Show24Hour = true;  # show 24 hour clock

          # customize dock
          dock = {
            autohide = false;
            show-recents = true;
            wvous-tl-corner = 1;
            wvous-tr-corner = 1;
            wvous-bl-corner = 1;
            wvous-br-corner = 1;

            # Pinned apps and Downloads match the live Dock snapshot from 2026-12-14.
            # Keep Gram's stable Home Manager path rather than the resolved store path.
            # DeviceHub keeps its position but targets the installed Xcode.app.
            # NOTE: Zen is pinned via the signed copy that the zenSignedApp home
            # activation maintains (modules/home/_hm/zen); a stable path that
            # survives rebuilds and carries the real code signature 1Password
            # requires.
            persistent-apps = [
              "/System/Applications/Apps.app"
              "/System/Applications/Messages.app"
              "/Users/joe/Applications/Zen.app"
              "/System/Applications/Mail.app"
              "/Applications/Fantastical.app"
              "/Applications/Discord.app"
              "/Applications/Slack.app"
              "/Applications/zoom.us.app"
              "/Applications/Obsidian.app"
              "/Applications/Typora.app"
              "/Applications/Notion.app"
              "/Applications/Roon.app"
              "/System/Applications/Photos.app"
              "/System/Applications/VoiceMemos.app"
              "/Users/${username}/.codex/skydive/Skydive.app"
              "/Applications/ChatGPT.app"
              "/Users/${username}/Applications/Home Manager Apps/Gram.app"
              (import ../../home/rex/_lib/darwin-app.nix).app
              "/Applications/Xcode.app"
              "/Applications/Android Studio.app"
              "/Applications/Xcode.app/Contents/Applications/DeviceHub.app"
              "/Applications/OrbStack.app"
              "/Applications/Punktfunk.app"
              "/System/Applications/Preview.app"
              "/System/Applications/System Settings.app"
            ];
            persistent-others = [
              {
                folder = {
                  path = "/Users/joe/Downloads";
                  arrangement = "date-added";
                  displayas = "stack";
                  showas = "automatic";
                };
              }
            ];
          };

          # customize finder
          finder = {
            _FXShowPosixPathInTitle = true; # show full path in finder title
            AppleShowAllExtensions = true; # show all file extensions
            FXEnableExtensionChangeWarning = false; # disable warning when changing file extension
            QuitMenuItem = true; # enable quit menu item
            ShowPathbar = true; # show path bar
            ShowStatusBar = true; # show status bar
          };

          # customize settings not supported by nix-darwin directly
          # Incomplete list of macOS `defaults` commands :
          #   https://github.com/yannbertrand/macos-defaults
          NSGlobalDomain = {
            # `defaults read NSGlobalDomain "xxx"`
            "com.apple.swipescrolldirection" = true; # enable natural scrolling(default to true)
            "com.apple.sound.beep.feedback" = 0; # disable beep sound when pressing volume up/down key
            AppleInterfaceStyle = "Dark"; # dark mode
            AppleKeyboardUIMode = 3; # Mode 3 enables full keyboard control.
            ApplePressAndHoldEnabled = true; # enable press and hold

            # If you press and hold certain keyboard keys when in a text area, the key’s character begins to repeat.
            # This is very useful for vim users, they use `hjkl` to move cursor.
            # sets how long it takes before it starts repeating.
            InitialKeyRepeat = 15; # normal minimum is 15 (225 ms), maximum is 120 (1800 ms)
            # sets how fast it repeats once it starts.
            KeyRepeat = 3; # normal minimum is 2 (30 ms), maximum is 120 (1800 ms)

            NSAutomaticCapitalizationEnabled = false; # disable auto capitalization
            NSAutomaticDashSubstitutionEnabled = false; # disable auto dash substitution
            NSAutomaticPeriodSubstitutionEnabled = false; # disable auto period substitution
            NSAutomaticQuoteSubstitutionEnabled = false; # disable auto quote substitution
            NSAutomaticSpellingCorrectionEnabled = false; # disable auto spelling correction
            NSAutomaticWindowAnimationsEnabled = false; # disable window open/close animations
            NSNavPanelExpandedStateForSaveMode = true; # expand save panel by default
            NSNavPanelExpandedStateForSaveMode2 = true;
          };

          # Customize settings that not supported by nix-darwin directly
          # see the source code of this project to get more undocumented options:
          #    https://github.com/rgcr/m-cli
          #
          # All custom entries can be found by running `defaults read` command.
          # or `defaults read xxx` to read a specific domain.
          CustomUserPreferences = {
            "com.apple.assistant.support"."Dictation Enabled" = false;
            "com.apple.HIToolbox".AppleDictationAutoEnable = false;
            ".GlobalPreferences" = {
              # automatically switch to a new space when switching to the application
              AppleSpacesSwitchOnActivate = true;
            };
            NSGlobalDomain = {
              # Add a context menu item for showing the Web Inspector in web views
              WebKitDeveloperExtras = true;
            };
            "com.apple.finder" = {
              ShowExternalHardDrivesOnDesktop = true;
              ShowHardDrivesOnDesktop = true;
              ShowMountedServersOnDesktop = true;
              ShowRemovableMediaOnDesktop = true;
              _FXSortFoldersFirst = true;
              # When performing a search, search the current folder by default
              FXDefaultSearchScope = "SCcf";
            };
            "com.apple.desktopservices" = {
              # Avoid creating .DS_Store files on network or USB volumes
              DSDontWriteNetworkStores = true;
              DSDontWriteUSBStores = true;
            };
            "com.apple.spaces" = {
              "spans-displays" = 0; # Display have seperate spaces
            };
            "com.apple.WindowManager" = {
              EnableStandardClickToShowDesktop = 0; # Click wallpaper to reveal desktop
              StandardHideDesktopIcons = 0; # Show items on desktop
              HideDesktop = 0; # Do not hide items on desktop & stage manager
              StageManagerHideWidgets = 0;
              StandardHideWidgets = 0;
            };
            "com.apple.screensaver" = {
              # Require password immediately after sleep or screen saver begins
              askForPassword = 1;
              askForPasswordDelay = 0;
            };
            "com.apple.screencapture" = {
              location = "~/Desktop";
              type = "png";
            };
            "com.apple.AdLib" = {
              allowApplePersonalizedAdvertising = false;
            };
            # Prevent Photos from opening automatically when devices are plugged in
            "com.apple.ImageCapture".disableHotPlug = true;
          };

          loginwindow = {
            GuestEnabled = false; # disable guest user
            SHOWFULLNAME = true; # show full name in login window
          };
        };

        # keyboard settings is not very useful on macOS
        # the most important thing is to remap option key to alt key globally,
        # but it's not supported by macOS yet.
        keyboard = {
          enableKeyMapping = true; # enable key mapping so that we can use `option` as `control`

          # The microphone glyph sends Consumer Dictation, not keyboard F5.
          userKeyMapping = [
            {
              HIDKeyboardModifierMappingSrc = 51539607759; # 0xC000000CF
              HIDKeyboardModifierMappingDst = 30064771181; # 0x70000006D (F18)
            }
          ];
          remapCapsLockToControl = true; # remap caps lock to control, useful for emac users

          # swap left command and left alt
          # so it matches common keyboard layout: `ctrl | command | alt`
          #
          # disabled, caused only problems!
          swapLeftCommandAndLeftAlt = false;
        };
      };

      # Apple's pam_tid has no deadline. Use one bounded Touch ID/Watch prompt,
      # then let /etc/pam.d/sudo continue to password authentication after 5s.
      security.pam.services.sudo_local = {
        touchIdAuth = false;
        watchIdAuth = false;
        text = ''
          auth       sufficient     ${timedWatchId}/lib/pam_watchid.so
        '';
      };

      # Set your time zone.
      # comment this due to the issue:
      #   https://github.com/LnL7/nix-darwin/issues/359
      time.timeZone = "America/Los_Angeles";
    };
}
