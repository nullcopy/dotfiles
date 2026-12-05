{ pkgs, ... }:

# Terminal Matrix client for both profiles. Account configuration,
# sessions and encryption keys stay machine-local.
{
  home.packages = [ pkgs.iamb ];
}
