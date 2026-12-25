{ lib, buildGoModule }:

buildGoModule {
  pname = "llm-proxy";
  version = "0.1.1";

  src = ./.;

  vendorHash = null; # use the committed vendor tree, including local module replacements

  # Run the test suite at build time. Catches regressions before deploy.
  doCheck = true;

  meta = {
    description = "Path-prefix reverse proxy with API key injection and JSONL logging";
    license = with lib.licenses; [ mit asl20 ];
    mainProgram = "llm-proxy";
  };
}
