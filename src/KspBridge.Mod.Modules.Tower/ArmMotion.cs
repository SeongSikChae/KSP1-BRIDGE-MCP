using System;

namespace KspBridge.Mod.Modules.Tower
{
    /// <summary>Where an arm is after one closing step, and whether it has reached the vessel.</summary>
    internal readonly struct ArmStep
    {
        public ArmStep(double faceM, bool isTouching)
        {
            FaceM = faceM;
            IsTouching = isTouching;
        }

        public double FaceM { get; }
        public bool IsTouching { get; }
    }

    /// <summary>
    /// How the arms move (pure). An arm is placed by its face: the distance of its inner face from the middle of the tower on
    /// the arm's own side, negative once the face is past the middle.
    /// </summary>
    internal static class ArmMotion
    {
        public const double OpenFaceM = 5.5;

        /// <summary>The furthest an arm closes.</summary>
        public const double InnerEndFaceM = -3;

        private const double FastMps = 10;
        private const double SlowMps = 2;
        private const double SlowGapM = 0.5;
        private const double OpenMps = 3;

        /// <summary>
        /// A gap this much over one step counts as reached: the vessel moves too, and an overlapping collider is not seen by the
        /// sweep that measures the gap.
        /// </summary>
        private const double TouchMarginM = 0.05;

        /// <summary>How far an arm goes into the gap it closes, so that it really touches.</summary>
        private const double PressM = 0.005;

        /// <summary>
        /// One physics frame of closing. <paramref name="gapM"/> is how far the face can go before it meets the vessel, null
        /// when nothing is in the way.
        /// </summary>
        public static ArmStep Close(double faceM, double? gapM, double stepS)
        {
            double step = (gapM < SlowGapM ? SlowMps : FastMps) * stepS;
            double travel = faceM - InnerEndFaceM;
            if (gapM <= step + TouchMarginM && gapM <= travel)
                return new ArmStep(faceM - Math.Min(gapM.Value + PressM, travel), true);
            return new ArmStep(faceM - Math.Min(step, travel), false);
        }

        /// <summary>The face after one physics frame of opening.</summary>
        public static double Open(double faceM, double stepS) => Math.Min(faceM + OpenMps * stepS, OpenFaceM);
    }
}
