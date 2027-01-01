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
  version = "0.8.4";
  platforms = {
    x86_64-linux = {
      asset = "linux_amd64";
      hash = "sha256-5lUTFiKJ/7jozTP9X8HOtU02mZh8u1plrsS1qDuc1uY=";
    };
    aarch64-linux = {
      asset = "linux_arm64";
      hash = "sha256-ezeBFu2vn8j+hVVPYXpOWECVK+wNtw0Gqo7hRoGXUJ4=";
    };
    x86_64-darwin = {
      asset = "darwin_amd64";
      hash = "sha256-/ryyW66zMTh4BPE2n3bBaVdwgrpOBnQMsm8BzF/4Eoc=";
    };
    aarch64-darwin = {
      asset = "darwin_arm64";
      hash = "sha256-btIkmNv+zGam684NSfNYC9ZhDzvBbTdIS9NLn5KF4Iw=";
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
