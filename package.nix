{
  lib,
  stdenv,
  fetchurl,
  appimageTools,
  autoPatchelfHook,
  makeWrapper,
  addDriverRunpath,
  dbus,
  fontconfig,
  freetype,
  libGL,
  libxkbcommon,
  wayland,
  libdecor,
  vulkan-loader,
  libx11,
  libxcursor,
  libxext,
  libxi,
  libxrandr,
  libxrender,
  libxtst,
  libxxf86vm,
  glfw3-minecraft,
  openal,
  alsa-lib,
  libjack2,
  libpulseaudio,
  pipewire,
  udev,
  flite,
  pciutils,
  xrandr,
  jdk8,
  jdk17,
  jdk21,
  jdk25,
  jdks ? [
    jdk25
    jdk21
    jdk17
    jdk8
  ],
}:

let
  # Libraries the launcher itself dlopens, so autoPatchelf can't see them.
  appLibs = [
    dbus
    libGL
    libxkbcommon
    wayland
    vulkan-loader
    libx11
    libxcursor
    libxi
    libxrandr
    libxrender
  ];

  # Same set nixpkgs' prismlauncher puts on LD_LIBRARY_PATH for the game.
  gameLibs = [
    (lib.getLib stdenv.cc.cc)
    glfw3-minecraft
    openal
    alsa-lib
    libjack2
    libpulseaudio
    pipewire
    libGL
    libx11
    libxcursor
    libxext
    libxrandr
    libxxf86vm
    # AWT in JDKs the launcher downloads (Nix JDKs carry their own rpath).
    libxi
    libxrender
    libxtst
    wayland
    libdecor
    libxkbcommon
    udev
    vulkan-loader
    flite
  ];

  gamePrograms = [
    pciutils
    xrandr
  ];
in
stdenv.mkDerivation (finalAttrs: {
  pname = "oneclient";
  version = "2.16.1";

  src = fetchurl {
    url = "https://github.com/Polyfrost/OneLauncher/releases/download/oneclient-${finalAttrs.version}/OneClient_${finalAttrs.version}_linux_x86_64.AppImage";
    hash = "sha256-meVI9fzJ/ITh78RBavXTOaxH3vMako2xorWMDU1KLJE=";
  };

  contents = appimageTools.extract { inherit (finalAttrs) pname version src; };

  dontUnpack = true;
  strictDeps = true;
  # Upstream already ran patchelf on the binary; stripping it after that
  # corrupts the program headers and it segfaults on start.
  dontStrip = true;

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = [
    (lib.getLib stdenv.cc.cc)
    fontconfig
    freetype
    libGL
  ];

  runtimeDependencies = map lib.getLib appLibs;

  installPhase = ''
    runHook preInstall

    install -Dm755 $contents/usr/bin/oneclient_app $out/bin/oneclient_app
    mkdir -p $out/share
    cp -r --no-preserve=mode $contents/usr/share/icons $out/share/icons

    install -Dm644 $contents/usr/share/applications/oneclient_app.desktop \
      $out/share/applications/org.polyfrost.OneClient.desktop
    substituteInPlace $out/share/applications/org.polyfrost.OneClient.desktop \
      --replace-fail 'Exec=oneclient_app' 'Exec=oneclient %u'
    echo 'MimeType=x-scheme-handler/oneclient;' >> $out/share/applications/org.polyfrost.OneClient.desktop

    # The release binary has a Sentry DSN compiled in, so crash reporting is
    # turned off through the settings override instead.
    wrapProgram $out/bin/oneclient_app \
      --prefix PATH : ${lib.makeBinPath (jdks ++ gamePrograms)} \
      --prefix LD_LIBRARY_PATH : ${addDriverRunpath.driverLink}/lib:${lib.makeLibraryPath gameLibs} \
      --set ONECLIENT_LAUNCHER_EXE $out/bin/oneclient \
      --set ONECLIENT_DISABLE_JAVA_AUTOINSTALL 1 \
      --set ONECLIENT_DISABLE_AUTOUPDATE 1 \
      --set ONECLIENT_SETTING_CRASH_REPORTING false

    ln -s oneclient_app $out/bin/oneclient

    runHook postInstall
  '';

  # There is no headless mode, but the launcher logs its version before it
  # looks for a display. This catches a binary that patching broke.
  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    HOME=$(mktemp -d) timeout 30 $out/bin/oneclient > launch.log 2>&1 || true
    if ! grep -F "OneClient v$version " launch.log; then
      echo "oneclient did not start:"
      cat launch.log
      exit 1
    fi

    runHook postInstallCheck
  '';

  passthru.updateScript = [
    "nix-update"
    "--flake"
    "oneclient"
    "--version-regex"
    "oneclient-(.*)"
  ];

  meta = {
    description = "Open source Minecraft launcher by Polyfrost";
    homepage = "https://polyfrost.org/projects/oneclient";
    changelog = "https://github.com/Polyfrost/OneLauncher/blob/oneclient-${finalAttrs.version}/CHANGELOG.md";
    license = lib.licenses.gpl3Only;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "oneclient";
    platforms = [ "x86_64-linux" ];
  };
})
