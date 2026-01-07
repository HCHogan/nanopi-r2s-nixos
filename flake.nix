{
  description = "NanoPi R2S NixOS sdImage (bootable, SSH, trusted-users)";

  nixConfig = {
    extra-substituters = [ "https://eh5.cachix.org" ];
    extra-trusted-public-keys = [
      "eh5.cachix.org-1:pNWZ2OMjQ8RYKTbMsiU/AjztyyC8SwvxKOf6teMScKQ="
    ];
  };

  inputs = {
    nixpkgs.url = "nixpkgs";
    eh5 = {
      url = "github:EHfive/flakes";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, eh5 }:
    let
      system = "aarch64-linux";
      lib = nixpkgs.lib;

      nixos = lib.nixosSystem {
        inherit system;
        modules = [
          ({ modulesPath, ... }: {
            imports = [ (modulesPath + "/installer/sd-card/sd-image-aarch64.nix") ];
          })

          ({ config, pkgs, ... }:
            let
              uboot = eh5.packages.${system}.ubootNanopiR2s;
            in
            {
              nix.settings.experimental-features = [ "nix-command" "flakes" ];

              nix.settings.trusted-users = [ "root" "nixos" ];

              networking.hostName = "r2s";
              time.timeZone = "Asia/Singapore";

              boot.loader.grub.enable = false;
              boot.loader.generic-extlinux-compatible.enable = true;

              boot.kernelParams = [
                "console=ttyS2,1500000"
                "earlycon=uart8250,mmio32,0xff130000"
                "loglevel=4"
              ];

              hardware.deviceTree.enable = true;
              hardware.deviceTree.name = "rockchip/rk3328-nanopi-r2s.dtb";

              networking.useNetworkd = true;
              systemd.network.enable = true;
              systemd.network.networks."10-ether" = {
                matchConfig.Type = "ether";
                networkConfig.DHCP = "yes";
              };
              services.resolved.enable = true;

              services.openssh.enable = true;
              services.openssh.openFirewall = true;
              services.openssh.settings = {
                PasswordAuthentication = true;
                KbdInteractiveAuthentication = true;
                PermitRootLogin = "no";
              };

              users.users.nixos = {
                isNormalUser = true;
                extraGroups = [ "wheel" ];
                initialPassword = "nixos";
              };
              security.sudo.wheelNeedsPassword = false;

              sdImage.compressImage = false;

              sdImage.firmwarePartitionOffset = 16;

              sdImage.postBuildCommands = ''
                dd if=${uboot}/idbloader.img of=$img conv=fsync,notrunc bs=512 seek=64
                dd if=${uboot}/u-boot.itb    of=$img conv=fsync,notrunc bs=512 seek=16384
              '';

              system.stateVersion = "25.11";
            })
        ];
      };
    in
    {
      nixosConfigurations.nanopi-r2s = nixos;

      packages.${system} = {
        nanopi-r2s-sdImage = nixos.config.system.build.sdImage;
        default = nixos.config.system.build.sdImage;
      };
    };
}

