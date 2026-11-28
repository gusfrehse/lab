{
  description = "NixOS self-hosting setup";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

  outputs = { self, nixpkgs, ... }:
    let
      system = "x86_64-linux";

      commonModules = [
        ./modules/base.nix
        ./modules/networking.nix
        ./modules/ssh.nix
        ./modules/admin.nix
        ./modules/services/nginx.nix
      ];
    in
    {
      nixosConfigurations = {
        homeserver = nixpkgs.lib.nixosSystem {
          inherit system;
          modules = commonModules ++ [
            ./hosts/homeserver/configuration.nix
          ];
        };

        vm = nixpkgs.lib.nixosSystem {
          inherit system;
          modules = commonModules ++ [
            ./hosts/vm/configuration.nix
          ];
        };
      };
    };
}
