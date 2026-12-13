lib: {
  id = "1794326070723";
  alias = "Vacuum at noon when nobody is home";
  triggers = lib.singleton {
    trigger = "time";
    at = "12:00:00";
  };
  conditions = lib.singleton {
    condition = "zone.not_in_zone";
    target.entity_id = "person.proteus_qian";
    options.zone = "zone.home";
  };
  actions = lib.singleton {
    action = "vacuum.start";
    target.entity_id = "vacuum.roborock_m1s_a0b0_robot_cleaner_2";
  };
}
