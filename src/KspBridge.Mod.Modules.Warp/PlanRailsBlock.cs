using KspBridge.Mod.Core;

namespace KspBridge.Mod.Modules.Warp
{
    /// <summary>
    /// Rules rails warp out while a vessel that has had a plan, is not the active one, has not left physics range and is flying
    /// is burning or inside an atmosphere: a rails warp in effect goes to rate 1.
    /// </summary>
    internal sealed class PlanRailsBlock
    {
        private readonly ICoordinator coordinator;
        private readonly IWarpGame game;

        public PlanRailsBlock(ICoordinator coordinator, IWarpGame game)
        {
            this.coordinator = coordinator;
            this.game = game;
        }

        /// <summary>Rails warp is ruled out, as of the last physics frame.</summary>
        public bool Blocking { get; private set; }

        /// <summary>One physics frame, after the plans have run.</summary>
        public void Update()
        {
            Blocking = game.Available && AnyVesselRulesOutRails();
            if (!Blocking)
                return;
            WarpReading now = game.Read();
            if (now.Rails && now.Warping)
                game.SetRate(0, instant: true);
        }

        private bool AnyVesselRulesOutRails()
        {
            foreach (uint vesselId in coordinator.PlannedVesselIds)
            {
                PlanVesselReading vessel = game.ReadPlanVessel(vesselId);
                if (vessel != null && !vessel.Active && !vessel.OutOfRange && vessel.Flying
                    && (vessel.Thrusting || vessel.InAtmosphere))
                    return true;
            }
            return false;
        }
    }
}
