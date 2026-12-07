namespace KspBridge.Server.Modules.Measure
{
    /// <summary>Items of list_measure_fields: the measurement items and response fields of measure_start and get_measurement.</summary>
    internal static class MeasureFieldItems
    {
        private const string Item = "Measurement item: ";
        private const string BothAnswers = "In the responses of measure_start and get_measurement: ";
        private const string Answer = "Field of the get_measurement response: ";
        private const string Range = "Field of range: ";
        private const string NumericSummary = "Field of each numeric item's entry in summary: ";
        private const string EverySummary = "Field of each item's entry in summary: ";
        private const string SampleList = "Field of samples: ";
        private const string PitchUp = "the nose toward the vessel's top";
        private const string YawRight = "the nose toward the vessel's right";
        private const string RollRight = "the right wing down";
        private const string Input = "control input applied to the vessel in that frame, from -1 to 1; positive commands rotation of ";
        private const string Rate = "angular velocity about the vessel's own axes, in degrees per second; positive is rotation of ";

        public static IReadOnlyList<ListItem> All { get; } =
        [
            new("throttle", Item + "main throttle, from 0 to 1."),
            new("sas", Item + "whether SAS (the stability assist system) is on, as true or false."),
            new("rcs", Item + "whether RCS (the reaction control thrusters) is on, as true or false."),
            new("pitch_input", Item + "pitch " + Input + PitchUp + ", the positive direction of pitch_rate_dps."),
            new("yaw_input", Item + "yaw " + Input + YawRight + ", the positive direction of yaw_rate_dps."),
            new("roll_input", Item + "roll " + Input + RollRight + ", the positive direction of roll_rate_dps."),
            new("mass_t", Item + "mass of the vessel, in tonnes (t)."),
            new("thrust_kn", Item + "current total thrust of the vessel's engines, in kN."),
            new("pitch_deg", Item + "navball pitch, in degrees from -90 to 90; nose above the horizon is positive."),
            new("heading_deg",
                Item + "navball heading, in degrees from 0 to 360, clockwise from north; 0 when the nose points straight up or " +
                "down."),
            new("roll_deg",
                Item + "navball roll, in degrees from -180 to 180; right wing down is positive; 0 when the nose points straight " +
                "up or down."),
            new("pitch_rate_dps", Item + "pitch " + Rate + PitchUp + "."),
            new("yaw_rate_dps", Item + "yaw " + Rate + YawRight + "."),
            new("roll_rate_dps", Item + "roll " + Rate + RollRight + "."),
            new("stage",
                Item + "number of the stage activated last; null before staging or when the vessel has no fired part left that " +
                "still has a staging icon and has staging on (a separator that has fired is not counted, even while it stays " +
                "on the vessel)."),
            new("altitude_m", Item + "altitude above sea level, in m."),
            new("vertical_speed_mps", Item + "vertical speed, in m/s; up is positive."),
            new("surface_speed_mps", Item + "speed relative to the body's surface, in m/s."),
            new("orbital_speed_mps",
                Item + "orbital speed: speed relative to the body's centre, not turning with the body, in m/s; on the launch " +
                "pad it is the speed of the body's rotation there, not 0."),

            new("id", BothAnswers + "number that identifies the measurement."),
            new("start_ut", BothAnswers + "the game's universal time at which the measurement started, in seconds."),
            new("sample_limit",
                BothAnswers + "the most samples this measurement holds, one sample per physics frame; reaching it ends the " +
                "measurement."),
            new("vessel", BothAnswers + "name of the vessel that was active when the measurement started."),
            new("state", Answer + "whether the measurement still takes samples: running or ended."),
            new("end_ut", Answer + "the game's universal time at which the measurement ended, in seconds; null while running."),
            new("end_reason",
                Answer + "why the measurement ended; null while running. stopped: ended by measure_stop (the tool or the plan " +
                "step). sample_limit: it reached its sample limit. new_flight: a flight scene was loaded from the flight " +
                "scene. scene_change: any other scene load. vessel_change: the active vessel changed. error: taking samples " +
                "failed."),
            new("error", Answer + "description of what failed, given only when end_reason is error; null otherwise."),
            new("sample_count",
                "Appears in two places. At the top level of the get_measurement response: number of samples in the whole " +
                "measurement. In range: number of samples inside the range, 0 when the range holds none."),
            new("range",
                Answer + "which part of the measurement summary, frame_dt_s and samples cover, with from_s, to_s and the " +
                "number of samples in it."),
            new("from_s",
                Range + "start of the range as asked, in elapsed game seconds since start_ut, inclusive; null when not given."),
            new("to_s",
                Range + "end of the range as asked, in elapsed game seconds since start_ut, inclusive; null when not given."),
            new("frame_dt_s",
                Answer + "smallest and largest step of universal time between neighbouring samples in the range, in game " +
                "seconds; null when the range holds fewer than two samples."),
            new("min",
                "Appears in two places. In frame_dt_s: the smallest step between neighbouring samples, in game seconds. In " +
                "each numeric item's entry in summary: the smallest value of that item in the range, in the item's unit."),
            new("max",
                "Appears in two places. In frame_dt_s: the largest step between neighbouring samples, in game seconds. In " +
                "each numeric item's entry in summary: the largest value of that item in the range, in the item's unit."),
            new("summary",
                Answer + "one entry per measurement item, keyed by the item's name, over the samples in the range. Numeric " +
                "items have first, last, min, min_t_s, max, max_t_s and mean; sas, rcs and stage have first, last and " +
                "changes. null when the range holds no samples."),
            new("first", EverySummary + "the item's value in the first sample of the range."),
            new("last", EverySummary + "the item's value in the last sample of the range."),
            new("min_t_s",
                NumericSummary + "the earliest time at which the item had its min value, in elapsed game seconds since " +
                "start_ut."),
            new("max_t_s",
                NumericSummary + "the earliest time at which the item had its max value, in elapsed game seconds since " +
                "start_ut."),
            new("mean",
                NumericSummary + "arithmetic mean of the item over the samples of the range, in the item's unit. The means of " +
                "heading_deg and roll_deg are not corrected for the angle wrap-around at 360 degrees and at ±180 degrees."),
            new("changes",
                "Field of the entries of sas, rcs and stage in summary: the list of times the value differs from the sample " +
                "before it within the range, each with t_s and value; empty when it never changed."),
            new("t_s",
                "Elapsed game seconds since start_ut. Appears in two places. In each entry of changes: the time of the first " +
                "sample with the new value. In the sample list: the first column of every row, the time of that row's sample."),
            new("value",
                "Field of each entry of changes: the item's value from that change on (true or false for sas and rcs; a stage " +
                "number or null for stage)."),
            new("samples",
                Answer + "the sample list of the range, with stride, columns and rows; present only when asked for with " +
                "samples=true."),
            new("stride",
                SampleList + "which samples of the range are in rows. 1 when the range holds no more than max_samples samples; " +
                "otherwise the samples are thinned to every stride-th one, starting with the first."),
            new("columns",
                SampleList + "names of the values in each row, in order: t_s, then ut (the game's universal time of the " +
                "sample, in seconds), then the measurement items (all of them, or those asked for with the items argument)."),
            new("rows",
                SampleList + "the samples themselves, in time order: one list per sample, with its values in the order of " +
                "columns."),
        ];
    }
}
