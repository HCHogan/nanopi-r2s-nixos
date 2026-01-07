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
            # SD 镜像生成模块
            imports = [ (modulesPath + "/installer/sd-card/sd-image-aarch64.nix") ];
          })

          ({ config, pkgs, ... }:
            let
              # EHfive 的 NanoPi R2S U-Boot 包（包含 idbloader.img / u-boot.itb）
              uboot = eh5.packages.${system}.ubootNanopiR2s;
            in
            {
              # 让 nix build 环境也能用 flakes
              nix.settings.experimental-features = [ "nix-command" "flakes" ];

              # 你要的：把 nixos 用户加入 trusted-users
              nix.settings.trusted-users = [ "root" "nixos" ];

              networking.hostName = "r2s";
              time.timeZone = "Asia/Singapore";

              # U-Boot 一般走 extlinux
              boot.loader.grub.enable = false;
              boot.loader.generic-extlinux-compatible.enable = true;

              # 串口（可选，但对救砖非常有用）
              boot.kernelParams = [
                "console=ttyS2,1500000"
                "earlycon=uart8250,mmio32,0xff130000"
                "loglevel=4"
              ];

              # DTB（主线内核一般带这个）
              hardware.deviceTree.enable = true;
              hardware.deviceTree.name = "rockchip/rk3328-nanopi-r2s.dtb";

              # DHCP：不猜网卡名，见到以太网就 DHCP
              networking.useNetworkd = true;
              systemd.network.enable = true;
              systemd.network.networks."10-ether" = {
                matchConfig.Type = "ether";
                networkConfig.DHCP = "yes";
              };
              services.resolved.enable = true;

              # SSH：先能连上再说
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

              # ===== 生成镜像 + 注入 Rockchip bootloader =====
              sdImage.compressImage = false;

              # 预留 16MiB 空洞，避免 dd 覆盖分区
              sdImage.firmwarePartitionOffset = 16;

              # 把 bootloader 写进镜像固定扇区（RK3328 常规做法）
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

