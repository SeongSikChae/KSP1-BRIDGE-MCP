using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Target;

namespace KspBridge.Mod.Modules.Docking.Conformance
{
    /// <summary>
    /// A game that has the facts of one line and tells whether anything was written to it. The target port is at the origin and
    /// faces +x, and the control port is on that axis at the line's axial distance, facing it.
    /// </summary>
    internal sealed class FactsDockWorld : IDockWorld
    {
        private readonly DockTarget target;
        private readonly DockPort controlPort;
        private readonly bool isOnSurface;
        private readonly bool isControllable;
        private readonly double axialDistanceM;

        /// <param name="controlPort">Null when the step input names no docking port of the vessel.</param>
        public FactsDockWorld(DockTarget target, DockPort controlPort, bool isOnSurface, bool isControllable,
            double axialDistanceM)
        {
            this.target = target;
            this.controlPort = controlPort;
            this.isOnSurface = isOnSurface;
            this.isControllable = isControllable;
            this.axialDistanceM = axialDistanceM;
        }

        public bool IsWritten { get; private set; }

        public DockTarget ReadTarget() => target;

        public DockPort ReadControlPort(uint partId, double moduleIndex) => controlPort;

        public bool ReadIsOnSurface() => isOnSurface;

        public bool ReadIsControllable() => isControllable;

        public bool ReadIsPhysicsWarp() => false;

        public DockMotion ReadMotion(DockPort control)
        {
            Vec axis = new Vec(1, 0, 0);
            return new DockMotion(new Pose(axis * axialDistanceM, -axis), Vec.Zero, Vec.Zero, axis, Vec.Zero);
        }

        public DockCraft ReadCraft() => default;

        public void TakeControlFrom(DockPort control) => IsWritten = true;

        public void TurnSasOff() => IsWritten = true;

        public void TurnRcsOn() => IsWritten = true;

        public void WriteThrottle(double throttle) => IsWritten = true;
    }
}
