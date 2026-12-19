# https://nix-community.github.io/home-manager/preface.html
{ config, inputs, pkgs, ... }:
let
  system = pkgs.stdenv.hostPlatform.system;

  # Workaround for WebKitGTK + NVIDIA 580 (GTX 1070) sync_file FD leak
  # (`Attempt to wait on invalid sync FD: -24`) that freezes WebKitWebProcess
  # when hitting the default 1024 soft NOFILE limit. Disabling the DMABUF
  # renderer stops the leak but causes UI/subtitle glitches, so raise the
  # soft FD limit to the session hard limit (524288) instead.
  stremioWrapped = pkgs.symlinkJoin {
    name = "stremio-linux-shell";
    paths = [ pkgs.stremio-linux-shell ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      rm $out/bin/stremio
      makeWrapper ${pkgs.stremio-linux-shell}/bin/stremio $out/bin/stremio \
        --run 'ulimit -Sn "$(ulimit -Hn)"'

      rm $out/share/dbus-1/services/com.stremio.Stremio.service
      substitute \
        ${pkgs.stremio-linux-shell}/share/dbus-1/services/com.stremio.Stremio.service \
        $out/share/dbus-1/services/com.stremio.Stremio.service \
        --replace-fail "${pkgs.stremio-linux-shell}/bin/stremio" "$out/bin/stremio"
    '';
  };
in
{
  imports = [
    ./modules/dictation.nix
    ./modules/programs
    ./modules/screenshot.nix
    ./modules/windows-vm.nix
  ];

  home = {
    homeDirectory = "/home/junior";
    stateVersion = "26.05";
    username = "junior";

    packages = with pkgs; [
      cliamp
      evince
      file
      fortune
      gdb
      gnumake
      hyprpaper
      hyprpicker
      inputs.openbot.packages.${system}.default
      inputs.llm-agents.packages.${system}.orca
      insomnia
      loupe
      man-pages
      mlocate
      playerctl
      stremioWrapped
      tree
      valgrind
    ];

    pointerCursor = {
      enable = true;
      gtk.enable = true;
      hyprcursor.enable = true;
      name = "Bibata-Modern-Ice";
      package = pkgs.bibata-cursors;
      size = 24;
      x11.enable = true;
    };

    sessionVariables = {
      EDITOR = "nvim";

      # required for GTK4 apps (e.g. Ghostty) to honor the XKB compose key
      # (compose:rctrl, set in hyprland.lua). Modern GTK4 no longer handles
      # compose locally on Wayland; it must be pointed at ibus. Do NOT set
      # QT_IM_MODULE/XMODIFIERS here: i18n.inputMethod already exports them
      # at system level, and hardcoding them here would shadow that module
      # if the input method ever changes.
      # https://github.com/ghostty-org/ghostty/discussions/9250
      GTK_IM_MODULE = "ibus";
    };
  };

  # gtk theming and config #
  gtk = {
    colorScheme = "dark";
    enable = true;
    iconTheme = {
      name = "Papirus-Dark";
      package = pkgs.papirus-icon-theme;
    };
    theme = {
      name = "Adwaita-dark";
      package = pkgs.gnome-themes-extra;
    };
  };

  # qt theme #
  qt = {
    enable = true;
    platformTheme = {
      name = "gtk3";
    };
    style = {
      name = "adwaita-dark";
      package = pkgs.adwaita-qt;
    };
  };

  # services #
  services = {
    # clipboard history (text and images), read by the quickshell bar
    cliphist = {
      enable = true;
    };

    dunst = {
      enable = true;

      settings = {
        global = {
          width = 350;
          height = "(0, 300)";
          origin = "top-right";
          offset = "(10, 10)";
          gap_size = 0;
          padding = 9;
          horizontal_padding = 12;
          frame_width = 2;
          separator_height = 0;
          corner_radius = 0;
          font = "Sans 11";
          alignment = "center";
          vertical_alignment = "center";
          markup = "full";
          format = "<b>%s</b>\\n%b";
          icon_position = "off";
          background = "#1d1918";
          mouse_left_click = "do_action, close_current";
        };

        urgency_low = {
          foreground = "#458588";
          frame_color = "#458588";
          timeout = 5;
        };

        urgency_normal = {
          foreground = "#689d6a";
          frame_color = "#689d6a";
          timeout = 10;
        };

        urgency_critical = {
          foreground = "#cc5b3e";
          frame_color = "#cc5b3e";
          timeout = 0;
        };

        # IBus always shows this on login on non-GNOME/KDE Wayland sessions,
        # even when correctly configured. Harmless, just noise; drop it.
        ignore_ibus_wayland_notice = {
          category = "wayland";
          appname = "ibus";
          skip_display = true;
        };
      };
    };

    elephant = {
      enable = true;
    };

    hyprpaper = {
      enable = true;
      settings = {
        splash = false;
        wallpaper = [
          {
            monitor = "DP-1";
            path = "~/Wallpapers/";
            fit_mode = "cover";
            timeout = 14400; # 4 hours
          }
        ];
      };
    };

    hyprsunset = {
      enable = true;
      extraArgs = [ "--temperature" "4000" "--identity" ];
    };

    walker = {
      enable = true;
      # runs `walker --gapplication-service` as a user unit; since
      # elephant is enabled, it Requires/starts After elephant.service
      systemd.enable = true;
    };
  };
}
