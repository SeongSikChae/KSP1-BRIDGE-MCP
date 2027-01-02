namespace KspBridge.Server.Modules.Flight
{
    /// <summary>Items of list_flight_fields: the response fields of get_flight, with the parts include adds.</summary>
    internal static class FlightFieldItems
    {
        private const string Position = "Field of position: ";
        private const string Speed = "Field of speed: ";
        private const string Orbit = "Field of orbit: ";
        private const string Attitude = "Field of attitude (navball angles): ";
        private const string Control = "Field of control: ";
        private const string TimeWarp = "Field of time_warp: ";
        private const string Condition = "Field of condition: ";
        private const string Stage = "Field of stage: ";
        private const string StageEntry = "Field of each entry of stages: ";
        private const string Resource = "Field of each entry of resources: ";
        private const string Body = "Field of body_info: ";
        private const string Comm = "Field of comm: ";
        private const string Path = "Field of each entry of path: ";
        private const string NotReady= "null while delta_v_ready is false.";
        private const string StageAndStages = "Appears in two places. In stage: ";
        private const string AtFullThrottle =
            "at 100% main throttle, whatever the throttle is now (engine thrust limiters as set)";

        public static IReadOnlyList<ListItem> All { get; } =
        [
            new("vessel",
                "The name of the vessel the values are of: the active vessel, or with part_id the vessel that part belongs to."),
            new("situation",
                "The game's situation of the vessel: PRELAUNCH, LANDED, FLYING, SUB_ORBITAL, ORBITING, ESCAPING, ..."),
            new("body", "The name of the celestial body the vessel is at."),
            new("ut", "The game's universal time at which the state was read, in seconds."),
            new("met_s", "Mission elapsed time of the vessel, in seconds."),

            new("position", "Group of fields saying where the vessel is: coordinates and altitudes."),
            new("latitude_deg", Position + "the vessel's latitude on the body, in degrees."),
            new("longitude_deg", Position + "the vessel's longitude on the body, in degrees."),
            new("altitude_m", Position + "altitude above sea level, in m."),
            new("terrain_altitude_m", Position + "altitude above the ground or water below the vessel, in m."),

            new("speed", "Group of fields with the vessel's speeds."),
            new("surface_mps", Speed + "speed relative to the body's surface, in m/s."),
            new("orbital_mps",
                Speed + "orbital speed: speed relative to the body's centre, not turning with the body, in m/s; on the launch " +
                "pad it is the speed of the body's rotation there, not 0."),
            new("vertical_mps", Speed + "vertical speed in m/s, up is positive."),
            new("horizontal_surface_mps", Speed + "horizontal part of the surface speed, in m/s."),

            new("orbit", "Group of fields describing the vessel's current orbit."),
            new("apoapsis_m", Orbit + "apoapsis above sea level, in m; null on open orbits."),
            new("periapsis_m", Orbit + "periapsis above sea level, in m."),
            new("inclination_deg", Orbit + "tilt of the orbit plane against the body's equator, in degrees."),
            new("eccentricity",
                Orbit + "how far the orbit's shape is from a circle: 0 is circular, below 1 an ellipse, 1 or more an open " +
                "orbit (no unit)."),
            new("semi_major_axis_m",
                Orbit + "semi-major axis, the size of the orbit measured from the body's centre, not an altitude above sea " +
                "level, in m; on a closed orbit it is the mean of the distances from the centre to the lowest and highest " +
                "points."),
            new("period_s", Orbit + "time the vessel takes to go once around the orbit, in seconds; null on open orbits."),
            new("time_to_apoapsis_s", Orbit + "time until the vessel reaches apoapsis, in seconds; null on open orbits."),
            new("time_to_periapsis_s", Orbit + "time until the vessel reaches periapsis, in seconds."),

            new("attitude", "Group of fields with the way the vessel points, as the navball shows it."),
            new("pitch_deg", Attitude + "pitch, in degrees from -90 to 90; nose above the horizon is positive."),
            new("heading_deg",
                Attitude + "heading, in degrees from 0 to 360, clockwise from north; 0 when the nose points straight up or " +
                "down."),
            new("roll_deg", Attitude + "roll, in degrees; right wing down is positive."),

            new("control", "Group of fields with the vessel's control settings."),
            new("throttle", Control + "the throttle, from 0 to 1; it reads 0 on rails."),
            new("sas", Control + "whether SAS (the stability assist system) is switched on."),
            new("rcs", Control + "whether RCS (the reaction control thrusters) is switched on."),

            new("time_warp", "Group of fields with the state of the game's time warp."),
            new("rate", TimeWarp + "how many times faster than normal game time runs now; 1 without warp."),
            new("mode", TimeWarp + "the kind of warp in effect: none, rails or physics."),
            new("on_rails",
                TimeWarp + "whether the vessel is out of the physics, which is also so for a moment after rails warp."),

            new("condition",
                "Group of fields with values for watching the vessel for trouble: heat, spin and angle of attack. It " +
                "is in the default answer whether or not a plan runs; every value in it is null while the vessel is on rails."),
            new("max_temp_ratio",
                Condition + "the largest temperature ratio (no unit) among the vessel's parts. A part's ratio is the " +
                "larger of its internal ratio (temperature / maxTemp) and its skin ratio (skinTemperature / skinMaxTemp), " +
                "leaving out a side whose limit is 0 or less; a part with no such limit has no ratio. null on rails, or when " +
                "no part has a ratio."),
            new("max_temp_part",
                Condition + "the internal name of the part that has max_temp_ratio; null when max_temp_ratio is null. Which " +
                "part it is when several have the same ratio is not defined."),
            new("angular_rate_dps",
                Condition + "the magnitude of the vessel's angular velocity, in degrees per second; null on rails."),
            new("aoa_deg",
                Condition + "the angle of attack, in degrees; null on rails or when there is none (the surface speed is below " +
                "1 m/s)."),
            new("q_kpa", Condition + "the dynamic pressure, in kPa; null on rails."),

            new("mass_t", "The vessel's mass now, in tonnes (t)."),
            new("thrust_kn", "The vessel's current thrust, in kN."),
            new("twr",
                "Appears in three places. At the top level: current thrust divided by the vessel's weight here. In stage: " +
                "thrust-to-weight ratio of the reference stage here, " + AtFullThrottle + "; " + NotReady + " In each entry " +
                "of stages: that stage's thrust-to-weight ratio here, where the vessel is, " + AtFullThrottle + "."),

            new("stage",
                "Appears in two places. At the top level: group of fields about staging, with the last activated, next and " +
                "reference stage numbers, the reference stage's delta-v from the game's delta-v calculator, its burn time " +
                "and thrust-to-weight ratio " + AtFullThrottle + ", and the vessel's total delta-v. In each entry of " +
                "stages: the number of that stage."),
            new("last_activated",
                Stage + "number of the stage activated last; null before staging or when the vessel has no fired part left that " +
                "still has a staging icon and has staging on (a separator that has fired is not counted, even while it stays " +
                "on the vessel)."),
            new("next", Stage + "number of the stage that fires on the next staging; null when nothing is left to fire."),
            new("reference",
                Stage + "number of the reference stage, the larger of last_activated and next, or the one of them that is " +
                "not null; delta_v_mps, delta_v_vac_mps, burn_time_s and twr in stage are the values of this stage."),
            new("delta_v_mps",
                StageAndStages + "delta-v of the reference stage here, where the vessel is, in m/s, from the game's " +
                "delta-v calculator; " + NotReady + " In each entry of stages: that stage's delta-v here, in m/s."),
            new("delta_v_vac_mps",
                StageAndStages + "delta-v of the reference stage in vacuum, in m/s, from the game's delta-v calculator; " +
                NotReady + " In each entry of stages: that stage's delta-v in vacuum, in m/s."),
            new("burn_time_s",
                StageAndStages + "burn time of the reference stage, in seconds, " + AtFullThrottle + "; " + NotReady +
                " In each entry of stages: that stage's burn time, in seconds, " + AtFullThrottle + "."),
            new("total_delta_v_mps",
                Stage + "the vessel's total delta-v here, where the vessel is, in m/s; " + NotReady),
            new("total_delta_v_vac_mps", Stage + "the vessel's total delta-v in vacuum, in m/s; " + NotReady),
            new("delta_v_ready",
                "Whether delta-v values are given. False when the vessel is not the active vessel (the game computes delta-v only " +
                "for the active vessel, so values left from when it was active are not given) and while the game's delta-v " +
                "calculator has no values yet; then delta_v_not_ready_reason says why and the delta-v values are null."),
            new("delta_v_not_ready_reason",
                "Why no delta-v values are given (the vessel is not the active vessel, or the game's delta-v calculator has no " +
                "values yet); null while delta_v_ready is true."),

            new("stages",
                "Part added only when asked for with include: one entry, with masses, delta-v, thrust-to-weight ratios and " +
                "burn time, for each stage of the game's delta-v calculator numbered at or below the reference stage (higher " +
                "numbers, which fired earlier, are left out), the first stage to fire first; an empty list when there is no " +
                "reference stage; " + NotReady),
            new("start_mass_t", StageEntry + "mass at the start of that stage, in tonnes (t)."),
            new("end_mass_t", StageEntry + "mass at the end of that stage, in tonnes (t)."),
            new("delta_v_asl_mps", StageEntry + "that stage's delta-v at sea level, in m/s."),
            new("twr_asl", StageEntry + "that stage's thrust-to-weight ratio at sea level."),
            new("twr_vac", StageEntry + "that stage's thrust-to-weight ratio in vacuum."),

            new("resources",
                "Part added only when asked for with include: one entry for each resource the vessel's parts hold."),
            new("name",
                "Appears in two places. In each entry of resources: the name of the resource. In body_info: the name of " +
                "the celestial body."),
            new("amount", Resource + "how much of the resource the vessel holds now, in the game's resource units."),
            new("max", Resource + "how much of the resource the vessel can hold, in the game's resource units."),

            new("body_info",
                "Part added only when asked for with include: constants of the celestial body the vessel is at."),
            new("radius_m", Body + "radius of the body from its centre to sea level (not to the terrain), in m."),
            new("gm_m3ps2", Body + "gravitational parameter (GM) of the body, in m^3/s^2."),
            new("rotation_period_s", Body + "time the body takes to rotate once, in seconds."),
            new("atmosphere_top_m", Body + "altitude where the atmosphere ends, in m; null when there is no atmosphere."),
            new("soi_m", Body + "radius of the body's sphere of influence, in m; null for the Sun."),

            new("comm",
                "Part added only when asked for with include: the vessel's communication (CommNet) state. When CommNet " +
                "is off in the game, or the vessel has no communication connection object, every field of it except enabled " +
                "is null."),
            new("enabled", Comm + "whether CommNet is on in the game's difficulty settings."),
            new("connected",
                Comm + "whether the vessel is connected to a control source (a ground station or a vessel that is a control " +
                "source); null when CommNet is off or the vessel has no communication connection object."),
            new("connected_home",
                Comm + "whether the vessel is connected to a ground station; null when CommNet is off or the vessel has no " +
                "communication connection object."),
            new("signal_strength",
                "Appears in two places. In comm: signal strength of the vessel's control path, the product of the signal " +
                "strengths of the links in path (no unit); null when CommNet is off or the vessel has no communication " +
                "connection object. In each entry of path: signal strength of that link (no unit)."),
            new("control_level",
                Comm + "how much control the vessel has: NONE, PARTIAL_UNMANNED, PARTIAL_MANNED or FULL; null when CommNet is " +
                "off or the vessel has no communication connection object."),
            new("path",
                Comm + "the links of the vessel's control path, one entry per link, the vessel's side first; an empty list " +
                "when there is no path; null when CommNet is off or the vessel has no communication connection object."),
            new("from",
                Path + "name of the link's node on the vessel's side, localized as the game shows it when it writes a link as " +
                "text; for the vessel's own node it is the same as vessel."),
            new("to",
                Path + "name of the link's node on the far side, localized as the game shows it when it writes a link as text."),
            new("to_home", Path + "whether the link's far node is a ground station."),
        ];
    }
}
