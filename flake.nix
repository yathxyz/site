{
  description = "Static personal site for yath";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/1d060086d60cb76a40cf37109f979d88a5bd6396";

  outputs = { self, nixpkgs }:
    let
      forSystems = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" ];
    in {
      packages = forSystems (system:
        let pkgs = nixpkgs.legacyPackages.${system}; in {
          default = pkgs.stdenvNoCC.mkDerivation {
            name = "yath-site";
            src = self;
            nativeBuildInputs = [ pkgs.pandoc ];
            dontConfigure = true;
            buildPhase = "bash build.sh";
            installPhase = ''
              cp -R public "$out"
            '';
          };
        });

      checks = forSystems (system:
        let pkgs = nixpkgs.legacyPackages.${system}; in {
          http = pkgs.runCommand "yath-http-check" {
            nativeBuildInputs = [ pkgs.caddy pkgs.curl ];
          } ''
            bash ${./test.sh} ${self.packages.${system}.default} ${./Caddyfile.site}
            touch "$out"
          '';
        });
    };
}
