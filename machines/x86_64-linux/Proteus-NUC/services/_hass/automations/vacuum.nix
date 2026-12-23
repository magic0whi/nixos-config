{ lib, const, ... }: {
  id = "1794326070723";
  alias = "Vacuum at noon when nobody is home";
  triggers = lib.singleton {
    trigger = "time";
    at = "12:00:00";
  };
  conditions = lib.singleton {
    condition = "zone.not_in_zone";
    # HA slugifies the person's name into the entity ID
    target.entity_id = "person.${lib.toLower "${const.user.given}_${const.user.family}"}";
    options.zone = "zone.home";
  };
  actions = lib.singleton {
    action = "vacuum.start";
    target.entity_id = "vacuum.roborock_m1s_a0b0_robot_cleaner_2";
  };
}
