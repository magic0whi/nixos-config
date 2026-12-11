lib: {
  speed_up_30_min = {
    alias = "Speed up 30 min";
    sequence = [
      {
        action = "fan.set_percentage";
        target.entity_id = "fan.zhimi_ua2_8470_air_purifier_2";
        data.percentage = 100;
      }
      { delay.minutes = 30; }
      {
        action = "fan.set_preset_mode";
        target.entity_id = "fan.zhimi_ua2_8470_air_purifier_2";
        data.preset_mode = "Auto";
      }
    ];
  };

  adaptive_light_color_temp = {
    alias = "Adaptive light color temp";
    # | Mode | Second trigger while running |
    # | ---- | ---------------------------- |
    # | single (default) | Ignored/dropped |
    # | restart | Aborts the running run, starts fresh |
    # | queued | Queued and run after the current one finishes |
    # | parallel | Starts immediately alongside existing runs |
    mode = "parallel";
    fields =
      let
        range = {
          min = 2700;
          max = 6500;
          step = 100;
          unit_of_measurement = "K";
        };
      in
      {
        lights = {
          name = "Lights";
          required = true;
          selector.entity = {
            domain = "light";
            multiple = true;
          };
        };
        warm_kelvin = {
          name = "Warm (night)";
          default = 2700;
          selector.number = range;
        };
        cool_kelvin = {
          name = "Cool (day)";
          default = 6500;
          selector.number = range;
        };
      };
    sequence = [
      {
        variables.kelvin = lib.concatStrings [
          # Delimiters in Jinja:
          # {% ... %} statements/tags (`set`, `if` `for`, `macro`, ...). They execute but produce no output
          # {{ ... }} expressions, The value is rendered into the output
          # {# ... #} comments
          #
          # float(0) fallback to 0 if input are None or other invalid values
          "{% set elev = state_attr('sun.sun', 'elevation') | float(0) %}"
          # -6 is end of civil twilight; 10 is sun comfortably above the horizon
          # `round([precision])` -> float, default precision 0 and return int type
          "{{ remap(elev, -6, 10, warm_kelvin, cool_kelvin, edges='clamp') | round }}"
        ];
      }
      {
        repeat = {
          for_each = "{{ lights }}";
          sequence = lib.singleton {
            # `condition: template` evaluate Jinja code as the result
            #
            # `condition: state` can test entity state/attributes, e.g.
            # condition = "state";
            # entity_id = "script.speed_up_30_min";
            # state = [ "off" ];
            #
            # `condition: trigger` can only test the trigger `id`, e.g.
            # condition = "trigger";
            # id = "high";
            #
            # NOTE: In 2026.11 a bare template string is also accepted as a condition
            "if" = [ "{{ is_state(repeat.item, 'on') }}" ];
            # "if" = lib.singleton {
            #   condition = "template";
            #   value_template = "{{ is_state(repeat.item, 'on') }}";
            # };
            "then" = lib.singleton {
              action = "light.turn_on";
              target.entity_id = "{{ repeat.item }}";
              data.color_temp_kelvin = "{{ kelvin }}";
            };
          };
        };
      }
    ];
  };
}
