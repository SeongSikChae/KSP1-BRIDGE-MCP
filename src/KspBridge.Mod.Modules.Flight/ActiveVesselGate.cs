using KspBridge.Mod.Core;

namespace KspBridge.Mod.Modules.Flight
{
    /// <summary>The ready check the flight and parts tools start with: the same not_ready conditions for all of them (C10). Other tools judge their own readiness.</summary>
    public static class ActiveVesselGate
    {
        /// <summary>The active vessel when the flight scene can be read, otherwise not_ready with the reason naming <paramref name="tool"/>.</summary>
        public static Vessel Require(ModuleContext context, string tool)
        {
            bool inFlight = HighLogic.LoadedScene == GameScenes.FLIGHT;
            Vessel vessel = inFlight && FlightGlobals.fetch != null ? FlightGlobals.ActiveVessel : null;
            string reason = FlightReadiness.Judge(new FlightReadinessInput
            {
                GameLoaded = HighLogic.CurrentGame != null,
                CoreBlockReason = context.Session.BlockReason(),
                SceneName = context.Session.Scene,
                InFlight = inFlight,
                HasActiveVessel = vessel != null,
            }, tool);
            if (reason != null)
                throw BridgeException.NotReady(reason);
            return vessel;
        }
    }
}
