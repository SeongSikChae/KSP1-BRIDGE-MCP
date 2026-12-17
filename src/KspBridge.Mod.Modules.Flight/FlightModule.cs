using KspBridge.Mod.Core;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Flight
{
    /// <summary>
    /// Flight observation: flight/get answers the active vessel's state (position, speed, orbit, attitude, control state, mass,
    /// thrust, stages and delta-v from the game's calculator; the vessel's communication state when asked for). Read-only; the vessel is never changed.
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
            Vessel vessel = ActiveVesselGate.Require(context, "get_flight");
            FlightData data = FlightSnapshot.Take(vessel);
            if ((include & FlightInclude.Comm) != 0)
                data.Comm = CommSnapshot.Take(vessel);
            return FlightReport.Build(data, include);
        }
    }
}
