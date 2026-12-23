{ lib, ... }: [
  {
    id = "1794362937366";
    alias = "Air purifier - follow PM2.5";
    description = "Set fan speed based on PM2.5";
    mode = "restart";
    triggers = [
      {
        id = "high_pm2_5";
        trigger = "numeric_state";
        entity_id = [ "sensor.zhimi_ua2_8470_pm25_density_2" ];
        above = 20;
        for.minutes = 1;
      }
      {
        id = "clean";
        trigger = "numeric_state";
        entity_id = "sensor.zhimi_ua2_8470_pm25_density_2";
        below = 15;
        for.minutes = 5;
      }
      {
        id = "boost_done";
        trigger = "state";
        entity_id = [ "script.speed_up_30_min" ];
        from = [ "on" ];
        to = [ "off" ];
      }
    ];
    conditions = lib.singleton {
      condition = "state";
      entity_id = "script.speed_up_30_min";
      state = [ "off" ];
    };
    actions = lib.singleton {
      choose = [
        # High PM2.5
        {
          conditions = lib.singleton {
            condition = "trigger";
            id = "high_pm2_5";
          };
          sequence = lib.singleton {
            action = "fan.set_percentage";
            target.entity_id = "fan.zhimi_ua2_8470_air_purifier_2";
            data.percentage = 100;
          };
        }
        # If clean
        {
          conditions = lib.singleton {
            condition = "trigger";
            id = "clean";
          };
          sequence = lib.singleton {
            action = "fan.set_preset_mode";
            target.entity_id = "fan.zhimi_ua2_8470_air_purifier_2";
            data.preset_mode = "Auto";
          };
        }
      ];
    };
  }
  {
    id = "1794457564209";
    alias = "Air purifier fan follows NUC CPU temp";
    description = "Follows NUC CPU temp in Favorite mode. A fan level set manually from HA becomes the minimum; set it to 0 to clear.";
    mode = "queued";
    max_exceeded = "silent";
    triggers = [
      {
        id = "fan_level";
        trigger = "state";
        entity_id = "number.zhimi_ma4_4baf_favorite_fan_level_2";
      }
      {
        id = "temp";
        trigger = "state";
        entity_id = "sensor.nuc_cpu_package_temp_smoothed";
      }
    ];
    conditions = [
      {
        condition = "state";
        entity_id = "fan.zhimi_ma4_4baf_air_purifier_2";
        state = "on";
      }
      {
        condition = "state";
        entity_id = "fan.zhimi_ma4_4baf_air_purifier_2";
        attribute = "preset_mode";
        state = "Favorite";
      }
    ];
    actions = lib.singleton {
      choose = [
        {
          conditions = [
            {
              condition = "trigger";
              id = "fan_level";
            }
            "{{ trigger.to_state.context.user_id is not none and trigger.to_state.state | is_number }}"
          ];
          sequence = lib.singleton {
            action = "input_number.set_value";
            target.entity_id = "input_number.purifier_min_fan_level";
            data.value = "{{ trigger.to_state.state | int }}";
          };
        }
        {
          conditions = [
            {
              condition = "trigger";
              id = "temp";
            }
            "{{ trigger.to_state.state | is_number }}"
          ];
          sequence = [
            {
              variables = {
                fan_max = 14;
                t_min = 50;
                t_max = 90;
              };
            }
            {
              variables.level = lib.concatStrings [
                "{% set lv = remap(trigger.to_state.state | float, t_min, t_max, 0, fan_max, steps=fan_max, edges='clamp') | round %}"
                # `int(0)` default to 0, otherwise raise error
                "{% set floor = states('input_number.purifier_min_fan_level') | int(0) %}"
                "{{ clamp(lv, floor, fan_max) }}"
              ];
            }
            # If not already current level
            { condition = "{{ level != states('number.zhimi_ma4_4baf_favorite_fan_level_2') | int(-1) }}"; }
            {
              action = "number.set_value";
              target.entity_id = "number.zhimi_ma4_4baf_favorite_fan_level_2";
              data.value = "{{ level }}";
            }
          ];
        }
      ];
    };
  }
]
