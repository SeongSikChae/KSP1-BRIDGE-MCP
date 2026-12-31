using KspBridge.Mod.Core;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Tower
{
    /// <summary>
    /// Owns the towers of one logic generation: there are none or one on every site. Every request answers what there is
    /// after it is done (C01-E2); a refused one throws bad_request and changes nothing.
    /// </summary>
    internal sealed class TowerCommands
    {
        private readonly ITowerWorld world;
        private readonly EventLog events;
        private readonly Action<string> log;
        private readonly List<CatchTower> towers = new List<CatchTower>();

        public TowerCommands(ITowerWorld world, EventLog events, Action<string> log)
        {
            this.world = world;
            this.events = events;
            this.log = log;
        }

        /// <summary>Changes nothing when the towers are already there.</summary>
        public Dictionary<string, object> Create()
        {
            if (towers.Count == 0)
                BuildAll();
            return Get();
        }

        public Dictionary<string, object> Delete()
        {
            foreach (CatchTower tower in towers)
            {
                if (IsBusy(tower))
                    throw BridgeException.BadRequest("tower " + tower.Site.Number + " is " + StateName(tower)
                        + "; release its vessel with release_vessel before removing the towers");
            }
            RemoveAll();
            return Get();
        }

        public Dictionary<string, object> Get() => TowerReport.Build(towers);

        /// <summary>Prepares the part for the tower (tower/catch).</summary>
        public Dictionary<string, object> Catch(Dictionary<string, object> args)
        {
            int number = TowerArgs.Tower(args);
            uint partId = TowerArgs.PartId(args);
            if (!world.TryGetVesselId(partId, out _))
                throw BridgeException.BadRequest("part_id: no loaded vessel has the part " + partId);
            CatchTower tower = Built(number);
            if (IsBusy(tower))
                throw BridgeException.BadRequest("tower " + number + " is " + StateName(tower) + " and takes no other part");
            tower.Prepare(partId);
            return Get();
        }

        /// <summary>Lets go of what the tower holds (tower/release).</summary>
        public Dictionary<string, object> Release(Dictionary<string, object> args)
        {
            CatchTower tower = Built(TowerArgs.Tower(args));
            if (tower.State != TowerState.Holding)
                throw BridgeException.BadRequest("tower " + tower.Site.Number + " holds no vessel (it is " + StateName(tower) + ")");
            tower.Release();
            return Get();
        }

        public void PhysicsUpdate(double stepS)
        {
            foreach (CatchTower tower in towers)
            {
                // The core does not guard physics updates: an exception would skip the other tower and later updates.
                try
                {
                    tower.PhysicsUpdate(stepS);
                }
                catch (Exception ex)
                {
                    log("tower " + tower.Site.Number + " update failed: " + ex);
                }
            }
        }

        public void OnVesselOffRails(uint vesselId)
        {
            foreach (CatchTower tower in towers)
                tower.OnVesselOffRails(vesselId);
        }

        public void RemoveAll()
        {
            foreach (CatchTower tower in towers)
                tower.Destroy();
            towers.Clear();
        }

        private static bool IsBusy(CatchTower tower)
            => tower.State == TowerState.Closing || tower.State == TowerState.Holding;

        private static string StateName(CatchTower tower) => TowerReport.StateName(tower.State);

        /// <summary>The towers stand in number order, so the number gives the place.</summary>
        private CatchTower Built(int number)
            => towers.Count > 0
                ? towers[number - 1]
                : throw BridgeException.BadRequest("there are no towers; create_tower builds them");

        private void BuildAll()
        {
            try
            {
                foreach (TowerSite site in TowerSite.All)
                    towers.Add(new CatchTower(site, world.Build(site), world, events));
            }
            catch
            {
                RemoveAll();
                throw;
            }
        }
    }
}
