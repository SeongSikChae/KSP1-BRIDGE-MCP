using KspBridge.Mod.Core;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Flight
{
    /// <summary>
    /// Flight observation: flight/get answers a vessel's state (position, speed, orbit, attitude, control state, mass,
    /// thrust, stages and delta-v from the game's calculator; the vessel's communication state when asked for). The vessel is the
    /// active one, or with part_id the one that part belongs to. Read-only; the vessel is never changed.
    /// </summary>
    public sealed class FlightModule : IBridgeModule
    {
        private ModuleContext context;

        public string Name => "flight";

        public void Register(ModuleContext moduleContext)
        {
            context = moduleContext;
            context.AddHandler("get", Get);
        }

        private object Get(Dictionary<string, object> args)
        {
            FlightInclude include = FlightReport.ParseInclude(args.TryGetValue("include", out object raw) ? raw : null);
            uint? partId = FlightArgs.PartId(args);
            // The flight scene has to be ready also when another vessel is asked for.
            Vessel vessel = ActiveVesselGate.Require(context, "get_flight");
            if (partId.HasValue)
                vessel = VesselOfPart(partId.Value);
            FlightData data = FlightSnapshot.Take(vessel);
            if ((include & FlightInclude.Comm) != 0)
                data.Comm = CommSnapshot.Take(vessel);
            return FlightReport.Build(data, include);
        }

        private static Vessel VesselOfPart(uint partId)
        {
            // A part that has died stays in the game's lookup until its object is destroyed.
            if (!FlightGlobals.FindLoadedPart(partId, out Part part) || part == null || part.State == PartStates.DEAD || part.vessel == null)
                throw BridgeException.BadRequest("part_id: no loaded vessel has the part " + partId);
            return part.vessel;
        }
    }
}
