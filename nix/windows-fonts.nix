{
  fetchurl,
  runCommand,
  unzip,
}:

let
  moralerspace = fetchurl {
    url = "https://github.com/yuru7/moralerspace/releases/download/v2.0.0/MoralerspaceHWJPDOC_v2.0.0.zip";
    sha256 = "3598729cb4693ff74fe32695fac167991d6bee55fc1649281aab64f311624907";
  };

  sourceHanSans = fetchurl {
    url = "https://github.com/adobe-fonts/source-han-sans/releases/download/2.005R/17_SourceHanSansJP.zip";
    sha256 = "076a167394a2bf125a7ab13164a5ea1ce529b988d867c11052e83473b2a704f1";
  };
in
runCommand "windows-fonts" { nativeBuildInputs = [ unzip ]; } ''
  mkdir -p $out
  unzip -j ${moralerspace} '*.ttf' -d $out
  unzip -j ${sourceHanSans} '*.otf' -d $out
''
