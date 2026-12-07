{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-cmake_3.url = "github:NixOS/nixpkgs/10ab3b0924fb6183a9f87c09ddb3bd65b16f3bf4";

    flake-parts.url = "github:hercules-ci/flake-parts";
    flake-parts.inputs.nixpkgs-lib.follows = "nixpkgs";
  };

  outputs = inputs:
    inputs.flake-parts.lib.mkFlake {inherit inputs;} {
      systems = ["x86_64-linux"];

      perSystem = {
        system,
        config,
        pkgs,
        lib,
        ...
      }: let
        pypkgs = pkgs.python3Packages;
        version = "git";
      in {
        _module.args.pkgs = import inputs.nixpkgs {
          inherit system;

          config.problems.handlers = {
            "gtk+".broken = "warn";
          };

          overlays = [
            (self: super: {
              cmake_3 = inputs.nixpkgs-cmake_3.legacyPackages.${system}.cmake;
            })
          ];
        };

        packages.lcm = pkgs.lcm.overrideAttrs (prev: {
          nativeBuildInputs =
            prev.nativeBuildInputs
            ++ (with pkgs; [
              ninja
              pcre2

              # language support
              go
              lua
              openjdk
              pypkgs.python
            ]);

          buildInputs =
            prev.buildInputs
            ++ (with pkgs; [
              libsysprof-capture
            ]);

          outputs = ["out"];
        });

        packages.libbot2 = pkgs.stdenv.mkDerivation (final: {
          pname = "libbot2";
          version = lib.substring 0 8 final.src.rev;

          src = pkgs.fetchFromGitHub {
            owner = "libbot2";
            repo = "libbot2";
            rev = "23613a8cfd87f796703552c1ecc019b485a83e44";
            hash = "sha256-lTcA6W4yjL94dITq5Ti2DFavcX0MJBJF/rbK8FMMlQk=";
          };

          patches = [./patches/libbot2-huge-val.patch];

          __strictDeps = true;

          nativeBuildInputs = with pkgs; [
            cmake_3
            openjdk11
            pkg-config

            pypkgs.python
            pypkgs.distutils
          ];

          buildInputs = with pkgs; [
            freeglut
            glib
            gtk2
            libGL
            libGLU
            libsysprof-capture
            pcre2

            config.packages.lcm
          ];

          dontUseCmakeConfigure = true;
          dontInstall = true;

          preBuild = ''
            makeFlagsArray+=(CFLAGS="-Wno-incompatible-pointer-types")
            makeFlagsArray+=(BUILD_PREFIX="$out")
          '';
        });

        packages.data-generation = pkgs.stdenv.mkDerivation (final: {
          pname = "data-generation";
          inherit version;

          src = ./data_generation;

          patches = [
            (pkgs.fetchpatch {
              url = "https://github.com/scchow/MPNet/commit/70d3cef428891fd3600d2325e4d21089c2bce816.patch";
              hash = "sha256-NtmQ73mWxg073OXWLs1FWphI4zONSb930lSD2Lzt7RA=";
              stripLen = 1;
            })
            ./patches/data-generation-ambiguous-ref.patch
          ];

          __strictDeps = true;

          nativeBuildInputs = with pkgs; [
            cmake_3
            openjdk11
            pkg-config

            autoPatchelfHook
          ];

          buildInputs = with pkgs; [
            freeglut
            fribidi
            glib
            gtk2
            libdatrie
            libGL
            libGLU
            libselinux
            libsepol
            libsysprof-capture
            libthai
            libxdmcp
            pcre2
            util-linux

            config.packages.libbot2
            config.packages.lcm
          ];

          dontUseCmakeConfigure = true;
          dontInstall = true;

          preBuild = ''
            makeFlagsArray+=(BUILD_PREFIX="$out")
          '';
        });

        # used for the actual MPNet scripts
        devShells.default = pkgs.mkShellNoCC {
          packages = [
            config.packages.data-generation
            (pypkgs.python.withPackages (p: [
              p.nltk
              p.numpy
              p.pillow
              p.torch
              p.torchvision
            ]))
          ];
        };
      };
    };
}
