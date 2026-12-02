{ vars, lib, ... }:
let
  inherit (vars) isHyprland;
  lowPriority = {
    Nice = 19;
    IOSchedulingClass = "idle";
    IOSchedulingPriority = 7;
  };
in
{
  nix = {
    distributedBuilds = true;
    buildMachines =
      lib.optionals (vars.hostname != "nspc") [
        {
          hostName = "nspc";
          system = "x86_64-linux";
          protocol = "ssh-ng";
          maxJobs = 1;
          speedFactor = 2;
        }
      ]
      ++ lib.optionals (vars.hostname != "serv2") [
        {
          hostName = "serv2";
          systems = [ "aarch64-linux" ];
          protocol = "ssh-ng";
          maxJobs = 2;
          speedFactor = 1;
          supportedFeatures = [
            "benchmark"
            "big-parallel"
            "kvm"
            "nixos-test"
          ];
        }
      ];
    extraOptions = ''
      builders-use-substitutes = true
    '';
    settings = {
      download-buffer-size = 1024000000; # 1 GB
      auto-optimise-store = true;
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      substituters = [
        "https://cache.nixos.org"
        "https://nix-community.cachix.org"
        "https://cache.nixos-cuda.org"
      ]
      ++ lib.optionals isHyprland [
        "https://hyprland.cachix.org"
      ];
      trusted-public-keys = [
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
        "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
      ]
      ++ lib.optionals isHyprland [
        "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
      ];
      trusted-users = [ vars.username ];
    };
    optimise = {
      automatic = true;
    };
  };
  time.timeZone = vars.timeZone;
  i18n.defaultLocale = vars.locale;
  i18n.extraLocaleSettings = {
    LC_ADDRESS = vars.locale;
    LC_IDENTIFICATION = vars.locale;
    LC_MEASUREMENT = vars.locale;
    LC_MONETARY = vars.locale;
    LC_NAME = vars.locale;
    LC_NUMERIC = vars.locale;
    LC_PAPER = vars.locale;
    LC_TELEPHONE = vars.locale;
    LC_TIME = vars.locale;
    LC_ALL = vars.locale;
  };
  console.keyMap = vars.consoleKeyMap;
  system = {
    stateVersion = "25.11";
    autoUpgrade = {
      enable = vars.autoUpgrade;
      flake = "/mdata/NS/NullOS";
      runGarbageCollection = true;
    };
  };
  systemd.services.nixos-upgrade.serviceConfig = lowPriority;
  systemd.services.nix-optimise.serviceConfig = lowPriority;

  programs.ssh.knownHosts = {
    serv2 = {
      hostNames = [ "serv2" ];
      publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILc4gpyYWSUo9511aTrZSr6gQRFqX8OCj1Tn2YP2oHCj";
    };
    nspc = {
      hostNames = [ "nspc" ];
      publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPtkOcRUkjnvHVonbNZ7tcONoi6iMVGREpj6aHs6PkTE";
    };
  };
}
