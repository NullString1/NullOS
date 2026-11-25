{
  self,
  pkgs,
  lib,
  ...
}:

{
  profile = "laptop";
  hostname = "nslapt";

  useNvidia = true;
  useNvidiaPrime = true;
  enableNvidiaOffload = true;

  intelBusId = "PCI:0:2:0";
  nvidiaBusId = "PCI:2:0:0";

  extraMonitorSettings = ''
    monitor = eDP-1, 1920x1080@60,auto,1
  '';

  waybarConfig = self + /home/waybar/default.nix;
  stylixImage = self + /wallpapers/screen.jpg;

  enableNVIM = false;

  enableResticBackup = true;
  enableWinboat = false;

  requirePasswordForSudo = false;

  extraNixosConfig = {
    imports = [
      (
        { ... }:
        {
          services = {
            asusd.enable = true;
            usbmuxd.enable = true;
          };
          nix.settings = {
            substituters = [
              "https://logsmart-cache.cachix.org"
            ];
            trusted-public-keys = [
              "logsmart-cache.cachix.org-1:nhxeVYtlgc5IZ+6zALnIT/6PdZQHpjPwV+R0qwjm+BQ="
            ];
            system-features = [
              "gccarch-x86-64-v3"
              "gccarch-tigerlake"
            ];
          };
          boot = {
            kernelModules = [ "kvm-intel" ];
            kernelParams = [
              "i915.enable_psr=1"
              "i915.enable_fbc=1"
            ];
          };
          hardware.nvidia.package = lib.mkForce pkgs.linuxPackages_latest.nvidiaPackages.legacy_580;
        }
      )
    ];
  };
}
