namespace KspBridge.Server.Modules.Check
{
    /// <summary>Items of list_check_fields: the response fields and warning codes of check_ship.</summary>
    internal static class CheckFieldItems
    {
        private const string StageRow = "Value of each stage in stages: ";
        private const string WarningField = "Field of each warning in warnings: ";
        private const string Calculator = "from the game's delta-v calculator; 0 for a stage that is not an engine stage";
        private const string Warning = "Warning code: ";
        private const string NoThrustLine =
            "left out when the stage has no thrust line, as when its engine thrust sums to 0.";

        public static IReadOnlyList<ListItem> All { get; } =
        [
            new("stages", "The values of each stage of the ship, first to fire first."),
            new("stage",
                "Appears in two places. In each stage in stages: the stage number. In each warning in warnings: the number of " +
                "the stage the warning is about; left out when the warning is not about one stage."),
            new("start_mass_t", StageRow + "mass at the start of the stage, in t."),
            new("end_mass_t", StageRow + "mass at the end of the stage, in t."),
            new("dry_mass_t", StageRow + "dry mass, in t: start_mass_t without the fuel (fuel_mass_t)."),
            new("fuel_mass_t",
                "Appears in two places. In each stage in stages: fuel mass at the start of the stage, in t. In values of a " +
                "warning: for no_engine_fuel the fuel in the tank, for leftover_fuel the fuel left in the tank after the last " +
                "stage, in t."),
            new("dv_asl_ms",
                "Delta-v at sea level of the given body, in m/s. In each stage in stages: that of the stage, " + Calculator +
                ". In total: the sum over the stages."),
            new("dv_vac_ms",
                "Delta-v in vacuum for the given body, in m/s. In each stage in stages: that of the stage, " + Calculator +
                ". In total: the sum over the stages."),
            new("twr_asl",
                "Thrust-to-weight ratio at sea level of the given body. In each stage in stages: that of the stage at its start " +
                "mass, " + Calculator + ". In values of the low_launch_twr and booster_launch_twr warnings: that of the first " +
                "engine stage to fire, to three decimals."),
            new("twr_vac",
                StageRow + "thrust-to-weight ratio in vacuum under the given body's gravity, at the stage's start mass, " +
                Calculator + "."),
            new("burn_s",
                "Burn time, in s. In each stage in stages: that of the stage, " + Calculator + ". In total: the sum over the " +
                "stages."),
            new("com_offset_m",
                "Value of each engine stage in stages: how far the centre of mass is from the thrust line, in m; " + NoThrustLine),
            new("com_offset_deg",
                "Value of each engine stage in stages: the centre-of-mass offset from the thrust line as an angle, in " +
                "degrees, between the thrust direction and the line from the thrust point to the centre of mass; " +
                NoThrustLine),
            new("total", "Totals of the whole ship: dv_asl_ms, dv_vac_ms and burn_s, each summed over the stages."),
            new("warnings",
                "The problems the check found, one entry per warning with code, stage, parts, message and values; empty when " +
                "it found none."),
            new("code", WarningField + "which problem it is, as one of the warning code items of this list."),
            new("parts", WarningField + "ids of the parts the warning is about, such as the engine or tank at fault; may be empty."),
            new("message", WarningField + "text for a reader that says what is wrong and, for some codes, what to do about it."),
            new("values",
                WarningField + "the numbers and names the judgement used, which differ by code. no_separation: last_burn_stage " +
                "(the last stage the engine burns in). fuel_blocked: propellants. no_engine_fuel and leftover_fuel: " +
                "fuel_mass_t and resources. com_offset: offset_m (m), offset_deg (degrees), thrust_kn (kN), torque_knm (thrust " +
                "times offset, kN·m) and gimbal_torque_knm (what the gimbals can turn, kN·m). low_launch_twr and " +
                "booster_launch_twr: twr_asl. col_ahead_of_com: col_ahead_m (distance between the centre of pressure and the " +
                "centre of mass, in m, measured along the ship's forward direction, to three decimals). no_control, " +
                "no_parachute and no_lift_surface: empty."),

            new("no_separation", Warning + "an engine is not dropped before the next engine stage."),
            new("fuel_blocked", Warning + "an engine cannot draw fuel on board."),
            new("no_engine_fuel", Warning + "a tank feeds no engine."),
            new("com_offset", Warning + "the thrust line misses the centre of mass more than the gimbals can cancel."),
            new("no_control",
                Warning + "the ship has no command part (pod or probe core), or no " +
                "command part stays on the ship after the last separation."),
            new("low_launch_twr",
                Warning + "on a VAB ship, the first stage (the first engine stage to fire) has a sea-level TWR below 1."),
            new("booster_launch_twr",
                Warning + "raised when all of these hold: the ship is a VAB ship, the given body has an atmosphere, boosters " +
                "(engines the main throttle does not control) burn in the first engine stage to fire, and that stage's " +
                "sea-level TWR, before rounding, is above 1.9. Lower the boosters' thrust limiter as the message says."),
            new("leftover_fuel",
                Warning + "fuel is left after the last stage. Not raised for a tank when all of these hold: at least one engine " +
                "that draws from it stays on the ship after the last separation, all engines that draw from it mix their fuels in " +
                "the same ratio, and every tank those engines draw from, dropped ones included, is filled in that ratio (less " +
                "than 1 unit of fuel would be left over)."),
            new("no_parachute", Warning + "the ship has a part that can carry crew but no parachute."),
            new("col_ahead_of_com",
                Warning + "raised when all of these hold: the ship is a VAB ship, the given body has an atmosphere, the ship has " +
                "a centre of pressure, and the centre of pressure is at or ahead of the centre of mass, both measured along the " +
                "ship's forward direction in the launch shape with the fuel loaded now. The centre of pressure is the point the " +
                "editor's centre-of-pressure marker shows."),
            new("no_lift_surface",
                Warning + "raised when all of these hold: the ship is a VAB ship, the given body has an atmosphere, the ship has " +
                "one or more parts, and the ship has no centre of pressure (the point the editor's centre-of-pressure marker " +
                "shows), as when it has no lift surface or none of them adds lift."),
        ];
    }
}
