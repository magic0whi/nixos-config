{ lib, ... }: {
  id = "1797152400000";
  alias = "Turn on appliances after power restore";
  description = "Devices boot up off after a power cut; turn them back on once they reconnect.";
  mode = "parallel";
  triggers = lib.singleton {
    trigger = "state";
    entity_id = [
      "fan.zhimi_ma4_4baf_air_purifier_2" # zhimi.airpurifier.ma4
      "fan.zhimi_ua2_8470_air_purifier_2" # zhimi.airp.ua2
      "humidifier.dmaker_22l_02f1_dehumidifier_2" # dmaker.derh.22l
    ];
    from = "unavailable";
    to = "off";
  };
  # TODO: may not necessary
  # Ignore brief connectivity blips (up to 30s) so a device switched off on purpose stays off
  conditions = lib.singleton "{{ (trigger.to_state.last_changed - trigger.from_state.last_changed).total_seconds() >= 30 }}";
  actions = lib.singleton {
    action = "homeassistant.turn_on";
    target.entity_id = "{{ trigger.entity_id }}";
  };
}
