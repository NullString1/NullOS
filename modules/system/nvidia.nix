{
  lib,
  vars,
  config,
  ...
}:
with lib;
let
  nvidiaActive = vars.useNvidiaPrime || vars.useNvidia;
  nvidiaPmActive = nvidiaActive && config.hardware.nvidia.powerManagement.enable;
in
{
  services.xserver.videoDrivers = mkIf vars.useNvidia [ "nvidia" ];

  # Aquamarine (Hyprland's backend) splits AQ_DRM_DEVICES on ':', so by-path
  # links such as /dev/dri/by-path/pci-0000:00:02.0-card cannot be used to pin
  # Hyprland to the iGPU. Expose a colon-free, boot-stable alias instead and
  # point Hyprland at it (see home/hyprland/env.nix).
  services.udev.extraRules = mkIf vars.useNvidiaPrime ''
    SUBSYSTEM=="drm", KERNEL=="card[0-9]*", ATTRS{vendor}=="0x8086", SYMLINK+="dri/intel-card"
  '';
  services.supergfxd = {
    enable = vars.useNvidiaPrime;
    settings = mkIf vars.laptopPowerManagement {
      mode = "Integrated";
      vfio_enable = false;
      vfio_save = false;
      always_reboot = false;
      no_logind = false;
      logout_timeout_s = 180;
      hotplug_type = "None";
    };
  };

  hardware.nvidia = mkIf nvidiaActive {
    modesetting.enable = true;
    powerManagement = {
      enable = true;
      finegrained = false;
    };
    moduleParams.nvidia = mkIf vars.laptopPowerManagement {
      NVreg_TemporaryFilePath = "/var/tmp";
      NVreg_EnableS0ixPowerManagement = 1;
      NVreg_DynamicPowerManagement = 1;
    };
    open = false;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
    prime = mkIf vars.useNvidiaPrime {
      offload.enable = vars.enableNvidiaOffload;
      offload.enableOffloadCmd = vars.enableNvidiaOffload;
      intelBusId = vars.intelBusId;
      nvidiaBusId = vars.nvidiaBusId;
    };
  };

  # NixOS only wires nvidia-suspend/hibernate/resume into plain suspend &
  # hibernate units and omits /etc/systemd/system-sleep/nvidia, which causes
  # suspend-then-hibernate and hybrid-sleep to abort with -EIO when
  # NVreg_PreserveVideoMemoryAllocations=1 is set.
  environment.etc."systemd/system-sleep/nvidia" = mkIf nvidiaPmActive {
    source = "${config.hardware.nvidia.package.out}/lib/systemd/system-sleep/nvidia";
    mode = "0755";
  };

  systemd.services = mkIf nvidiaPmActive {
    nvidia-suspend = {
      before = [ "systemd-suspend-then-hibernate.service" ];
      requiredBy = [ "systemd-suspend-then-hibernate.service" ];
    };
    nvidia-hibernate = {
      before = [ "systemd-hybrid-sleep.service" ];
      requiredBy = [ "systemd-hybrid-sleep.service" ];
    };
    nvidia-resume = {
      after = [
        "systemd-suspend-then-hibernate.service"
        "systemd-hybrid-sleep.service"
      ];
      requiredBy = [
        "systemd-suspend-then-hibernate.service"
        "systemd-hybrid-sleep.service"
      ];
    };
  };
}
