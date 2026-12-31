namespace KspBridge.Mod.Modules.Tower
{
    /// <summary>What a prepared part and its vessel must stay within to be caught, the same for both towers.</summary>
    internal static class TowerLimits
    {
        /// <summary>How far above the catch point the height range reaches.</summary>
        public const double HeightM = 2;

        /// <summary>Horizontal distance of the part from the catch point.</summary>
        public const double OffsetM = 1.7;

        /// <summary>Speed of the vessel over the ground.</summary>
        public const double SurfaceMps = 1.7;

        /// <summary>Angle between the vessel's nose and straight up.</summary>
        public const double TiltDeg = 5;
    }
}
