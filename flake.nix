{
  description = "Local server for trevarj.github.io";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { nixpkgs, ... }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      serve = pkgs.writeShellScript "serve-site" ''
        echo "Serving site at http://127.0.0.1:''${PORT:-8000}/"
        exec ${pkgs.python3}/bin/python3 -m http.server "''${PORT:-8000}" --bind 127.0.0.1
      '';
    in
    {
      devShells.${system}.default = pkgs.mkShell {
        packages = with pkgs; [
          curl
          jq
          libxml2
          wget
          python3
        ];
      };

      apps.${system}.default = {
        type = "app";
        program = "${serve}";
        meta.description = "Serve the site locally with Python";
      };
    };
}
