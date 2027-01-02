using KspBridge.Server.Modules.Check;
using KspBridge.Server.Modules.Core;
using KspBridge.Server.Modules.Flight;
using ModelContextProtocol.Protocol;
using System.Text.Json.Nodes;

namespace KspBridge.Server.Tests;

[TestClass]
public sealed class ListTextTests
{
    private const string PlanTool = "list_plan_fields";
    private const string EventTool = "list_event_types";
    private const string FlightTool = "list_flight_fields";

    private const string PlanField =
        "Plan field (every plan summary: get_plan's current, last and plans, and the submit_plan, submit_wait and abort_plan " +
        "answers): ";

    private const string Progress =
        "Progress value of a plan that has not ended (get_plan's current and plans, and the submit_plan and submit_wait answers): ";

    private const string BeforeStep =
        "null until the current step begins (right after submit, between steps and while the plan is waiting).";

    private static Dictionary<string, string> Items(CallToolResult listed)
        => JsonNode.Parse(((TextContentBlock)listed.Content[0]).Text)!["data"]!.AsArray()
            .ToDictionary(item => item!["name"]!.GetValue<string>(), item => item!["description"]!.GetValue<string>());

    // The host and the bridge are not used by the list tools.
    private static Dictionary<string, string> PlanFields() => Items(new CoreTools(null!, null!).ListPlanFields());

    private static Dictionary<string, string> EventTypes() => Items(new CoreTools(null!, null!).ListEventTypes());

    private static Dictionary<string, string> FlightFields() => Items(new FlightTools(null!).ListFlightFields());

    private static void AssertContains(Dictionary<string, string> items, string text, params string[] names)
    {
        foreach (string name in names)
            Assert.Contains(text, items[name], name);
    }

    [TestMethod]
    public void PlanFields_AreThe38Names_AndStateHasWaiting()
    {
        string[] expected =
        [
            "completed", "planner_abort", "step_failed", "timeout", "reload", "scene_change", "new_flight",
            "vessel_destroyed", "part_loss", "no_thrust", "overheat", "tumble", "flip", "docked", "steps", "state", "end_reason",
            "end_detail", "abort_on", "elapsed_s", "step_elapsed_s", "step_timeout_remaining_s", "timeout_s", "step_progress",
            "target_s", "remaining_s", "step_progress_error", "hold", "type", "target", "hold_error",
            "start_failed", "out_of_range", "part_id", "start", "separated_from", "vessel", "vessel_id",
        ];

        Dictionary<string, string> items = PlanFields();

        Assert.HasCount(38, items);
        CollectionAssert.AreEquivalent(expected, items.Keys.ToArray());
        Assert.IsFalse(items.Values.Any(string.IsNullOrWhiteSpace));
        Assert.Contains("waiting", items["state"]);
        Assert.Contains("up to 800 km from the active vessel", items["out_of_range"]);
    }

    [TestMethod]
    public void PhysicsLost_AndItsFieldsAreDescribed()
    {
        Dictionary<string, string> events = EventTypes();

        Assert.HasCount(100, events);
        AssertContains(events, "Event type: a vessel that has had a plan", "physics_lost");
        AssertContains(events, "Fields: change, vessel_id, vessel, distance_m.", "physics_lost");
        AssertContains(events, "on_rails: it went on rails, still loaded, because it is far from the active vessel.", "change");
        AssertContains(events, "unloaded: the game unloaded it because it is far from the active vessel", "change");
        AssertContains(events, "removed: the game removed it while it was out of physics range", "change");
        AssertContains(events, "In physics_lost: the game's id of the vessel", "vessel_id");
        AssertContains(events, "In physics_lost: the name of the vessel.", "vessel");
        AssertContains(events,
            "In physics_lost: the distance (m) between that vessel and the active vessel when it happened; null when it is not " +
            "known.", "distance_m");
    }

    [TestMethod]
    public void TowerEventsAndFields_AreDescribed()
    {
        Dictionary<string, string> events = EventTypes();
        string[] added = ["vessel_caught", "catch_missed", "vessel_released", "tower", "offset_m", "tilt_deg", "exceeded"];

        Assert.HasCount(100, events);
        foreach (string name in added)
            Assert.IsTrue(events.ContainsKey(name) && !string.IsNullOrWhiteSpace(events[name]), name);
        // Only a description that starts so is a type that wait_flight_events accepts.
        AssertContains(events, "Event type: ", "vessel_caught", "catch_missed", "vessel_released");
        AssertContains(events, "Fields: tower, vessel_id, vessel.", "vessel_caught", "vessel_released");
        AssertContains(events,
            "Fields: tower, vessel_id, vessel, offset_m, surface_mps, tilt_deg, exceeded.", "catch_missed");

        AssertContains(events,
            "In physics_lost: the game's id of the vessel (0..4294967295), the same number as vessel_id of a plan summary.",
            "vessel_id");
        AssertContains(events,
            "In vessel_caught, catch_missed and vessel_released: that id of the vessel the tower caught, missed or let go of.",
            "vessel_id");
        AssertContains(events, "In physics_lost: the name of the vessel.", "vessel");
        AssertContains(events,
            "In vessel_caught, catch_missed and vessel_released: the name of the vessel the tower caught, missed or let go of.",
            "vessel");
        AssertContains(events, "In touchdown: the surface speed (m/s); read on the touchdown frame", "surface_mps");
        AssertContains(events, "In catch_missed: the speed (m/s) of the vessel over the ground.", "surface_mps");
    }

    [TestMethod]
    public void OnlyLogicStartedSaysItHasNoPlanId()
    {
        string[] names = EventTypes()
            .Where(item => item.Value.Contains("no plan_id", StringComparison.OrdinalIgnoreCase)
                || item.Value.Contains("without a plan_id", StringComparison.OrdinalIgnoreCase))
            .Select(item => item.Key)
            .ToArray();

        CollectionAssert.AreEqual(new[] { "logic_started" }, names);
    }

    [TestMethod]
    public void ListItems_HoldTheAgreedTexts()
    {
        Dictionary<string, string> plan = PlanFields();

        AssertContains(plan, PlanField, "steps", "end_reason", "end_detail", "abort_on", "part_id", "start", "vessel",
            "vessel_id");
        AssertContains(plan, Progress, "elapsed_s", "step_elapsed_s", "step_timeout_remaining_s", "step_progress",
            "step_progress_error", "hold", "hold_error");
        AssertContains(plan, BeforeStep, "step_elapsed_s", "step_timeout_remaining_s", "step_progress", "step_progress_error");
        AssertContains(plan,
            "Appears in two places. State of a plan (every plan summary): waiting (the start condition is not met yet, so no step " +
            "has started), pending, running, completed or aborted. State of each step in steps: pending, running, done, failed " +
            "or aborted.", "state");
        AssertContains(plan,
            "End reason: the planner ended the plan, with abort_plan or by submitting a new plan with replace=true that replaced " +
            "it.", "planner_abort");
        AssertContains(plan,
            "End reason: the mod logic that held the plan, running or waiting, was stopped, as when the mod is reloaded.",
            "reload");
        AssertContains(plan,
            "End reason: a docking port of the plan's vessel docked to another vessel while the plan was running, whether or not " +
            "that changed the active vessel; when both vessels run a plan, both end with it. The event docked, recorded before " +
            "the plan ended, tells which ports and vessels joined.", "docked");
        AssertContains(plan, "End reason: the game was asked to load another scene while the plan was running or waiting.",
            "scene_change");
        AssertContains(plan, "a part of the plan's vessel entered the overheat critical state", "overheat");
        AssertContains(plan,
            PlanField + "the part_id the plan was submitted with, null when none. As a member of the plan object: the id " +
            "(get_parts id) of a part of the vessel the plan is for; the plan's vessel stays the one that part belongs to when " +
            "vessels split or join. Without it the plan is for the vessel active at submit.", "part_id");
        AssertContains(plan,
            PlanField + "the start condition the plan was submitted with ({separated_from}), null when none. As a member of the " +
            "plan object, given only with part_id: the plan stays in state waiting until the part_id part and the separated_from " +
            "part are in different vessels and the plan's vessel is controllable.", "start");
        AssertContains(plan,
            "Member of start: the id of the reference part; the plan starts after the part_id part and this part are in different " +
            "vessels. It cannot be the part_id part.", "separated_from");
        AssertContains(plan, PlanField + "the name of the plan's vessel; in an ended plan, the name when it ended.", "vessel");
        AssertContains(plan,
            PlanField + "the game's id of the plan's vessel (0..4294967295); in an ended plan, the id when it ended.",
            "vessel_id");
        AssertContains(plan,
            "End reason: a waiting plan ended without starting: the separated_from part was destroyed before the separation, the " +
            "part_id part was destroyed, or its vessel already ran a plan when it was to start; end_detail says which, with the " +
            "part id or that plan's number. It does not set the throttle to 0.", "start_failed");
        AssertContains(plan,
            "End reason: the plan's vessel left the physics range: it is so far from the active vessel that the game unloaded it " +
            "or put it on rails (being on rails together with the active vessel during rails warp or a vessel switch does not " +
            "count). While flying (situation FLYING, SUB_ORBITAL, ORBITING or ESCAPING) the plan's vessel stays in physics up " +
            "to 800 km from the active vessel; landed, splashed or on the pad it has the game's default range. end_detail gives " +
            "the distance from the active vessel. It does not set the throttle to 0.", "out_of_range");

        Dictionary<string, string> flight = FlightFields();

        AssertContains(flight,
            "The name of the vessel the values are of: the active vessel, or with part_id the vessel that part belongs to.",
            "vessel");
        AssertContains(flight, "for watching the vessel for trouble", "condition");
        AssertContains(flight, "among the vessel's parts", "max_temp_ratio");
        AssertContains(flight, "the vessel's communication (CommNet) state", "comm");
        AssertContains(flight,
            "Whether delta-v values are given. False when the vessel is not the active vessel (the game computes delta-v only for " +
            "the active vessel, so values left from when it was active are not given) and while the game's delta-v calculator " +
            "has no values yet; then delta_v_not_ready_reason says why and the delta-v values are null.", "delta_v_ready");
        AssertContains(flight,
            "Why no delta-v values are given (the vessel is not the active vessel, or the game's delta-v calculator has no values " +
            "yet); null while delta_v_ready is true.", "delta_v_not_ready_reason");

        Dictionary<string, string> events = EventTypes();

        AssertContains(events, "a step of a running plan ", "step_started", "step_completed");
        AssertContains(events,
            "from control steps. The throttle of the plan's vessel was set to 0 because a plan that had set up the throttle (with " +
            "a throttle step, approach, ascend, circularize or execute_node) ended by planner_abort, step_failed, timeout, " +
            "reload, part_loss, no_thrust, overheat, tumble or flip, whether or not that vessel was the active one. It has the " +
            "plan_id of that plan. Its field from is the throttle value just before the throttle was set to 0; that throttle is " +
            "the same one the field throttle of get_flight shows for that vessel.", "throttle_cut");
        AssertContains(events, "It has the plan_id of that plan.", "stage_activated", "action_group_changed");
        AssertContains(events,
            "a docking port of a running plan's vessel docked to another vessel, whatever its step, so that plan ends with the " +
            "end reason docked. It has the plan_id of that plan and comes before its plan_aborted; when both joined vessels run " +
            "a plan, each plan gets its own docked event. Fields: part_id, other_part_id, other_vessel_id, other_vessel, " +
            "relative_speed_mps, active_vessel_changed.", "docked");
        AssertContains(events, "the plan's vessel lost parts; recorded whenever that happens while that plan runs.", "parts_lost");
        AssertContains(events, "a part of the plan's vessel entered or left", "overheat_warning", "overheat_critical");
        AssertContains(events, "recorded only while that plan runs and not while its vessel is on rails.", "overheat_warning");
        AssertContains(events,
            "recorded only while that plan runs and not while its vessel is on rails, whatever abort_on.overheat is.",
            "overheat_critical");
        AssertContains(events, "when the plan ends, its vessel goes on rails or the part leaves that vessel,",
            "overheat_warning", "overheat_critical");
        AssertContains(events, "when the plan ends or its vessel goes on rails,", "tumble_warning", "flip_warning");
        AssertContains(events, "the plan's vessel entered or left", "tumble_warning", "flip_warning");
        AssertContains(events, "recorded only while that plan runs", "tumble_warning", "flip_warning", "touchdown");
        AssertContains(events, "the plan's vessel touched down", "touchdown");
        AssertContains(events, "The event has the plan_id of that plan.", "touchdown");
        AssertContains(events, "read on that frame from the plan's vessel", "touchdown");
        AssertContains(events, "the part id of the one that was on the vessel of the event's plan before the docking.", "part_id");
        AssertContains(events,
            "the part id of the one that was on the other vessel, the one the plan's vessel docked to, before the docking.",
            "other_part_id");
        AssertContains(events, "the vessel id the other vessel (the one the plan's vessel docked to) had before the docking.",
            "other_vessel_id");
        AssertContains(events, "the name the other vessel (the one the plan's vessel docked to) had before the docking.",
            "other_vessel");
        AssertContains(events, "the same value as situation of get_flight for that vessel", "situation");
        AssertContains(events, "the same value as body of get_flight for that vessel", "body");
        AssertContains(events, "the same value as position.latitude_deg of get_flight for that vessel", "latitude_deg");
        AssertContains(events, "the same value as position.longitude_deg of get_flight for that vessel", "longitude_deg");
    }

    [TestMethod]
    public void FlightFields_ReferenceIsTheLargerOfLastActivatedAndNext()
    {
        Assert.AreEqual(
            "Field of stage: number of the reference stage, the larger of last_activated and next, or the one of them that is " +
            "not null; delta_v_mps, delta_v_vac_mps, burn_time_s and twr in stage are the values of this stage.",
            FlightFields()["reference"]);
    }

    [TestMethod]
    public void CheckFields_LeftoverFuelSaysWhenItIsNotRaised()
    {
        string[] expected =
        [
            "no_separation", "fuel_blocked", "no_engine_fuel", "com_offset", "no_control", "low_launch_twr",
            "booster_launch_twr", "leftover_fuel", "no_parachute", "col_ahead_of_com", "no_lift_surface", "stages", "stage",
            "start_mass_t", "end_mass_t", "dry_mass_t", "fuel_mass_t", "dv_asl_ms", "dv_vac_ms", "twr_asl", "twr_vac", "burn_s",
            "com_offset_m", "com_offset_deg", "total", "warnings", "code", "parts", "message", "values",
        ];

        // The host is not used by the list tool.
        Dictionary<string, string> items = Items(new CheckTools(null!).ListCheckFields());

        Assert.HasCount(30, items);
        CollectionAssert.AreEquivalent(expected, items.Keys.ToArray());
        Assert.AreEqual(
            "Warning code: fuel is left after the last stage. Not raised for a tank when all of these hold: at least one engine " +
            "that draws from it stays on the ship after the last separation, all engines that draw from it mix their fuels in " +
            "the same ratio, and every tank those engines draw from, dropped ones included, is filled in that ratio (less than " +
            "1 unit of fuel would be left over).",
            items["leftover_fuel"]);
    }

    [TestMethod]
    public void NoListItemKeepsTheSingleActivePlanWording()
    {
        (string Tool, string Name, string Description)[] items =
        [
            .. PlanFields().Select(i => (PlanTool, i.Key, i.Value)),
            .. EventTypes().Select(i => (EventTool, i.Key, i.Value)),
            .. FlightFields().Select(i => (FlightTool, i.Key, i.Value)),
        ];

        string[] speakOfTheActiveVessel = items
            .Where(i => i.Description.Contains("active vessel", StringComparison.OrdinalIgnoreCase))
            .Select(i => i.Tool + " " + i.Name)
            .ToArray();
        string[] oldWording = ["the running plan", "while a plan runs", "while a plan was running"];

        CollectionAssert.AreEquivalent(new[]
        {
            PlanTool + " docked", PlanTool + " out_of_range",
            EventTool + " active_vessel_changed", EventTool + " physics_lost", EventTool + " change", EventTool + " distance_m",
            FlightTool + " vessel", FlightTool + " delta_v_ready", FlightTool + " delta_v_not_ready_reason",
        }, speakOfTheActiveVessel);
        Assert.IsEmpty(items
            .Where(i => oldWording.Any(w => i.Description.Contains(w, StringComparison.OrdinalIgnoreCase)))
            .Select(i => i.Tool + " " + i.Name)
            .ToArray());
    }
}
