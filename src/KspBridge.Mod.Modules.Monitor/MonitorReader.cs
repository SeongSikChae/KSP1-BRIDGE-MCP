using KspBridge.Mod.Modules.Flight;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Monitor
{
    /// <summary>Reads the active vessel into a <see cref="MonitorFrame"/> (game side).</summary>
    internal sealed class MonitorReader
    {
        private static readonly IReadOnlyList<PartTemperatures> NoParts = new PartTemperatures[0];

        /// <summary>One list for every frame; it is refilled on each read, and a frame is judged before the next read.</summary>
        private readonly List<PartTemperatures> parts = new List<PartTemperatures>();

        /// <summary>Null when there is no active vessel.</summary>
        public MonitorFrame Read()
        {
            Vessel vessel = FlightGlobals.ActiveVessel;
            if (vessel == null)
                return null;

            FlightData data = FlightSnapshot.TakeBasic(vessel);
            if (data.Warp.OnRails)
                return new MonitorFrame(data.UT, true, NoParts, data.AngularRateDps, data.AoaDeg, data.QKpa, data.Thrust);

            FlightSnapshot.ReadTemperatures(vessel, parts);
            return new MonitorFrame(data.UT, false, parts, data.AngularRateDps, data.AoaDeg, data.QKpa, data.Thrust);
        }
    }
}
