{
  description = "Local server for trevarj.github.io";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  inputs.poogo = {
    url = "github:trevarj/poogo";
    flake = false;
  };

  outputs =
    { nixpkgs, poogo, ... }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      poogoScript = builtins.replaceStrings
        [
          "source ~/.config/poogo/config.env"
          ''<meta charset=\"UTF-8\">''
        ]
        [
          "SITE_URL=https://trevs.site\n  GH_TOKEN=\${GH_TOKEN:-}"
          ''<meta charset=\"UTF-8\">
            <meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">''
        ]
        (builtins.readFile "${poogo}/poogo");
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
          (writeShellScriptBin "poogo" poogoScript)
        ];
      };

      apps.${system}.default = {
        type = "app";
        program = "${serve}";
        meta.description = "Serve the site locally with Python";
      };
    };
}
