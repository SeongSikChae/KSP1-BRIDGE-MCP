using KspBridge.Mod.Modules.Flight;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Ascent
{
    /// <summary>One engine module as the staging rule sees it (spec terms).</summary>
    public sealed class EngineInfo
    {
        /// <summary>A running engine: ModuleEngines.isOperational (ignited and not flamed out).</summary>
        public bool Operational;

        /// <summary>A flamed-out engine: ModuleEngines.flameout.</summary>
        public bool FlameOut;

        /// <summary>ModuleEngines.EngineIgnited.</summary>
        public bool Ignited;

        /// <summary>The stage that ignites the engine (Part.inverseStage).</summary>
        public int Stage;

        /// <summary>The highest stage that cuts the engine off the root (<see cref="StageDrops"/>); -1 when it is never dropped.</summary>
        public int Separation;

        /// <summary>Every propellant the delta-v calculator counts reaches the engine (spec terms, D009, D014).</summary>
        public bool Propellant;

        /// <summary>Staging is on for the part (Part.stagingOn).</summary>
        public bool StagingOn;

        /// <summary>Vacuum thrust at full throttle with the thrust limiter (kN), also before ignition.</summary>
        public double ThrustVac;

        /// <summary>Effective exhaust velocity in vacuum (m/s), from the vacuum specific impulse.</summary>
        public double ExhaustVelocityVac;

        /// <summary>
        /// Vessel mass (t) once <see cref="Stage"/> has been activated. Read only for an unignited engine of a vessel that is not
        /// active; 0 otherwise.
        /// </summary>
        public double MassAfterStage;
    }

    /// <summary>One stage of the game's delta-v calculator.</summary>
    public struct StageBurn
    {
        public int Stage;
        public double StartMass;
        public double EndMass;
        public double DvVac;
        public double BurnTime;

        /// <summary>
        /// Summed flow at 100% throttle of the engines burning in the stage (t/s). It is 0 unless only rocket engines burn, all of
        /// them to the end of the stage. When it is 0, the time comes from <see cref="BurnTime"/>.
        /// </summary>
        public double MaxFlow;

        /// <summary>Exhaust velocity in vacuum of those engines together (m/s).</summary>
        public double ExhaustVelocityVac;
    }

    /// <summary>The values of one vessel the ascent rules read on one physics frame. World vectors in one frame.</summary>
    public sealed class AscentReading
    {
        /// <summary>The vessel read is the active one.</summary>
        public bool OnActiveVessel;

        public double UT;
        public double Altitude;

        /// <summary>Atmosphere top (sea level, m); null without an atmosphere.</summary>
        public double? AtmosphereTop;

        public double BodyRadius;
        public double Gm;

        /// <summary>Sphere of influence radius (m); infinity when unbounded.</summary>
        public double SoiRadius = double.PositiveInfinity;

        /// <summary>Apoapsis altitude (m); infinity when the orbit is open.</summary>
        public double ApA;

        public double PeA;
        public double Eccentricity;
        public double SemiMajorAxis;
        public double Inclination;
        public double TimeToAp;
        public double VerticalSpeed;
        public double Latitude;

        /// <summary>Landed, splashed or on the launch pad.</summary>
        public bool OnSurface;

        public Vec Up;
        public Vec North;
        public Vec East;
        public Vec OrbitVelocity;
        public Vec SurfaceVelocity;
        public Vec Nose;

        public double DynamicPressureKpa;

        /// <summary>Sum of the engines' current thrust (kN).</summary>
        public double Thrust;

        public double Mass;

        /// <summary>Sum of the running engines' vacuum thrust at full throttle with the thrust limiter (kN).</summary>
        public double MaxThrustVac;

        /// <summary>get_flight's next stage; null when no stage is left.</summary>
        public int? NextStage;

        /// <summary>The thrust engines; separation motors (ModuleEngines.nonThrustMotor) are not listed.</summary>
        public List<EngineInfo> Engines = new List<EngineInfo>();

        /// <summary>The delta-v calculator's stages, highest first; null when it is not ready or the vessel is not the active one.</summary>
        public List<StageBurn> Stages;

        public bool InAtmosphere => AtmosphereTop.HasValue && Altitude < AtmosphereTop.Value;
    }
}
