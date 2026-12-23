{ lib, ... }: {
  id = "1794391415474";
  alias = "Maximium fan speed on hood";
  triggers = lib.singleton {
    trigger = "fan.turned_on";
    target.entity_id = "fan.viomi_v5_d274_hood_2";
  };
  actions = lib.singleton {
    action = "fan.set_percentage";
    target.entity_id = "fan.viomi_v5_d274_hood_2";
    data.percentage = 100;
  };
}
