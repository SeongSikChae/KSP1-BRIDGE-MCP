using KspBridge.Mod.Modules.Flight;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Monitor
{
    /// <summary>What one judging frame looks at, with no game types in it.</summary>
    internal sealed class MonitorFrame
    {
        public MonitorFrame(double ut, bool onRails, IReadOnlyList<PartTemperatures> parts, double angularRateDps, double? aoaDeg,
            double qKpa, double thrustKn)
        {
            Ut = ut;
            OnRails = onRails;
            Parts = parts;
            AngularRateDps = angularRateDps;
            AoaDeg = aoaDeg;
            QKpa = qKpa;
            ThrustKn = thrustKn;
        }

        /// <summary>Game time in seconds.</summary>
        public double Ut { get; }

        public bool OnRails { get; }

        /// <summary>The parts of the active vessel. The reader may reuse the list for the next frame, so it is only valid while the frame is judged.</summary>
        public IReadOnlyList<PartTemperatures> Parts { get; }

        public double AngularRateDps { get; }

        /// <summary>Null when the surface speed is too low for a direction.</summary>
        public double? AoaDeg { get; }

        public double QKpa { get; }

        public double ThrustKn { get; }
    }
}
