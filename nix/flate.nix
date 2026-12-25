# flate isn't in nixpkgs; repackage the upstream release binaries.
# Renovate bumps `version`; nix/update-release-hashes.sh (run by the
# renovate-lock workflow) refreshes the per-platform hashes to match.
{
  lib,
  stdenvNoCC,
  fetchurl,
}:
let
  # renovate: datasource=github-releases depName=home-operations/flate
  version = "0.8.3";
  platforms = {
    x86_64-linux = {
      asset = "linux_amd64";
      hash = "sha256-sBRYTv75zi9lJfDAi6Wqum7hcxByG5T/441si8RO8yI=";
    };
    aarch64-linux = {
      asset = "linux_arm64";
      hash = "sha256-2jrCyQ0Y7agtnHJ32sLl6e5evuB6X2+td9zYnk2e+Kk=";
    };
    x86_64-darwin = {
      asset = "darwin_amd64";
      hash = "sha256-l50WWdwL2+3ZMJBj4fRzAdsRClI/Hat7gciBZL2sjEU=";
    };
    aarch64-darwin = {
      asset = "darwin_arm64";
      hash = "sha256-jDj58rxnZxouogQR3ZMO1mIzQxWiRpv/fThadfD0fBM=";
    };
  };
  platform =
    platforms.${stdenvNoCC.hostPlatform.system}
      or (throw "flate: unsupported system ${stdenvNoCC.hostPlatform.system}");
in
stdenvNoCC.mkDerivation {
  pname = "flate";
  inherit version;

  src = fetchurl {
    url = "https://github.com/home-operations/flate/releases/download/v${version}/flate_${version}_${platform.asset}.tar.gz";
    inherit (platform) hash;
  };

  sourceRoot = ".";
  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 flate "$out/bin/flate"
    runHook postInstall
  '';

  meta = {
    description = "Render and diff Flux GitOps repositories offline";
    homepage = "https://github.com/home-operations/flate";
    license = lib.licenses.agpl3Only;
    mainProgram = "flate";
    platforms = lib.attrNames platforms;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
