{ pkgs, lib, artifactServerPackage, ... }:

{
  home.packages = [
    artifactServerPackage
    # Low priority: a profile that installs its own Node (the workstation's Node 26) wins.
    (lib.lowPrio pkgs.nodejs)
    pkgs.chromium
    pkgs.dejavu_fonts
    pkgs.fontconfig
  ];

  fonts.fontconfig.enable = true;
}
