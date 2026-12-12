{
  description = "NixOS package for Sioyek Python extensions";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    extensions-src = {
      url = "github:ahrm/sioyek-python-extensions";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      extensions-src,
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      mkPackage =
        pkgs:
        let
          python = pkgs.python3;

          sioyek-extensions = python.pkgs.buildPythonPackage {
            pname = "sioyek";
            version = "0.31.11";

            src = extensions-src;

            pyproject = true;
            build-system = with python.pkgs; [
              hatchling
            ];

            dependencies = with python.pkgs; [
              pymupdf
              regex
              pyqt5
              numpy
              pypdf
              googletrans
              appdirs
              pyperclip
              habanero
              python-slugify
              requests
            ];

            # if import name missmatches
            postPatch = ''
              substituteInPlace src/sioyek/dual_panelify.py \
                --replace-fail "from PyPDF2 import" "from pypdf import"

              substituteInPlace src/sioyek/extract_highlights.py \
                --replace-fail "from PyPDF2 import" "from pypdf import"
            '';

            # Upstream wants 3.1, but we're past that in nixpgs
            pythonRelaxDeps = [
              "googletrans"
            ];

            # Not available in nixpkgs
            # only paper_downloader depends on them
            # TODO build them ourselves or something so everything works
            pythonRemoveDeps = [
              "PyPaperBot"
              "pypaperbot"
              "libgen-api"

              # deprecated, marked unsafe. Replacecd with pypdf
              "PyPDF2"
              "pypdf2"
            ];

            doCheck = false;
          };

          pythonEnv = python.withPackages (_: [
            sioyek-extensions
          ]);

          mkCommand =
            name: module:
            pkgs.writeShellApplication {
              name = "sioyek-${name}";
              text = ''
                exec ${pythonEnv}/bin/python -m sioyek.${module} "$@"
              '';
            };

        in
        pkgs.symlinkJoin {
          name = "sioyek-python-extensions";

          paths = [
            (mkCommand "sioy-embed-annotations" "embed_annotations")
            (mkCommand "sioy-import-annotations" "import_annotations")
            (mkCommand "sioy-extract-highlights" "extract_highlights")
            (mkCommand "sioy-dual-panelify" "dual_panelify")
            (mkCommand "sioy-translate" "translate")
            (mkCommand "sioy-remove-annotation" "remove_annotation")
            (mkCommand "sioy-add-text" "add_text")
          ];
        };

    in
    {
      packages = nixpkgs.lib.genAttrs systems (
        system:
        let
          pkgs = import nixpkgs { inherit system; };
        in
        {
          default = mkPackage pkgs;
        }
      );

      nixosModules.default =
        { pkgs, lib, ... }:
        {

          config = {
            environment.systemPackages = [
              self.packages.${pkgs.system}.default
              pkgs.sioyek
            ];
          };
        };
    };
}
