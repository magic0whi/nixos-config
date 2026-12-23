{ lib, ... }: [
  {
    id = "1794391086968";
    alias = "Late night lights off";
    triggers = lib.singleton {
      trigger = "time";
      at = "22:00:00";
    };
    actions = lib.singleton {
      action = "light.turn_off";
      target.entity_id = [
        "light.nineam_t06_cc73_ambient_light"
        "light.zhimi_ma4_4baf_indicator_light_2"
      ];
    };
  }
  {
    id = "1794391213757";
    alias = "Morning lights on";
    triggers = lib.singleton {
      trigger = "time";
      at = "06:30:00";
    };
    actions = lib.singleton {
      action = "light.turn_on";
      target.entity_id = "light.zhimi_ma4_4baf_indicator_light_2";
    };
  }
  (
    let
      lights = [
        "light.yeelink_mbulb3_787b_light_2" # Light 1
        "light.yeelink_mbulb3_39ee_light_2" # Light 3
        "light.yeelink_mbulb3_1bbe_light" # Light 4
        "light.yeelink_mbulb3_98cf_light" # Light 5
        "light.yeelink_mbulb3_4eed_light" # Light 6
        "light.yeelink_mbulb3_4176_light" # Light 7
        "light.yeelink_mbulb3_8d5b_light" # Light 8
        "light.yeelink_mbulb3_a167_light" # Light 9
      ];
    in
    {
      id = "1795477152102";
      alias = "Adaptive lights driver";
      triggers = [
        {
          trigger = "state";
          to = [ "on" ];
          entity_id = lights;
        }
        {
          trigger = "time_pattern";
          minutes = "/5";
        }
      ];
      actions = lib.singleton {
        action = "script.adaptive_light_color_temp";
        data = {
          warm_kelvin = 2700;
          cool_kelvin = 6500;
          inherit lights;
        };
      };
    }
  )
]
