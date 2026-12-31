using System;

namespace KspBridge.Mod.Modules.Tower
{
    /// <summary>The game as the tower module reads and changes it.</summary>
    internal interface ITowerWorld
    {
        /// <summary>Builds the tower of <paramref name="site"/> with its arms open; leaves nothing behind when it throws.</summary>
        ITowerStructure Build(TowerSite site);

        /// <summary>The number of the vessel the part belongs to now; false when no loaded vessel has the part.</summary>
        bool TryGetVesselId(uint partId, out uint vesselId);

        /// <summary>The name now of the vessel with that number, loaded or not; null when there is none.</summary>
        string VesselName(uint vesselId);
    }

    /// <summary>One of the two arms of a tower.</summary>
    internal enum ArmSide
    {
        Left,
        Right,
    }

    /// <summary>A tower standing in the game.</summary>
    internal interface ITowerStructure
    {
        /// <summary>Altitude of the ground of the site above sea level.</summary>
        double GroundAltitudeM { get; }

        /// <summary>Altitude of the catch point above sea level.</summary>
        double CatchAltitudeM { get; }

        /// <summary>The part and its vessel as this tower sees them; false when no loaded vessel has the part.</summary>
        bool TryMeasure(uint partId, out CatchMeasure measure);

        /// <summary>Moves an arm so that its inner face is at <paramref name="faceM"/> (see <see cref="ArmMotion"/>).</summary>
        void PlaceArm(ArmSide side, double faceM);

        /// <summary>How far the arm can close before it meets the vessel of the part; null when nothing is in the way.</summary>
        double? ArmGap(ArmSide side, uint partId);

        /// <summary>Joins the part to the tower until the result is disposed; null when the part cannot be joined.</summary>
        IDisposable Join(uint partId);

        /// <summary>Removes everything the tower put into the game.</summary>
        void Destroy();
    }
}
