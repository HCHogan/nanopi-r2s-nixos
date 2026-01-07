# nanopi-r2s-nixos

```nix
nix build .#nanopi-r2s-sdImage
sudo dd if=result/sd-image/*.img of=/dev/sdX bs=4M conv=fsync status=progress
```
