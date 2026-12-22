{ config, const, ... }:
{
  disko.devices.disk.main.content.partitions.root = {
    type = "0FC63DAF-8483-4772-8E79-3D69D8477DE4"; # Linux filesystem
    size = "100%";
    content = const.disko.mkBtrfsLayout { inherit config; };
  };
}
