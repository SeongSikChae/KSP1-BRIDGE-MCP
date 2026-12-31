namespace KspBridge.Server.Modules.Core
{
    /// <summary>Items of list_event_types: event types and event fields of get_flight_events.</summary>
    internal static class EventTypeItems
    {
        private const string Event = "Event type: ";
        private const string Ascend = "Field of ascend_completed: ";
        private const string Warp = "Field of warp_completed: ";
        private const string Node = "Field of node_executed: ";
        private const string Approach = "Field of approach_completed: ";
        private const string Docked = "Field of docked: ";
        private const string PartsLost = "Field of parts_lost: ";
        private const string PhysicsLost = "Field of physics_lost: ";
        private const string EachPart = "Field of each entry of parts in parts_lost: ";
        private const string NoAoaFrame = "null when no frame counted the angle of attack.";
        private const string NoExcessFrame = "null when no frame had both the angle of attack and the angle of attack limit.";
        private const string NoPlanId = "This event has no plan_id.";
        private const string Monitor = "Field of overheat_warning, overheat_critical, tumble_warning and flip_warning: ";
        private const string OverheatMonitor = "Field of overheat_warning and overheat_critical: ";
        private const string NoExit =
            "An enter may have no matching exit: when the plan ends, its vessel goes on rails or the part leaves that vessel, " +
            "the state is cleared without an exit event.";
        private const string NoExitVessel =
            "An enter may have no matching exit: when the plan ends or its vessel goes on rails, the state is cleared without " +
            "an exit event.";
        private const string OverheatFields = "phase, part, part_id, ratio, side";
        private const string Touchdown = "Field of touchdown: ";
        private const string ReadOnTouchdownFrame =
            "read on the touchdown frame, so it is not the value at the moment the vessel touched the ground or water.";
        private const string CatchMissed = "Field of catch_missed: ";
        private const string CatchEvents = "vessel_caught, catch_missed and vessel_released";

        public static IReadOnlyList<ListItem> All { get; } =
        [
            new("plan_submitted", Event + "the in-game Coordinator accepted a submitted plan."),
            new("step_started", Event + "a step of a running plan began."),
            new("step_completed", Event + "a step of a running plan finished successfully."),
            new("plan_completed", Event + "a plan ended because every step finished."),
            new("plan_aborted",
                Event + "a plan ended before all its steps finished, e.g. by a step failure, a timeout, a safety abort or the " +
                "planner."),
            new("hold_released",
                Event + "the plan let go of what it was holding across steps (such as an attitude), at its end or when a step " +
                "replaced or released it."),
            new("plan_end_error",
                Event + "an action the plan runs when it ends (such as cutting the throttle) failed with an error."),
            new("plan_guard_error",
                Event + "a safety check that watches the plan failed with an error while being stopped at the plan's end."),
            new("logic_started",
                Event + "the mod logic that runs plans started, as when the game starts it or the mod is reloaded. " +
                NoPlanId),
            new("throttle_cut",
                Event + "from control steps. The throttle of the plan's vessel was set to 0 because a plan that had set up the " +
                "throttle (with a throttle step, approach, ascend, circularize or execute_node) ended by planner_abort, " +
                "step_failed, timeout, reload, part_loss, no_thrust, overheat, tumble or flip, whether or not that vessel was the " +
                "active one. It has the plan_id of that plan. Its field from is the throttle value just before the throttle was " +
                "set to 0; that throttle is the same one the field throttle of get_flight shows for that vessel."),
            new("stage_activated",
                Event + "from control steps, a stage step activated the next stage. Also recorded, with reason boosters_out or " +
                "no_running_engine, when automatic staging activated a stage. It has the plan_id of that plan."),
            new("action_group_changed",
                Event + "from control steps, an action group was set or toggled. It has the plan_id of that plan."),
            new("condition_met",
                Event + "from wait_until, the step's conditions held; it carries every condition with its value."),
            new("warp_completed", Event + "from warp, the time warp reached its target moment and the step completed."),
            new("warp_released", Event + "from warp, the plan ended while warping and the time warp rate went to 1."),
            new("ascend_completed",
                Event + "from ascend, the climb to the target apoapsis finished above the atmosphere and the step completed."),
            new("circularize_completed",
                Event + "from circularize, the burn to a circular orbit finished and the step completed."),
            new("node_executed",
                Event + "from execute_node, the burn of the first maneuver node finished and the step completed."),
            new("approach_completed",
                Event + "from approach, the vessel met the arrival condition of the step at a relative speed of 0.5 m/s or " +
                "less, the throttle was set to 0 and the step completed. Fields: distance_m, min_distance_m, " +
                "relative_speed_mps."),
            new("docked",
                Event + "a docking port of a running plan's vessel docked to another vessel, whatever its step, so that plan " +
                "ends with the end reason docked. It has the plan_id of that plan and comes before its plan_aborted; when both " +
                "joined vessels run a plan, each plan gets its own docked event. Fields: part_id, other_part_id, " +
                "other_vessel_id, other_vessel, relative_speed_mps, active_vessel_changed."),
            new("parts_lost",
                Event + "the plan's vessel lost parts; recorded whenever that happens while that plan runs."),
            new("physics_lost",
                Event + "a vessel that has had a plan in this flight (running or waiting, also after that plan ended) went on " +
                "rails because it is far from the active vessel, was unloaded, or was removed by the game while out of physics " +
                "range. Being on rails together with the active vessel during rails warp or a vessel switch is not recorded, nor " +
                "is anything about a vessel that never had a plan. Fields: change, vessel_id, vessel, distance_m."),
            new("overheat_warning",
                Event + "from the plan monitor, a part of the plan's vessel entered or left the overheat warning state; one event " +
                "per part, recorded only while that plan runs and not while its vessel is on rails. The part's temperature " +
                "ratio is the larger of its internal ratio (temperature / maxTemp) and its skin ratio (skinTemperature / " +
                "skinMaxTemp), leaving out a side whose limit is 0 or less; a part with no such limit has no ratio and gives no " +
                "event. The part enters the state, with phase enter, on the frame its ratio is 0.8 or more, and leaves it, with " +
                "phase exit, on the frame its ratio is below 0.78. An enter is recorded once when the state is entered, not on " +
                "every frame. " + NoExit + " Fields: " + OverheatFields + "."),
            new("overheat_critical",
                Event + "from the plan monitor, a part of the plan's vessel entered or left the overheat critical state; one " +
                "event per part, recorded only while that plan runs and not while its vessel is on rails, whatever " +
                "abort_on.overheat is. The part's temperature ratio is the one of overheat_warning. The part enters the state, " +
                "with phase enter, on the frame its ratio is 0.95 or more, and leaves it, with phase exit, on the frame its " +
                "ratio is below 0.93. An enter is recorded once when the state is entered, not on every frame. If " +
                "abort_on.overheat is on, the plan ends with the end reason overheat on the frame of an enter. " + NoExit +
                " Fields: " + OverheatFields + "."),
            new("tumble_warning",
                Event + "from the plan monitor, the plan's vessel entered or left the tumbling state; recorded only while that " +
                "plan runs and not while the vessel is on rails. The vessel enters the state, with phase enter, when the magnitude of " +
                "its angular velocity has been 90 deg/s or more for 0.5 s of game time, and leaves it, with phase exit, when it " +
                "has been below 90 deg/s for 0.5 s of game time. An enter is recorded once when the state is entered, not on " +
                "every frame. If abort_on.tumble is on, the plan ends with the end reason tumble on the frame of an enter. " +
                NoExitVessel + " Fields: phase, angular_rate_dps."),
            new("flip_warning",
                Event + "from the plan monitor, the plan's vessel entered or left the flipping state, the nose far from the " +
                "direction of travel; recorded only while that plan runs and not while the vessel is on rails. A frame counts for " +
                "the angle of attack only when the thrust is above 0, the dynamic pressure is 2 kPa or more and the angle of " +
                "attack exists; any other frame counts as an angle of attack below 30 deg. The vessel enters the state, with " +
                "phase enter, when the counted angle of attack has been 30 deg or more for 1 s of game time, and leaves it, with " +
                "phase exit, when it has been below 30 deg for 1 s of game time. An enter is recorded once when the state is " +
                "entered, not on every frame. If abort_on.flip is on, the plan ends with the end reason flip on the frame of " +
                "an enter. " + NoExitVessel + " Fields: phase, aoa_deg, q_kpa, thrust_kn."),
            new("touchdown",
                Event + "from the plan monitor, the plan's vessel touched down: its situation changed from an airborne " +
                "situation (FLYING, SUB_ORBITAL, ORBITING or ESCAPING) to a touchdown situation (LANDED or SPLASHED). It is " +
                "recorded only while that plan runs, on the first physics frame of the plan on which the situation changes from " +
                "an airborne situation to a touchdown situation, and only once per plan: a later touchdown of the same plan " +
                "(after a bounce, after a change from LANDED to SPLASHED, or a second landing) is not recorded. The first " +
                "frame of a plan does not count, and neither does a change straight from PRELAUNCH or DOCKED to a touchdown " +
                "situation, with no airborne situation in between. A plan that starts on the ground records its first " +
                "touchdown after an airborne situation as well: on the launch pad the vessel can go from PRELAUNCH through " +
                "FLYING to LANDED (for example when the launch clamps release and it drops), and that is the plan's " +
                "touchdown, so a landing or splashdown later in the same plan is not recorded. To record a landing or " +
                "splashdown, submit a descent plan of its own while the vessel is in an airborne situation, instead of " +
                "chaining it after a launch from the pad. The event has the plan_id of that plan. " +
                "If the plan ends on that frame by the plan monitor or by a step's completion, failure or timeout, touchdown " +
                "is recorded before the event that ends the plan. It does not end the plan. The values are read on that frame " +
                "from the plan's vessel, not at the moment the vessel touched the ground or water. " +
                "Fields: situation, body, latitude_deg, longitude_deg, surface_mps, vertical_mps."),
            new("vessel_caught",
                Event + "from a catch tower (catch_vessel), the arms of a tower closed on the vessel of the prepared part and " +
                "the tower now holds it. It belongs to no plan. Fields: tower, vessel_id, vessel."),
            new("catch_missed",
                Event + "from a catch tower (catch_vessel), the prepared part went down through the height range of the tower " +
                "before the arms had started to close, so the tower is no longer armed. The values are those of the frame the " +
                "part passed below the range. It belongs to no plan. Fields: tower, vessel_id, vessel, offset_m, surface_mps, " +
                "tilt_deg, exceeded."),
            new("vessel_released",
                Event + "from a catch tower, release_vessel let go of the vessel the tower held. It belongs to no plan. " +
                "Fields: tower, vessel_id, vessel."),

            new("conditions",
                "Field of condition_met: every condition of the wait_until step, one entry each, with the compared value's " +
                "identifier (value), the comparison, the number or state to compare to, what was read (actual) and whether it " +
                "held."),
            new("value",
                "Field of each entry of conditions in condition_met: which flight value the condition compares, e.g. altitude_m."),
            new("actual",
                "Appears in two places. In each entry of conditions in condition_met: what was read for that condition on the " +
                "frame the conditions held, in the unit of the compared value; null when that value does not exist. In " +
                "node_executed: the orbit the vessel has at completion, with apoapsis_m, periapsis_m, inclination_deg and " +
                "eccentricity."),
            new("target_ut", Warp + "the universal time (UT, s) the warp aimed for."),
            new("ut",
                "Universal time (UT, s) in several events. In warp_completed: when the step completed; inside its orbit_start " +
                "and orbit_end: the first and the last physics frame of the step. In circularize_completed and in " +
                "node_executed: when the step completed."),
            new("error_s", Warp + "ut minus target_ut, in game seconds."),
            new("max_rails_rate", Warp + "the highest on-rails time warp rate during the step, as a multiple of normal time."),
            new("max_physics_rate",
                Warp + "the highest time warp rate off rails (physics warp) during the step, as a multiple of normal time."),
            new("real_s", Warp + "how long the step took in real (wall clock) seconds."),
            new("blocked", Warp + "the reasons rails warp was not possible on the way, in the order they came."),
            new("reason",
                "Appears in several events. In warp_released: why the plan ended while warping. In stage_activated from " +
                "automatic staging: why the stage was activated, boosters_out (every engine the next stage drops is out while " +
                "another runs) or no_running_engine (no engine runs); absent for a stage step. In hold_released: why the hold " +
                "was let go. In throttle_cut: the plan end reason that cut the throttle."),
            new("rate", "Field of warp_released: the time warp rate that was released when the rate went to 1."),

            new("apoapsis_m",
                "Apoapsis altitude above sea level (m) in several events. In ascend_completed and circularize_completed: of the " +
                "orbit at completion; null for an open orbit. In node_executed, inside planned: of the orbit after the node as " +
                "it was at the start of the step; a negative number, not null, when that orbit is open (hyperbolic). Inside " +
                "actual: of the orbit at completion; null for an open orbit. In warp_completed, inside orbit_start and " +
                "orbit_end: of the orbit at the first and the last physics frame of the step; null for an open orbit."),
            new("periapsis_m",
                "Periapsis altitude above sea level (m) in several events. In ascend_completed and circularize_completed: of " +
                "the orbit at completion. In node_executed, inside planned: of the orbit after the node as it was at the start " +
                "of the step; inside actual: of the orbit at completion. In warp_completed, inside orbit_start and orbit_end: " +
                "of the orbit at the first and the last physics frame of the step."),
            new("inclination_deg",
                "Orbit inclination (deg) in several events. In ascend_completed and circularize_completed: of the orbit at " +
                "completion. In node_executed, inside planned: of the orbit after the node as it was at the start of the step; " +
                "inside actual: of the orbit at completion."),
            new("altitude_m", Ascend + "the vessel's altitude above sea level (m) at completion."),
            new("max_q_kpa", Ascend + "the largest dynamic pressure during the step (kPa)."),
            new("max_aoa_deg",
                Ascend + "the largest angle of attack (deg) over the frames at 1 kPa of dynamic pressure or more; " + NoAoaFrame),
            new("stages",
                "In ascend_completed, circularize_completed and node_executed: how many stages that step activated."),
            new("max_aoa_ut",
                Ascend + "universal time (UT, s) of the frame with the largest angle of attack; " + NoAoaFrame),
            new("max_aoa_altitude_m",
                Ascend + "altitude above sea level (m) of the frame with the largest angle of attack; " + NoAoaFrame),
            new("max_aoa_q_kpa",
                Ascend + "dynamic pressure (kPa) of the frame with the largest angle of attack; " + NoAoaFrame),
            new("max_aoa_limit_deg",
                Ascend + "the angle of attack limit (deg) on the frame with the largest angle of attack; null when that frame " +
                "had no limit or no frame counted the angle of attack."),
            new("max_aoa_excess_deg",
                Ascend + "the largest angle of attack minus the angle of attack limit (deg) over the frames that have both, so " +
                "it can be 0 or less. Greater than 0 means the angle of attack was over the limit on some frame; 0 or less " +
                "means it was never over the limit. " + NoExcessFrame),
            new("max_aoa_excess_ut",
                Ascend + "universal time (UT, s) of the frame the max_aoa_excess_deg value came from; " + NoExcessFrame),
            new("max_aoa_excess_q_kpa",
                Ascend + "dynamic pressure (kPa) of the frame the max_aoa_excess_deg value came from; " + NoExcessFrame),

            new("eccentricity",
                "Orbit eccentricity in several events. In circularize_completed: of the orbit at completion. In node_executed, " +
                "inside actual: of the orbit at completion. In warp_completed, inside orbit_start and orbit_end: of the orbit " +
                "at the first and the last physics frame of the step."),
            new("remaining_dv_mps",
                "Delta-v still left at completion (m/s). In circularize_completed: from the vessel's velocity to the circular " +
                "velocity. In node_executed: of the maneuver node."),
            new("burn_start_ut",
                "In circularize_completed and node_executed: universal time (UT, s) at which the burn started."),
            new("node_ut", Node + "universal time (UT, s) of the maneuver node."),
            new("node_dv_mps", Node + "the size of the maneuver node's delta-v (m/s)."),
            new("burn_time_s", Node + "the estimated burn time (s) the step used to decide when to start the burn."),
            new("remaining_prograde_mps", Node + "the prograde part of the delta-v left at completion (m/s)."),
            new("remaining_normal_mps", Node + "the normal part of the delta-v left at completion (m/s)."),
            new("remaining_radial_mps", Node + "the radial part of the delta-v left at completion (m/s)."),
            new("planned",
                Node + "the planned orbit after the node, taken when the step started, with apoapsis_m, periapsis_m and " +
                "inclination_deg."),

            new("change",
                PhysicsLost + "what happened to the vessel. on_rails: it went on rails, still loaded, because it is far from " +
                "the active vessel. unloaded: the game unloaded it because it is far from the active vessel, also a landed " +
                "vessel left behind by a switch of the active vessel. removed: the game removed it while it was out of physics " +
                "range, in an atmosphere or below the terrain; breaking up in physics from a crash or overheating is not " +
                "recorded."),
            new("vessel_id",
                "Appears in several events. In physics_lost: the game's id of the vessel (0..4294967295), the same number as " +
                "vessel_id of a plan summary. In " + CatchEvents + ": that id of the vessel the tower caught, missed or let " +
                "go of."),
            new("vessel",
                "Appears in several events. In physics_lost: the name of the vessel. In " + CatchEvents + ": the name of the " +
                "vessel the tower caught, missed or let go of."),
            new("tower", "Field of " + CatchEvents + ": the number of the catch tower, 1 or 2."),
            new("offset_m",
                CatchMissed + "the horizontal distance (m) of the prepared part from the catch point of the tower."),
            new("tilt_deg", CatchMissed + "the angle (deg) between the vessel's nose and straight up."),
            new("exceeded",
                CatchMissed + "which limits of the tower were exceeded, one entry each for offset_m, surface_mps and tilt_deg; " +
                "empty when none of the three was."),

            new("count", PartsLost + "how many parts were lost."),
            new("parts", PartsLost + "the lost parts, each with name, kind and cause; at most the first 10 are listed."),
            new("name", EachPart + "the lost part's internal part name; null when the game gives none."),
            new("kind", EachPart + "how it was lost, exploded or broke_off."),
            new("cause",
                EachPart + "what the game said destroyed it: crash, collision, crash_splashdown, overheat, over_g, " +
                "over_pressure, or null when it said nothing."),

            new("phase", Monitor + "enter when the part or the vessel entered the state, exit when it left the state."),
            new("part", OverheatMonitor + "the internal name of the part."),
            new("part_id",
                "Appears in several events. In overheat_warning and overheat_critical: the game's id of the part, which tells " +
                "apart parts of the same name, such as symmetric parts. In docked: of the two docking ports that docked, the " +
                "part id of the one that was on the vessel of the event's plan before the docking."),
            new("ratio", OverheatMonitor + "the part's temperature ratio (no unit) on the frame of the event."),
            new("side",
                OverheatMonitor + "which side set the temperature ratio, internal or skin; internal when both ratios are " +
                "equal."),
            new("angular_rate_dps",
                "Field of tumble_warning: the magnitude of the vessel's angular velocity (deg/s) on the frame of the event."),
            new("aoa_deg",
                "Field of flip_warning: the angle of attack (deg) on the frame of the event; null when that frame had no angle " +
                "of attack."),
            new("q_kpa", "Field of flip_warning: the dynamic pressure (kPa) on the frame of the event."),
            new("thrust_kn", "Field of flip_warning: the vessel's thrust (kN) on the frame of the event."),

            new("distance_m",
                "Appears in two places. In approach_completed: the distance (m) from the vessel to its target on the physics " +
                "frame the step completed. In physics_lost: the distance (m) between that vessel and the active vessel when it " +
                "happened; null when it is not known."),
            new("min_distance_m",
                Approach + "the smallest distance (m) from the vessel to its target over the physics frames of the step."),
            new("relative_speed_mps",
                "Appears in several events. In approach_completed: the relative speed (m/s) of the vessel and its target on " +
                "the physics frame the step completed. In docked: the size of the difference of the two vessels' absolute " +
                "velocities (m/s) just before the game joins them."),
            new("other_part_id",
                Docked + "of the two docking ports that docked, the part id of the one that was on the other vessel, the one the " +
                "plan's vessel docked to, before the docking."),
            new("other_vessel_id",
                Docked + "the vessel id the other vessel (the one the plan's vessel docked to) had before the docking."),
            new("other_vessel",
                Docked + "the name the other vessel (the one the plan's vessel docked to) had before the docking."),
            new("active_vessel_changed",
                Docked + "true when the active vessel after the docking is another vessel than the active vessel before it, " +
                "false when it is the same one."),

            new("situation",
                Touchdown + "the vessel's situation, LANDED or SPLASHED, the same value as situation of get_flight for that vessel; " +
                ReadOnTouchdownFrame),
            new("body",
                Touchdown + "the internal name of the celestial body, the same value as body of get_flight for that vessel; " +
                ReadOnTouchdownFrame),
            new("latitude_deg",
                Touchdown + "the latitude (deg), the same value as position.latitude_deg of get_flight for that vessel; " +
                ReadOnTouchdownFrame),
            new("longitude_deg",
                Touchdown + "the longitude (deg, -180 to 180), the same value as position.longitude_deg of get_flight for that vessel; " +
                ReadOnTouchdownFrame),
            new("surface_mps",
                "Appears in several events. In touchdown: the surface speed (m/s); " + ReadOnTouchdownFrame +
                " In catch_missed: the speed (m/s) of the vessel over the ground."),
            new("vertical_mps",
                Touchdown + "the vertical speed (m/s), positive up, so negative while coming down; " + ReadOnTouchdownFrame),
        ];

        /// <summary>The names of the event types in <see cref="All"/>, not of the event fields. Compared case-sensitively.</summary>
        public static IReadOnlySet<string> TypeNames { get; } = All
            .Where(item => item.Description.StartsWith(Event, StringComparison.Ordinal))
            .Select(item => item.Name)
            .ToHashSet(StringComparer.Ordinal);
    }
}
