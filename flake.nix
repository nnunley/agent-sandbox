{
  description = "Agent Sandbox: Firecracker micro-VMs on Incus via NixOS";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.11";
    # only for toolchains 25.11 lacks (let-go needs Go 1.27)
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    microvm = {
      url = "github:microvm-nix/microvm.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, nixpkgs-unstable, microvm }: let
    system = "x86_64-linux";
    pkgs = nixpkgs.legacyPackages.${system};
    unstable = nixpkgs-unstable.legacyPackages.${system};
    linuxPkgs = pkgs; # NixOS container workers read from a shared nix store on Linux
  in {
    # Project Nix packages (built on a Nix host — the macOS dev box has no Nix; see the
    # `nix-packaging` skill). One attribute set: `packages.${system}.x = …` twice is an
    # eval error ("dynamic attribute already defined").
    packages.${system} = {
      # cxdb = the StrongDM cxdb context store, S3-sync feature-gated off.
      cxdb = pkgs.callPackage ./pkgs/cxdb { };
      # serf = prime-radiant's headless multi-provider coding agent (native Ollama). The fleet's
      # ollama-local implementer, replacing the claude-code + claude-code-router chain. Derivation
      # lives in fleet-worker/ (delivered to workers + cache publisher); referenced from there.
      serf = pkgs.callPackage ./fleet-worker/serf.nix { };
      # let-go = lg at the commit let-go-wasmgc's checks pin (lg-e9789b7d53); Go 1.27 from unstable.
      let-go = unstable.callPackage ./pkgs/let-go {
        buildGoModule = unstable.buildGoModule.override { go = unstable.go_1_27; };
      };
    };

    nixosConfigurations.agent-host = nixpkgs.lib.nixosSystem {
      inherit system;
      modules = [
        # Incus/LXC container support (boot.isContainer, filesystems, etc.)
        "${nixpkgs}/nixos/modules/virtualisation/lxc-container.nix"
        microvm.nixosModules.host
        ./host/configuration.nix
      ];
    };

    devShells.${system} = {
      # A worker running let-go-wasmgc's checks: the pinned lg, the let-go tree its driver reads
      # (LETGO), and what the check scripts call. Its checks/env.sh takes LG and LETGO as given.
      let-go-wasmgc = let lg = self.packages.${system}.let-go; in pkgs.mkShell {
        name = "let-go-wasmgc-worker";
        packages = with pkgs; [ lg bash coreutils gnugrep gnused gawk findutils diffutils git python3 binaryen ];
        shellHook = ''
          export LG=${lg}/bin/lg-${builtins.substring 0 10 lg.src.rev}
          export LETGO=${lg.src}
        '';
      };

      # devShell for dispatcher development and worker toolchain.
      # This closure is built once and populated into the shared nix store volume,
      # allowing NixOS workers to access tools without repeating builds.
      default = linuxPkgs.mkShell {
        name = "dispatcher-dev";
        description = "Dispatcher development shell with git, go, gnumake";
        buildInputs = with linuxPkgs; [
          git
          go
          gnumake
          pkg-config
          bash
          perl # dev tooling (patch authoring, text munging) — e.g. cxdb packaging edits
        ];
      };
    };
  };
}
