{
  description = "NixOS self-hosting setup";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs = { self, nixpkgs, ... }:
    let
      system = "x86_64-linux";
    in
    {
      nixosConfigurations = {
        homeserver = nixpkgs.lib.nixosSystem {
          inherit system;
          modules = [ ./hosts/homeserver/configuration.nix ];
        };

        vm = nixpkgs.lib.nixosSystem {
          inherit system;
          modules = [ ./hosts/vm/configuration.nix ];
        };
      };
    };
}
