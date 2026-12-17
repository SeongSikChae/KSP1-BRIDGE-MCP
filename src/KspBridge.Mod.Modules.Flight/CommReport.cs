using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Flight
{
    /// <summary>Builds the comm part of the get_flight answer from <see cref="CommFacts"/> (pure).</summary>
    public static class CommReport
    {
        public static Dictionary<string, object> Build(CommFacts facts)
        {
            CommConnectionFacts connection = facts.Enabled ? facts.Connection : null;
            if (connection == null)
            {
                return new Dictionary<string, object>
                {
                    ["enabled"] = facts.Enabled,
                    ["connected"] = null,
                    ["connected_home"] = null,
                    ["signal_strength"] = null,
                    ["control_level"] = null,
                    ["path"] = null,
                };
            }

            List<object> path = new List<object>(connection.Path.Count);
            foreach (CommLinkFacts link in connection.Path)
            {
                path.Add(new Dictionary<string, object>
                {
                    ["from"] = link.From,
                    ["to"] = link.To,
                    ["to_home"] = link.ToHome,
                    ["signal_strength"] = link.SignalStrength,
                });
            }
            return new Dictionary<string, object>
            {
                ["enabled"] = true,
                ["connected"] = connection.Connected,
                ["connected_home"] = connection.ConnectedHome,
                ["signal_strength"] = connection.SignalStrength,
                ["control_level"] = connection.ControlLevel,
                ["path"] = path,
            };
        }
    }
}
