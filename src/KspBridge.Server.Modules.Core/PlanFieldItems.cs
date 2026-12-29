namespace KspBridge.Server.Modules.Core
{
    /// <summary>Items of list_plan_fields: plan response fields, plan end reasons and abort_on keys.</summary>
    internal static class PlanFieldItems
    {
        private const string PlanField =
            "Plan field (every plan summary: get_plan's current, last and plans, and the submit_plan, submit_wait and abort_plan " +
            "answers): ";
        private const string Progress =
            "Progress value of a plan that has not ended (get_plan's current and plans, and the submit_plan and submit_wait " +
            "answers): ";
        private const string BeforeStep =
            "null until the current step begins (right after submit, between steps and while the plan is waiting).";

        public static IReadOnlyList<ListItem> All { get; } =
        [
            new("steps",
                PlanField + "the plan's steps in order, each with its own state. The plan's step_index is the number, " +
                "counted from 0, of its current step in steps, and step_type is that step's type. In a completed plan " +
                "step_index equals step_count and step_type is null."),
            new("state",
                "Appears in two places. State of a plan (every plan summary): waiting (the start condition is not met yet, so no " +
                "step has started), pending, running, completed or aborted. State of each step in steps: pending, running, done, " +
                "failed or aborted."),
            new("end_reason",
                PlanField + "why the plan ended, as one of the end reason items of this list; null while the plan has not ended."),
            new("end_detail",
                PlanField + "text that goes with end_reason and says what happened, such as which step failed and why or the " +
                "reason given when the planner ended the plan; null when there is nothing to add."),
            new("abort_on",
                PlanField + "which safety aborts the plan has on, as true or false for each abort_on key item of this list. " +
                "The same name is the optional member of the plan object that turns them on or off."),
            new("part_id",
                PlanField + "the part_id the plan was submitted with, null when none. As a member of the plan object: the id " +
                "(get_parts id) of a part of the vessel the plan is for; the plan's vessel stays the one that part belongs to when " +
                "vessels split or join. Without it the plan is for the vessel active at submit."),
            new("start",
                PlanField + "the start condition the plan was submitted with ({separated_from}), null when none. As a member of " +
                "the plan object, given only with part_id: the plan stays in state waiting until the part_id part and the " +
                "separated_from part are in different vessels and the plan's vessel is controllable."),
            new("separated_from",
                "Member of start: the id of the reference part; the plan starts after the part_id part and this part are in " +
                "different vessels. It cannot be the part_id part."),
            new("vessel", PlanField + "the name of the plan's vessel; in an ended plan, the name when it ended."),
            new("vessel_id",
                PlanField + "the game's id of the plan's vessel (0..4294967295); in an ended plan, the id when it ended."),

            new("completed", "End reason: every step finished, so the plan ran to its end."),
            new("planner_abort",
                "End reason: the planner ended the plan, with abort_plan or by submitting a new plan with replace=true that " +
                "replaced it."),
            new("step_failed",
                "End reason: a step could not go on because it reported a failure or an error occurred while the plan ran it."),
            new("timeout", "End reason: a step ran longer than its timeout_s."),
            new("reload",
                "End reason: the mod logic that held the plan, running or waiting, was stopped, as when the mod is reloaded."),
            new("vessel_change",
                "End reason: the game's active vessel changed, for whatever reason (including a switch the game makes by itself " +
                "after a separation); every running and waiting plan ends with it. After a docking, a plan running on a joined " +
                "vessel ends with docked instead."),
            new("docked",
                "End reason: a docking port of the plan's vessel docked to another vessel while the plan was running, whether or " +
                "not that changed the active vessel; when both vessels run a plan, both end with it. The event docked, recorded " +
                "before the plan ended, tells which ports and vessels joined."),
            new("scene_change",
                "End reason: the game was asked to load another scene while the plan was running or waiting."),
            new("start_failed",
                "End reason: a waiting plan ended without starting: the separated_from part was destroyed before the separation, " +
                "the part_id part was destroyed, or its vessel already ran a plan when it was to start; end_detail says which, " +
                "with the part id or that plan's number. It does not set the throttle to 0."),
            new("out_of_range",
                "End reason: the plan's vessel left the physics range: it is so far from the active vessel that the game unloaded " +
                "it or put it on rails (being on rails together with the active vessel during rails warp or a vessel switch does " +
                "not count). end_detail gives the distance from the active vessel. It does not set the throttle to 0."),
            new("new_flight",
                "End reason: while in flight, the game was asked to load the flight scene again, starting a new flight."),
            new("vessel_destroyed", "End reason: the vessel was destroyed. This safety abort is always on."),
            new("part_loss",
                "Appears in two places. End reason: the vessel lost a part by an explosion or a broken joint (staging is no " +
                "loss). abort_on key: whether that ends the plan; on by default, turn it off with " +
                "abort_on={\"part_loss\":false}."),
            new("no_thrust",
                "Appears in two places. End reason: the throttle was up and every engine that ran was out. abort_on key: " +
                "whether that ends the plan; off by default so a plan can wait for burnout and stage, turn it on with " +
                "abort_on={\"no_thrust\":true}."),
            new("overheat",
                "Appears in two places. End reason: a part of the plan's vessel entered the overheat critical state (its " +
                "temperature ratio reached 0.95 or more), so the plan ended on the frame of that overheat_critical enter event; " +
                "end_detail names the part, with its part_id, its temperature ratio and whether that ratio is the internal or " +
                "the skin one, for the part with the highest ratio among those that entered on that frame. abort_on key: " +
                "whether that ends the plan; on by default, turn it off with abort_on={\"overheat\":false}."),
            new("tumble",
                "Appears in two places. End reason: the vessel entered the tumbling state (its angular velocity stayed at 90 " +
                "deg/s or more for 0.5 s), so the plan ended on the frame of that tumble_warning enter event; end_detail has " +
                "the magnitude of the angular velocity. abort_on key: whether that ends the plan; off by default, turn it on " +
                "with abort_on={\"tumble\":true}."),
            new("flip",
                "Appears in two places. End reason: the vessel entered the flipping state (its angle of attack stayed at 30 " +
                "deg or more for 1 s while the thrust was above 0 and the dynamic pressure was 2 kPa or more), so the plan " +
                "ended on the frame of that flip_warning enter event; end_detail has the angle of attack, the dynamic " +
                "pressure and the thrust. abort_on " +
                "key: whether that ends the plan; off by default, turn it on with abort_on={\"flip\":true}."),

            new("elapsed_s", Progress + "game seconds since the plan was submitted."),
            new("step_elapsed_s", Progress + "game seconds since the current step began; " + BeforeStep),
            new("step_timeout_remaining_s",
                Progress + "game seconds left before the current step times out; null without timeout_s, and " + BeforeStep),
            new("timeout_s",
                "Field of each step in steps, and an optional member of each step in the plan object: the step's time limit " +
                "in game seconds; null in the response when the step has none."),
            new("step_progress",
                Progress + "what the current step reports about its progress, e.g. a wait step reports target_s and " +
                "remaining_s. null when the step reports nothing, and " + BeforeStep),
            new("target_s", "Member of step_progress for a wait step: how long the step is to wait, in game seconds."),
            new("remaining_s",
                "Member of step_progress for a wait step or a warp step: game seconds left, until the wait is over for a wait step " +
                "and until the target time for a warp step."),
            new("step_progress_error",
                Progress + "why the current step's step_progress could not be read; null when there was no error, and " +
                BeforeStep),

            new("hold",
                Progress + "what the plan keeps holding across steps, e.g. {type: attitude, target}; null when nothing is held."),
            new("type",
                "Appears in two places. In each step in steps: the step type, one of those list_step_types gives. In hold: " +
                "what kind of thing is held, e.g. attitude."),
            new("target", "Member of hold: what the plan is holding to, e.g. the attitude to keep when type is attitude."),
            new("hold_error", Progress + "why hold could not be read; null when there was no error."),
        ];
    }
}
