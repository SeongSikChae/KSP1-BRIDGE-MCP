using CommNet;
using KSP.Localization;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Flight
{
    /// <summary>Reads the active vessel's communication state from the game into the pure <see cref="CommFacts"/> (KSP side).</summary>
    public static class CommSnapshot
    {
        public static CommFacts Take(Vessel v)
        {
            if (!CommNetScenario.CommNetEnabled)
                return new CommFacts(false, null);
            CommNetVessel connection = v.Connection;
            if (connection == null)
                return new CommFacts(true, null);

            CommPath controlPath = connection.ControlPath;
            List<CommLinkFacts> path = new List<CommLinkFacts>(controlPath.Count);
            foreach (CommLink link in controlPath)
            {
                path.Add(new CommLinkFacts(Localizer.Format(link.a.displayName), Localizer.Format(link.b.displayName), link.b.isHome,
                    link.signalStrength));
            }
            return new CommFacts(true, new CommConnectionFacts(connection.IsConnected, connection.IsConnectedHome, connection.SignalStrength,
                v.CurrentControlLevel.ToString(), path));
        }
    }
}
