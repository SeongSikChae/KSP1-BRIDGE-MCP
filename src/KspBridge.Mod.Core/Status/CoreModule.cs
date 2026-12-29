using KspBridge.Mod.Loader;
using KspBridge.Shared;
using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;

namespace KspBridge.Mod.Core
{
    /// <summary>Core routes: status, plan submit/get/abort, events, step types.</summary>
    internal sealed class CoreModule
    {
        private readonly LogicEntry logic;

        public CoreModule(LogicEntry logic) => this.logic = logic;

        public void Register(Router router)
        {
            router.Add("core/status", _ => Status());
            router.Add("core/plan.submit", args => logic.Coordinator.Submit(args.Obj("plan", required: true), args.Bool("replace")));
            router.Add("core/plan.get", _ => PlanGet(logic.Coordinator));
            router.Add("core/plan.abort", args => PlanAbort(logic.Coordinator, args));
            router.Add("core/events", EventsSince);
            router.Add("core/step_types", _ => logic.Steps.Types
                .Select(t => (object)new Dictionary<string, object> { ["name"] = t.Name, ["description"] = t.Describe() }).ToList());
        }

        internal static Dictionary<string, object> PlanGet(Coordinator coordinator)
            => new Dictionary<string, object>
            {
                ["current"] = coordinator.CurrentSummaryWithProgress(),
                ["last"] = coordinator.LastSummary,
                ["plans"] = coordinator.PlanListWithProgress(),
            };

        /// <summary>Ends the plan named by plan_id, or every running or waiting plan when it is left out.</summary>
        internal static Dictionary<string, object> PlanAbort(Coordinator coordinator, Dictionary<string, object> args)
        {
            string reason = args.Str("reason", "aborted by planner");
            if (!args.TryGetValue("plan_id", out object given) || given == null)
            {
                return coordinator.Abort(EndReasons.PlannerAbort, reason)
                    ?? throw BridgeException.BadRequest("no plan is running or waiting");
            }
            if (!(given is double number && number >= 1 && number == Math.Floor(number)))
                throw BridgeException.BadRequest("'plan_id' must be an integer of 1 or more");
            return (number <= int.MaxValue ? coordinator.AbortPlan((int)number, EndReasons.PlannerAbort, reason) : null)
                ?? throw BridgeException.BadRequest("no running or waiting plan has the id " + number.ToString(CultureInfo.InvariantCulture));
        }

        private object EventsSince(Dictionary<string, object> args)
        {
            long since = (long)(args.Num("since") ?? 0);
            int limit = (int)(args.Num("limit") ?? 100);
            return new Dictionary<string, object>
            {
                ["events"] = logic.Events.Since(since, limit),
                ["last_seq"] = logic.Events.LastSeq,
            };
        }

        /// <summary>
        /// Plan shown in status: the plan running on the active vessel, or the last ended one if it ran in the current flight
        /// session.
        /// </summary>
        internal object StatusPlan()
        {
            Dictionary<string, object> plan = logic.Coordinator.StatusSummary(logic.Session.Id);
            if (plan == null)
                return null;
            return new Dictionary<string, object>
            {
                ["id"] = plan["id"],
                ["state"] = plan["state"],
                ["step_index"] = plan["step_index"],
                ["step_type"] = plan["step_type"],
                ["end_reason"] = plan["end_reason"],
                ["abort_on"] = plan.TryGetValue("abort_on", out object abortOn) ? abortOn : null,
            };
        }

        private object Status()
        {
            ILoaderHost host = logic.Host;
            string block = logic.Session.BlockReason();
            return new Dictionary<string, object>
            {
                ["scene"] = logic.Session.Scene,
                ["ready"] = block == null,
                ["not_ready_reason"] = block,
                ["session_id"] = logic.Session.Id,
                ["versions"] = new Dictionary<string, object>
                {
                    ["mod_loader"] = host.LoaderVersion,
                    ["mod_logic"] = typeof(LogicEntry).Assembly.GetName().Version.ToString(),
                    ["loader_api"] = LoaderApi.Version,
                    ["protocol"] = Protocol.Version,
                    ["modules"] = host.GenerationAssemblies.Select(a => (object)(a.GetName().Name + " " + a.GetName().Version)).ToList(),
                },
                ["generation"] = new Dictionary<string, object>
                {
                    ["n"] = host.Generation,
                    ["loaded_at"] = host.LoadedAtUtc.ToString("o", CultureInfo.InvariantCulture),
                    ["last_error"] = host.LastError,
                },
                ["vessel"] = VesselSummary(),
                ["plan"] = StatusPlan(),
                ["controller"] = new Dictionary<string, object>
                {
                    ["attached"] = logic.Controller.Attached,
                    ["vessel"] = logic.Controller.AttachedVessel,
                    ["bridge_flybywire_handlers"] = Controller.CountBridgeHandlers(),
                },
            };
        }

        private static object VesselSummary()
        {
            if (HighLogic.LoadedScene != GameScenes.FLIGHT || FlightGlobals.fetch == null)
                return null;
            Vessel v = FlightGlobals.ActiveVessel;
            if (v == null)
                return null;
            return new Dictionary<string, object>
            {
                ["name"] = v.GetDisplayName(),
                ["situation"] = v.situation.ToString(),
                ["body"] = v.mainBody != null ? v.mainBody.bodyName : null,
                ["altitude_m"] = Math.Round(v.altitude, 1),
            };
        }
    }
}
