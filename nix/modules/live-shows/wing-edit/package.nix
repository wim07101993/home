{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  copyDesktopItems,
  makeDesktopItem,
  alsa-lib,
  curl,
  freetype,
  gtk3,
  libx11,
  libxcursor,
  libxext,
  libxinerama,
  libxrandr,
  libxscrnsaver,
  dejavu_fonts,
  liberation_ttf,
}:

stdenv.mkDerivation {
  pname = "wing-edit";

  # Behringer's CDN puts every file under a hash of its own, so a newer
  # version's URL cannot be derived from this one: ./update.sh reads it off the
  # WING product page and rewrites these three lines.
  version = "3.3.4";
  src = fetchurl {
    url = "https://cdn-media.empowertribe.com/599439501e1f45e3a300714e66a1b035/Wing-Edit_LINUX_3.3.4.tar.gz";
    hash = "sha256-eItbt7AY61HLQ7n0+eRWWt12Ns089sQT63oCG53yGAs=";
  };

  # The binary sits at the top of the archive, in no directory.
  sourceRoot = ".";

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    copyDesktopItems
  ];

  buildInputs = [
    alsa-lib
    curl
    freetype
    stdenv.cc.cc.lib
  ];

  # JUCE opens these by name at runtime instead of linking them.
  runtimeDependencies = [
    gtk3
    libx11
    libxcursor
    libxext
    libxinerama
    libxrandr
    libxscrnsaver
  ];

  # JUCE looks for fonts in the <dir> entries of /etc/fonts/fonts.conf. On NixOS
  # that names a minimal DejaVu only; the system's fonts are listed in conf.d,
  # which JUCE does not read.
  installPhase = ''
    runHook preInstall
    install -Dm755 WING-Edit $out/libexec/wing-edit/WING-Edit
    makeWrapper $out/libexec/wing-edit/WING-Edit $out/bin/wing-edit \
      --set-default JUCE_FONT_PATH "${dejavu_fonts}/share/fonts;${liberation_ttf}/share/fonts"
    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "wing-edit";
      desktopName = "WING Edit";
      comment = "Remote control for Behringer WING mixers";
      exec = "wing-edit";
      # The archive ships no icon.
      icon = "audio-card";
      categories = [ "Audio" "AudioVideo" ];
    })
  ];

  meta = {
    description = "Behringer's editor for the WING mixers";
    homepage = "https://www.behringer.com/en/wing/wing-black";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "wing-edit";
  };
}
