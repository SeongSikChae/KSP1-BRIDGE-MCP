using KspBridge.Server.Modules.Core;
using KspBridge.Server.Modules.Debug;
using KspBridge.Server.Modules.Flight;
using KspBridge.Server.Modules.Wait;
using KspBridge.Server.Modules.Warp;
using System.Reflection;
using DescriptionAttribute = System.ComponentModel.DescriptionAttribute;

namespace KspBridge.Server.Tests;

[TestClass]
public sealed class ToolDescriptionTests
{
    private static string Of(Type tools, string method)
        => tools.GetMethod(method)!.GetCustomAttribute<DescriptionAttribute>()!.Description;

    private static string Of(Type tools, string method, string parameter)
        => tools.GetMethod(method)!.GetParameters().Single(p => p.Name == parameter)
            .GetCustomAttribute<DescriptionAttribute>()!.Description;

    [TestMethod]
    public void PlanAndWarpDescriptions_TellTheKeptRangeAndTheWarpBlock()
    {
        string submit = Of(typeof(CoreTools), nameof(CoreTools.SubmitPlan));
        string warp = Of(typeof(WarpTools), nameof(WarpTools.SetTimeWarp));
        string debugSwitch = Of(typeof(DebugTools), nameof(DebugTools.DebugSwitchVessel));

        Assert.Contains(
            "A vessel that has had a plan in this flight stays in physics up to 800 km from the active vessel while it is flying " +
            "(situation FLYING, SUB_ORBITAL, ORBITING or ESCAPING), also after that plan ended; landed, splashed or on the pad, " +
            "and for a vessel that never had a plan, the game's default range applies.", submit);
        Assert.Contains("the only rails rate allowed is 1", warp);
        Assert.DoesNotContain("vessel_change", debugSwitch);
        Assert.Contains("running and waiting plans go on", debugSwitch);
    }

    [TestMethod]
    public void ToolDescriptions_SayHowToUseThePlanInputs()
    {
        string status = Of(typeof(CoreTools), nameof(CoreTools.GetStatus));
        string submit = Of(typeof(CoreTools), nameof(CoreTools.SubmitPlan));
        string submitReplace = Of(typeof(CoreTools), nameof(CoreTools.SubmitPlan), "replace");
        string get = Of(typeof(CoreTools), nameof(CoreTools.GetPlan));
        string abort = Of(typeof(CoreTools), nameof(CoreTools.AbortPlan));
        string abortPlanId = Of(typeof(CoreTools), nameof(CoreTools.AbortPlan), "plan_id");
        string flight = Of(typeof(FlightTools), nameof(FlightTools.GetFlight));
        string flightPartId = Of(typeof(FlightTools), nameof(FlightTools.GetFlight), "part_id");
        string waitReplace = Of(typeof(WaitTools), nameof(WaitTools.SubmitWait), "replace");

        Assert.Contains(
            "plan (the plan running on the active vessel, or, when there is none, the most recently ended plan of this flight; " +
            "null when there is neither; with its abort_on. Running and waiting plans of all vessels are in get_plan's plans)",
            status);
        Assert.Contains(
            "plan = {\"steps\":[{\"type\":\"<step type>\",\"params\":{...},\"timeout_s\":<optional>}],\"abort_on\":<optional>," +
            "\"part_id\":<optional>,\"start\":<optional {\"separated_from\":<part id>}>}. " +
            "part_id (a part id from get_parts, an integer 0..4294967295) makes it the plan of the vessel that part belongs to, " +
            "also after vessels split or join. Without part_id it is the plan of the vessel active now, and when that vessel " +
            "splits it goes with the side the game keeps as the old vessel. start (only with part_id) makes the plan wait until " +
            "that part and the separated_from part are in different vessels and the part_id vessel is controllable; without " +
            "start it starts at once.", submit);
        Assert.Contains(
            "A vessel runs one plan at a time; plans of different vessels run together. A plan that starts at once is refused " +
            "(bad_request) when its vessel already runs a plan, unless replace=true, which ends that plan. A plan that would " +
            "start at once is also refused, even with replace=true, while another vessel's warp step is on rails warp. A plan " +
            "that has to wait is accepted, and replace does not end any plan for it. bad_request also when part_id or " +
            "start.separated_from is not a part of a loaded vessel, both are the same part, start is given without part_id or " +
            "with a name other than separated_from, or a value is outside these rules.", submit);
        Assert.AreEqual("End the running plan of this plan's vessel and start this one; used only when the plan starts at once",
            submitReplace);
        Assert.Contains(
            "current: the plan running on the active vessel, null when it runs none (even while other vessels run plans). last: " +
            "the most recently ended plan. plans: every running or waiting plan of all vessels, lowest plan number first, " +
            "current's plan included; an empty list when there is none.", get);
        Assert.Contains(
            "End plans now (end_reason=planner_abort): with plan_id only that running or waiting plan, without it every running " +
            "and waiting plan. The controller releases the vessels of the ended plans. The answer is the summary of one ended " +
            "plan (the one that was running on the active vessel, else the lowest plan number) and plans, every plan this call " +
            "ended. bad_request when plan_id is not an integer of 1 or more, when no running or waiting plan has that number, " +
            "or, without plan_id, when there is no running or waiting plan. list_plan_fields explains the response fields.",
            abort);
        Assert.AreEqual(
            "Number of the running or waiting plan to end (an integer of 1 or more); omit to end every running and waiting plan",
            abortPlanId);
        Assert.Contains(
            "Flight state of a vessel (flight scene only; read-only): the active vessel, or with part_id the vessel that part " +
            "belongs to, with the same fields.", flight);
        Assert.Contains(
            "bad_request when part_id is not an integer 0..4294967295 or no loaded vessel has that part. " +
            "Outside a ready flight scene: not_ready.", flight);
        Assert.AreEqual(
            "Read the vessel this part belongs to (a part id from get_parts, an integer 0..4294967295) instead of the active " +
            "vessel; omit for the active vessel", flightPartId);
        Assert.AreEqual(
            "End only the plan running on the active vessel and start this one; plans on other vessels and waiting plans stay",
            waitReplace);

        Assert.DoesNotContain("the current plan (null when no plan belongs to this flight; with its abort_on)", status);
        Assert.DoesNotContain("If a plan is running, set replace=true to end it and start this one.", submit);
        Assert.DoesNotContain("End a running plan and start this one", submitReplace);
        Assert.DoesNotContain("The running plan (current) and the last ended plan (last).", get);
        Assert.DoesNotContain("End the running plan now (end_reason=planner_abort). The controller releases the vessel.", abort);
        Assert.DoesNotContain("Flight state of the active vessel", flight);
        Assert.DoesNotContain("End a running plan and start this one", waitReplace);
    }
}
