# lg — the let-go Clojure dialect's native compiler and runtime (nooga/let-go, the nnunley fork).
#
# Pinned to the commit let-go-wasmgc's checks run against (its checks/env.sh names the binary
# lg-<first 10 of the rev>), so a fleet worker runs the same lg as the dev box. Plain Go, no cgo.
# Built on a Nix host (the macOS dev box has no Nix); see the `nix-packaging` skill.
{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:

buildGoModule rec {
  pname = "let-go";
  # no tag at the pin; the last one before it is v1.13.0
  version = "1.13.0-unstable-2026-10-09";

  src = fetchFromGitHub {
    owner = "nnunley";
    repo = "let-go";
    rev = "e9789b7d534cce6a570fc0781f220f07c30be17e";
    hash = "sha256-OcqaxQUsHNwcdmZzpfHRC/oH62PMLmKZUhrwgItwZyo=";
  };

  vendorHash = "sha256-Y0VE2yhoi73qjQiZMtdkgT4ON4c2z5hKR0QBGKxG95I=";

  # the lg binary is the module root; cmd/ holds dev tools
  subPackages = [ "." ];
  env.CGO_ENABLED = 0;
  ldflags = [ "-s" "-w" ];
  # upstream's suite is long and runs in its own CI
  doCheck = false;

  postInstall = ''
    mv $out/bin/let-go $out/bin/lg
    ln -s lg $out/bin/lg-${builtins.substring 0 10 src.rev}
  '';

  meta = {
    description = "let-go: a Clojure dialect compiled to Go, native lg binary";
    homepage = "https://github.com/nnunley/let-go";
    license = lib.licenses.mit;
    mainProgram = "lg";
  };
}
