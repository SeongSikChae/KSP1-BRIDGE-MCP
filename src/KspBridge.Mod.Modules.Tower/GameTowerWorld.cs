namespace KspBridge.Mod.Modules.Tower
{
    /// <summary>Towers on the home body, carried by the space center so that they turn with the planet.</summary>
    internal sealed class GameTowerWorld : ITowerWorld
    {
        public ITowerStructure Build(TowerSite site)
            => new GameTower(site, FlightGlobals.GetHomeBody(), PSystemSetup.Instance.SCTransform);

        public bool TryGetVesselId(uint partId, out uint vesselId)
        {
            Part part = LoadedPart(partId);
            vesselId = part != null ? part.vessel.persistentId : 0;
            return part != null;
        }

        public string VesselName(uint vesselId)
        {
            foreach (Vessel vessel in FlightGlobals.Vessels)
            {
                if (vessel != null && vessel.persistentId == vesselId)
                    return vessel.GetDisplayName();
            }
            return null;
        }

        /// <summary>The living part of a loaded vessel with that number; null when there is none.</summary>
        internal static Part LoadedPart(uint partId)
            // A part that has died stays in the game's lookup until its object is destroyed.
            => FlightGlobals.FindLoadedPart(partId, out Part part) && part != null && part.State != PartStates.DEAD
                    && part.vessel != null
                ? part
                : null;
    }
}
