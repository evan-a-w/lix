{
  inputs,
  self,
  config,
  ...
}: let
  mkHome = system: modules:
    inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = import inputs.nixpkgs {
        inherit system;
        config.allowUnfree = true;
        nixpkgs.config.cudaSupport = true;

        overlays = [
          self.overlays.default
        ];
      };

      # this injects lix as an arg in all modules
      extraSpecialArgs = {
        inherit inputs self;
        lix = config.lix;
      };

      # adds lix sharedModules to config
      modules = modules ++ config.lix.home.sharedModules;
    };

  # one home config per server host (see nixos/hosts/servers), for the same
  # architecture as that host's NixOS config
  servers = inputs.nixpkgs.lib.mapAttrs' (host: _:
    inputs.nixpkgs.lib.nameValuePair "lloyd@${host}"
    (mkHome self.nixosConfigurations.${host}.pkgs.stdenv.hostPlatform.system [./users/server]))
  (import ../nixos/hosts/servers);
in {
  flake.homeConfigurations =
    {
      "lloyd@desktop" = mkHome "x86_64-linux" [./users/lloyd/desktop.nix];
      "lloyd@laptop" = mkHome "x86_64-linux" [./users/lloyd/laptop.nix];
      "evan@server-crivan" = mkHome "x86_64-linux" [./users/evan/desktop.nix];
      "evan@wsl" = mkHome "x86_64-linux" [./users/evan/wsl.nix];
      "evan@mac" = mkHome "aarch64-darwin" [./users/evan/mac.nix];
    }
    // servers;
}
