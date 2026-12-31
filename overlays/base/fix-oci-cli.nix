# oci-cli pins python-dateutil<3.0.0, while nixpkgs ships 4.0.0 (oci already relaxes it)
_final: prev: {
  oci-cli = prev.oci-cli.overridePythonAttrs (old: {
    pythonRelaxDeps = (old.pythonRelaxDeps or [ ]) ++ [ "python-dateutil" ];
  });
}
