# StarFive's vendor kernel (nur-packages' `linux-starfive-vf2`): mainline still lacks
# the JH7110 display pipeline and the ESWIN ECR6600U USB WiFi driver
{ pkgs, ... }:
{
  boot.kernelPackages = pkgs.linuxPackagesFor pkgs.linux-starfive-vf2;
}
