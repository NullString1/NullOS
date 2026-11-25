{
  pkgs,
  lib,
  vars,
  ...
}:
let
  terminal = vars.terminal;
  base00 = "0F1419";
  base01 = "131721";
  base05 = "E6E1CF";
  base07 = "F3F4F5";
  base08 = "F07178";
  base09 = "FF8F40";
  base0A = "FFB454";
  base0B = "B8CC52";
  base0C = "95E6CB";
  base0D = "59C2FF";
  base0E = "D2A6FF";
  base0F = "E6B673";
in
with lib;
{
  # Configure & Theme Waybar
  home.packages = optionals (!vars.laptopPowerManagement) [ pkgs.msr-tools ];
  programs = {
    waybar = {
      enable = true;
      package =
        (pkgs.waybar.override {
          cavaSupport = false;
          runTests = false;
        }).overrideAttrs
          (oldAttrs: {
            version = "git-master";
            src = pkgs.fetchFromGitHub {
              owner = "Alexays";
              repo = "Waybar";
              # Pinned 2026-09-17 (was floating `master`, which breaks the
              # build on every upstream commit due to the fixed hash).
              rev = "1687ec724a89756e79371784a2ba3f9700f8e5c6";
              hash = "sha256-OJBVQSIpW0Ozb3czGP3+TQyDC5BBqMQtx2asPsspFHo=";
            };
            doInstallCheck = false;
            doCheck = false;
            buildInputs = oldAttrs.buildInputs ++ [ pkgs.modemmanager ];
          });
      settings = [
        {
          layer = "top";
          position = "top";

          modules-left = [
            "custom/startmenu"
            "tray"
            "hyprland/window"
          ];
          modules-center = [ "hyprland/workspaces" ];
          modules-right = [
            "idle_inhibitor"
            "custom/notification"
            "pulseaudio"
          ]
          ++ optionals vars.enableBluetooth [ "bluetooth" ]
          ++ [
            "cpu"
            "memory"
          ]
          ++ optionals (!vars.laptopPowerManagement) [ "custom/gpu-usage" ]
          ++ [
            "disk"
            "network"
            "battery"
          ]
          ++ optionals vars.laptopPowerManagement [ "custom/ppd" ]
          ++ [
            "custom/weather"
            "clock"
            "custom/exit"
          ];

          "hyprland/workspaces" = {
            format = "{name}";
            format-icons = {
              default = " ";
              active = " ";
              urgent = " ";
            };
            on-scroll-up = "hyprctl dispatch 'hl.dsp.focus({ workspace = \"r+1\" })'";
            on-scroll-down = "hyprctl dispatch 'hl.dsp.focus({ workspace = \"r-1\" })'";
          };
          "clock" = {
            format = " {:%H:%M}";
            tooltip = true;
            tooltip-format = "<big>{:%A, %d.%B %Y }</big><tt><small>{calendar}</small></tt>";
          };
          "hyprland/window" = {
            max-length = 60;
            separate-outputs = false;
          };
          "memory" = {
            interval = 5;
            format = " {}%";
            tooltip = true;
            on-click = "${terminal} -e btop";
          };
          "cpu" = {
            interval = 5;
            format = " {usage:2}%";
            tooltip = true;
            on-click = "${terminal} -e btop";
          };
          "disk" = {
            format = " {free}";
            tooltip = true;
            on-click = "${terminal} -e sh -c df -h ; read";
          };
          "network" = {
            format-icons = [
              "󰤯"
              "󰤟"
              "󰤢"
              "󰤥"
              "󰤨"
            ];
            format-ethernet = " {bandwidthDownBits}";
            format-wifi = " {bandwidthDownBits}";
            format-disconnected = "󰤮";
            tooltip = false;
            on-click = "pypr toggle vpn";
          };
          "tray" = {
            spacing = 12;
          };
          "pulseaudio" = {
            format = "{icon} {volume}% {format_source}";
            format-bluetooth = "{volume}% {icon} {format_source}";
            format-bluetooth-muted = " {icon} {format_source}";
            format-muted = " {format_source}";
            format-source = " {volume}%";
            format-source-muted = "";
            format-icons = {
              headphone = "";
              hands-free = "";
              headset = "";
              phone = "";
              portable = "";
              car = "";
              default = [
                ""
                ""
                ""
              ];
            };
            on-click = "pavucontrol";
          };
          "custom/exit" = {
            tooltip = false;
            format = "⏻";
            on-click = "wleave -p layer-shell";
          };
          "custom/startmenu" = {
            tooltip = false;
            format = " ";
            on-click = "rofi -show drun";
          };
          "idle_inhibitor" = {
            format = "{icon}";
            format-icons = {
              activated = " ";
              deactivated = " ";
            };
            tooltip = "true";
          };
          "custom/ppd" = {
            tooltip = true;
            tooltip-format = "{}";
            format = "{icon} {text}";
            format-icons = {
              performance = "🚀";
              balanced = "⚖️";
              "power-saver" = "🐢";
            };
            return-type = "json";
            exec = pkgs.writeShellScript "ppd-status" ''
              profile=$(${pkgs.power-profiles-daemon}/bin/powerprofilesctl get 2>/dev/null || echo "unknown")

              # Get power consumption
              power_now=""
              power_text=""

              # Try battery power_now first (for discharging)
              if ls /sys/class/power_supply/BAT*/power_now >/dev/null 2>&1; then
                power_uw=$(cat /sys/class/power_supply/BAT*/power_now 2>/dev/null | head -1)
                if [ -n "$power_uw" ] && [ "$power_uw" != "0" ]; then
                  power_w=$(echo "scale=1; $power_uw / 1000000" | bc 2>/dev/null || echo "0.0")
                  power_now=" $power_w W"
                  power_text="$power_w W"
                fi
              fi

              # RAPL powercap fallback (no sudo / no sleep)
              if [ -z "$power_now" ] && [ -r /sys/class/powercap/intel-rapl:0/energy_uj ]; then
                state_file="''${XDG_RUNTIME_DIR:-/tmp}/waybar-rapl-state"
                now_ns=$(date +%s%N)
                cur_uj=$(cat /sys/class/powercap/intel-rapl:0/energy_uj 2>/dev/null || echo "")
                max_uj=$(cat /sys/class/powercap/intel-rapl:0/max_energy_range_uj 2>/dev/null || echo "0")
                if [ -n "$cur_uj" ]; then
                  if [ -f "$state_file" ]; then
                    read -r prev_ns prev_uj < "$state_file" || true
                    dt_ns=$((now_ns - prev_ns))
                    duj=$((cur_uj - prev_uj))
                    if [ "$duj" -lt 0 ] && [ "$max_uj" -gt 0 ]; then
                      duj=$((duj + max_uj))
                    fi
                    if [ "$dt_ns" -gt 100000000 ] && [ "$duj" -ge 0 ]; then
                      rapl_w=$(awk -v duj="$duj" -v dt="$dt_ns" 'BEGIN { printf "%.1f", (duj * 1000.0) / dt }')
                      power_now=" ~$rapl_w W"
                      power_text="~$rapl_w W"
                    fi
                  fi
                  printf "%s %s\n" "$now_ns" "$cur_uj" > "$state_file"
                fi
              fi

              tooltip="$profile$power_now"
              printf '{"text": "%s", "alt": "%s", "class": "%s", "tooltip": "%s"}\n' "$power_text" "$profile" "$profile" "$tooltip"
            '';
            interval = 10;
            on-click = pkgs.writeShellScript "ppd-cycle" ''
              profile=$(${pkgs.power-profiles-daemon}/bin/powerprofilesctl get 2>/dev/null)
              case "$profile" in
                "power-saver") ${pkgs.power-profiles-daemon}/bin/powerprofilesctl set balanced ;;
                "balanced")    ${pkgs.power-profiles-daemon}/bin/powerprofilesctl set performance ;;
                "performance") ${pkgs.power-profiles-daemon}/bin/powerprofilesctl set power-saver ;;
                *)             ${pkgs.power-profiles-daemon}/bin/powerprofilesctl set balanced ;;
              esac
            '';
          };
          "custom/notification" = {
            tooltip = false;
            format = "{icon} {text}";
            format-icons = {
              notification = "<span foreground='red'><sup></sup></span>";
              none = "";
              dnd-notification = "<span foreground='red'><sup></sup></span>";
              dnd-none = "";
              inhibited-notification = "<span foreground='red'><sup></sup></span>";
              inhibited-none = "";
              dnd-inhibited-notification = "<span foreground='red'><sup></sup></span>";
              dnd-inhibited-none = "";
            };
            return-type = "json";
            exec-if = "which swaync-client";
            exec = "swaync-client -swb";
            on-click = "swaync-client -t";
            escape = true;
          };
          "battery" = {
            states = {
              warning = 30;
              critical = 15;
            };
            format = "{icon} {capacity}%";
            format-charging = "󰂄 {capacity}%";
            format-plugged = "󱘖 {capacity}%";
            format-icons = [
              "󰁺"
              "󰁻"
              "󰁼"
              "󰁽"
              "󰁾"
              "󰁿"
              "󰂀"
              "󰂁"
              "󰂂"
              "󰁹"
            ];
            on-click = "";
            tooltip = false;
          };
          "custom/gpu-usage" = {
            interval = 5;
            return-type = "json";
            format = "{icon} {text}";
            format-icons = "󰍛";
            exec = "${pkgs.gpu-usage-waybar}/bin/gpu-usage-waybar";
            on-click = "${terminal} -e btop";
          };
          "custom/weather" = {
            tooltip = true;
            format = "{}°";
            return-type = "json";
            exec = "${pkgs.wttrbar}/bin/wttrbar --nerd";
            interval = 3600;
          };
          "bluetooth" = {
            format = "{icon}";
            format-icons = {
              on = "󰂯";
              off = "󰂲";
              disabled = "󰂲";
              connected = "󰂱";
            };
            format-connected = "{icon}";
            tooltip-format = "{device_enumerate}";
            tooltip-enumerate-connected = true;
            on-click = "blueman-manager";
          };
        }
      ];
      style = concatStrings (
        [
          ''
            * {
              font-size: 15px;
              font-family: JetBrainsMono Nerd Font, Font Awesome, sans-serif;
              font-weight: 500;
            }
            window#waybar {
              background-color: rgba(26,27,38,0);
              border-bottom: 1px solid rgba(26,27,38,0);
              border-radius: 0px;
              color: #${base0F};
            }
            #workspaces {
              background: linear-gradient(45deg, #${base01}, #${base01});
              margin: 4px;
              padding: 0px 1px;
              border-radius: 15px;
              border: 0px;
              font-style: normal;
              color: #${base00};
            }
            #workspaces button {
              padding: 0px 4px;
              margin: 4px 3px;
              border-radius: 12px;
              border: 0px;
              color: #${base00};
              background: linear-gradient(45deg, #${base0D}, #${base0E});
              opacity: 0.5;
              transition: all 0.3s ease-in-out;
            }
            #workspaces button.active {
              padding: 0px 4px;
              margin: 4px 3px;
              border-radius: 12px;
              border: 0px;
              color: #${base00};
              background: linear-gradient(45deg, #${base0D}, #${base0E});
              opacity: 1.0;
              min-width: 30px;
              transition: all 0.3s ease-in-out;
            }
            #workspaces button:hover {
              border-radius: 12px;
              color: #${base00};
              background: linear-gradient(45deg, #${base0D}, #${base0E});
              opacity: 0.8;
            }
            tooltip {
              background: #${base00};
              border: 1px solid #${base0E};
              border-radius: 10px;
            }
            tooltip label {
              color: #${base07};
            }
            #window {
              margin: 5px;
              padding: 2px 15px;
              color: #${base05};
              background: #${base01};
              border-radius: 15px 15px 15px 15px;
            }
            #memory {
              color: #${base0F};
              background: #${base01};
              margin: 5px 2.5px;
              padding: 2px 15px;
              border-radius: 15px 15px 15px 15px;
            }
            #clock {
              color: #${base0B};
                background: #${base00};
                border-radius: 15px 15px 15px 15px;
                margin: 5px 2.5px;
                padding: 2px 15px;
            }
            #idle_inhibitor {
              color: #${base0A};
                background: #${base00};
                border-radius: 15px 15px 15px 15px;
                margin: 3px 1.5px;
                padding: 2px 15px;
            }
            #cpu {
              color: #${base07};
                background: #${base00};
                border-radius: 15px 15px 15px 15px;
                margin: 5px 2.5px;
                padding: 2px 15px;
            }
            #disk {
              color: #${base0F};
                background: #${base00};
                border-radius: 15px 15px 15px 15px;
                margin: 5px 2.5px;
                padding: 2px 15px;
            }
            #battery {
              color: #${base08};
              background: #${base00};
              border-radius: 15px 15px 15px 15px;
              margin: 5px 2.5px;
              padding: 2px 15px;
            }
            #network {
              color: #${base09};
              background: #${base00};
              border-radius: 15px 15px 15px 15px;
              margin: 5px 2.5px;
              padding: 2px 15px;
            }
            #tray {
              color: #${base05};
              background: #${base00};
              border-radius: 15px 15px 15px 15px;
              margin: 5px;
              padding: 2px 15px;
            }
            #pulseaudio {
              color: #${base0D};
              background: #${base01};
              margin: 4px 2px;
              padding: 2px 15px;
              border-radius: 15px 15px 15px 15px;
            }
            #custom-notification {
              color: #${base0C};
              background: #${base00};
              border-radius: 15px 15px 15px 15px;
              margin: 5px 2.5px;
              padding: 2px 15px;
            }
            #custom-ppd {
              color: #${base0A};
              background: #${base00};
              border-radius: 15px 15px 15px 15px;
              margin: 5px 2.5px;
              padding: 2px 10px;
            }
            #custom-startmenu {
              color: #${base0E};
              background: #${base00};
              border-radius: 0px 15px 15px 0px;
              margin: 5px 5px 5px 0px;
              padding: 2px 15px;
            }
            #custom-exit {
              color: #${base0E};
              background: #${base00};
              border-radius: 15px 0px 0px 15px;
              margin: 5px 0px 5px 2.5px;
              padding: 2px 15px;
            }
          ''
        ]
        ++ optionals vars.enableBluetooth [
          ''
            #bluetooth {
              color: #${base0D};
              background: #${base00};
              border-radius: 15px 15px 15px 15px;
              margin: 5px 2.5px;
              padding: 2px 15px;
            }
          ''
        ]
        ++ [
          ''
            #custom-gpu-usage {
              color: #${base0E};
              background: #${base00};
              border-radius: 15px 15px 15px 15px;
              margin: 5px 2.5px;
              padding: 2px 10px;
            }
            #custom-weather {
              color: #${base0C};
              background: #${base00};
              border-radius: 15px 15px 15px 15px;
              margin: 5px 2.5px;
              padding: 2px 10px;
            }
          ''
        ]
      );
    };
    jq.enable = true;
  };
}
