using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Flight
{
    /// <summary>The active vessel's communication state read from the game (<see cref="CommSnapshot"/>), with no game types in it.</summary>
    public sealed class CommFacts
    {
        public CommFacts(bool enabled, CommConnectionFacts connection)
        {
            Enabled = enabled;
            Connection = connection;
        }

        /// <summary>CommNet is on in the game's difficulty settings.</summary>
        public bool Enabled { get; }

        /// <summary>Null when CommNet is off or the vessel has no communication connection object.</summary>
        public CommConnectionFacts Connection { get; }
    }

    /// <summary>What the vessel's communication connection object says.</summary>
    public sealed class CommConnectionFacts
    {
        public CommConnectionFacts(bool connected, bool connectedHome, double signalStrength, string controlLevel,
            IReadOnlyList<CommLinkFacts> path)
        {
            Connected = connected;
            ConnectedHome = connectedHome;
            SignalStrength = signalStrength;
            ControlLevel = controlLevel;
            Path = path;
        }

        public bool Connected { get; }

        public bool ConnectedHome { get; }

        public double SignalStrength { get; }

        /// <summary>The game's control level name: NONE, PARTIAL_UNMANNED, PARTIAL_MANNED or FULL.</summary>
        public string ControlLevel { get; }

        /// <summary>The links of the control path, vessel side first; empty when there is no path.</summary>
        public IReadOnlyList<CommLinkFacts> Path { get; }
    }

    /// <summary>One link of the control path.</summary>
    public sealed class CommLinkFacts
    {
        public CommLinkFacts(string from, string to, bool toHome, double signalStrength)
        {
            From = from;
            To = to;
            ToHome = toHome;
            SignalStrength = signalStrength;
        }

        /// <summary>Localized name of the vessel-side node.</summary>
        public string From { get; }

        /// <summary>Localized name of the far node.</summary>
        public string To { get; }

        /// <summary>The far node is a ground station.</summary>
        public bool ToHome { get; }

        public double SignalStrength { get; }
    }
}
