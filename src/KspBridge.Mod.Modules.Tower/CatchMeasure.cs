namespace KspBridge.Mod.Modules.Tower
{
    /// <summary>A prepared part and its vessel as one tower sees them on one physics frame.</summary>
    internal readonly struct CatchMeasure
    {
        public CatchMeasure(double heightM, double offsetM, double surfaceMps, double tiltDeg)
        {
            HeightM = heightM;
            OffsetM = offsetM;
            SurfaceMps = surfaceMps;
            TiltDeg = tiltDeg;
        }

        /// <summary>Altitude of the part above the catch point; negative below it.</summary>
        public double HeightM { get; }

        /// <summary>Horizontal distance of the part from the catch point.</summary>
        public double OffsetM { get; }

        /// <summary>Speed of the vessel over the ground.</summary>
        public double SurfaceMps { get; }

        /// <summary>Angle between the vessel's nose and straight up.</summary>
        public double TiltDeg { get; }
    }
}
