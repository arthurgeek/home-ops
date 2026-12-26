# topf isn't in nixpkgs; repackage the upstream release binaries.
# Renovate bumps `version`; nix/update-release-hashes.sh (run by the
# renovate-lock workflow) refreshes the per-platform hashes to match.
{
  lib,
  stdenvNoCC,
  fetchurl,
}:
let
  # renovate: datasource=github-releases depName=postfinance/topf
  version = "0.7.0";
  platforms = {
    x86_64-linux = {
      asset = "linux_amd64";
      hash = "sha256-3f2MztXGKYsbvSv7JuQerUdPvsC4uhYkUV3yz/gyb30=";
    };
    aarch64-linux = {
      asset = "linux_arm64";
      hash = "sha256-3Yu7sPaVrBHA4Vc+89LLCvI1RXgu7wDbro/ynuarLQQ=";
    };
    x86_64-darwin = {
      asset = "darwin_amd64";
      hash = "sha256-V/5MojpJsHAO4dHmFHnnf9oJX5ACic9MenvXIEoKatM=";
    };
    aarch64-darwin = {
      asset = "darwin_arm64";
      hash = "sha256-0qcd2OSbJlqNvmIbvEK4TCcupGwmj+W7Kq47AaFbxE8=";
    };
  };
  platform =
    platforms.${stdenvNoCC.hostPlatform.system}
      or (throw "topf: unsupported system ${stdenvNoCC.hostPlatform.system}");
in
stdenvNoCC.mkDerivation {
  pname = "topf";
  inherit version;

  src = fetchurl {
    url = "https://github.com/postfinance/topf/releases/download/v${version}/topf_${platform.asset}.tar.gz";
    inherit (platform) hash;
  };

  sourceRoot = ".";
  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 topf "$out/bin/topf"
    runHook postInstall
  '';

  meta = {
    description = "Talos Orchestrator by PostFinance";
    homepage = "https://github.com/postfinance/topf";
    mainProgram = "topf";
    platforms = lib.attrNames platforms;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
