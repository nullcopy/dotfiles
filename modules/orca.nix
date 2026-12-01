{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
{
  home.packages = [ inputs.infra.packages.${pkgs.stdenv.hostPlatform.system}.orca-ide ];

  xdg.mimeApps.defaultApplications = lib.mkIf config.xdg.mimeApps.enable {
    "x-scheme-handler/orca" = [ "orca-ide.desktop" ];
  };
}
