{ vars, lib, ... }:
let
  inherit (vars) laptopPowerManagement;
  inherit (lib) mkIf;
in
{
  powerManagement = {
    cpuFreqGovernor = mkIf laptopPowerManagement "powersave";
    enable = true;
  };
  services = {
    power-profiles-daemon.enable = laptopPowerManagement;
    thermald.enable = laptopPowerManagement;
    upower.enable = laptopPowerManagement;
    tlp = {
      enable = false;
      settings = {
        STOP_CHARGE_THRESH_BAT0 = 100;
      };
    };
  };
  services.logind.settings.Login = mkIf laptopPowerManagement {
    HandleLidSwitch = "suspend-then-hibernate";
    HandleLidSwitchExternalPower = "hybrid-sleep";
    HandleLidSwitchDocked = "ignore";
  };
  systemd.sleep.settings.Sleep = mkIf laptopPowerManagement {
    HibernateDelaySec = "30min";
  };
  boot.kernel.sysctl = mkIf laptopPowerManagement {
    "vm.dirty_writeback_centisecs" = 1500;
  };
  services.udev.extraRules = mkIf laptopPowerManagement ''
    # Enable PCI runtime PM except on NVMe/VMD (which use native APST + ASPM L1.2)
    ACTION=="add", SUBSYSTEM=="pci", DRIVER!="nvme", DRIVER!="vmd", ATTR{power/control}="auto"
    # Enable SATA AHCI link power management
    ACTION=="add", SUBSYSTEM=="scsi_host", KERNEL=="host*", ATTR{link_power_management_policy}="med_power_with_dipm"
    # Disable spurious ACPI wakeups from USB xHCI and dGPU PCIe root port while lid is shut
    ACTION=="add", SUBSYSTEM=="pci", KERNEL=="0000:00:14.0|0000:00:1c.4", ATTR{power/wakeup}="disabled"
  '';
  systemd.tmpfiles.rules = mkIf laptopPowerManagement [
    "z /sys/class/powercap/intel-rapl:0/energy_uj 0444 root root -"
  ];
}
