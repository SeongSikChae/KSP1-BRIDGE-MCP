using KspBridge.Mod.Modules.Control;
using KspBridge.Mod.Modules.Flight;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Ascent
{
    /// <summary>Reads <see cref="AscentReading"/> from a loaded vessel (KSP side).</summary>
    public static class AscentReader
    {
        public static AscentReading Read(Vessel v)
        {
            CelestialBody body = v.mainBody;
            Orbit orbit = v.orbit;
            VesselAttitude attitude = VesselReader.Read(v);
            bool active = v == FlightGlobals.ActiveVessel;
            AscentReading r = new AscentReading
            {
                OnActiveVessel = active,
                UT = Planetarium.GetUniversalTime(),
                Altitude = v.altitude,
                AtmosphereTop = body.atmosphere ? body.atmosphereDepth : (double?)null,
                BodyRadius = body.Radius,
                Gm = body.gravParameter,
                SoiRadius = body.sphereOfInfluence,
                Eccentricity = orbit.eccentricity,
                ApA = orbit.eccentricity >= 1 ? double.PositiveInfinity : orbit.ApA,
                PeA = orbit.PeA,
                SemiMajorAxis = orbit.semiMajorAxis,
                Inclination = orbit.inclination,
                TimeToAp = orbit.timeToAp,
                VerticalSpeed = v.verticalSpeed,
                Latitude = v.latitude,
                OnSurface = v.LandedOrSplashed || v.situation == Vessel.Situations.PRELAUNCH,
                Up = attitude.Frame.Up,
                North = attitude.Frame.North,
                East = attitude.Frame.East,
                OrbitVelocity = attitude.Frame.OrbitVelocity,
                SurfaceVelocity = attitude.Frame.SurfaceVelocity,
                Nose = attitude.Nose,
                DynamicPressureKpa = v.dynamicPressurekPa,
                Mass = v.GetTotalMass(),
                NextStage = StageActivator.NextStage(v),
                Stages = BurnEstimate.CurrentStages(active, Stages(v)),
            };
            ReadEngines(v, r);
            return r;
        }

        private static void ReadEngines(Vessel v, AscentReading r)
        {
            List<int> ignored = DeltaVGlobals.PropellantsToIgnore;
            List<Part> parts = v.parts;
            for (int i = 0; i < parts.Count; i++)
            {
                Part part = parts[i];
                if (part == null)
                    continue;
                PartModuleList modules = part.Modules;
                for (int j = 0; j < modules.Count; j++)
                {
                    if (!(modules[j] is ModuleEngines engine))
                        continue;
                    r.Thrust += engine.finalThrust;
                    double thrustVac = engine.MaxThrustOutputVac(true);
                    if (engine.isOperational)
                        r.MaxThrustVac += thrustVac;
                    r.Engines.Add(new EngineInfo
                    {
                        Operational = engine.isOperational,
                        FlameOut = engine.flameout,
                        Ignited = engine.EngineIgnited,
                        Stage = part.inverseStage,
                        Separation = part.separationIndex,
                        StagingOn = part.stagingOn,
                        Propellant = PropellantReaches(part, engine, ignored),
                        ThrustVac = thrustVac,
                        ExhaustVelocityVac = engine.getExhaustVelocity(engine.atmosphereCurve.Evaluate(0f)),
                        MassAfterStage = r.OnActiveVessel || engine.EngineIgnited ? 0 : MassAfterStage(parts, part.inverseStage),
                    });
                }
            }
        }

        /// <summary>Mass (t) of the parts left once <paramref name="stage"/> and the stages before it have dropped theirs.</summary>
        private static double MassAfterStage(List<Part> parts, int stage)
        {
            double mass = 0;
            for (int i = 0; i < parts.Count; i++)
            {
                Part part = parts[i];
                if (part != null && part.separationIndex < stage)
                    mass += part.mass + part.GetResourceMass();
            }
            return mass;
        }

        /// <summary>Every propellant the delta-v calculator counts reaches the engine with the game's own flow rule (D009, D014).</summary>
        private static bool PropellantReaches(Part part, ModuleEngines engine, List<int> ignored)
        {
            List<Propellant> propellants = engine.propellants;
            if (propellants == null || propellants.Count == 0)
                return false;
            bool counted = false;
            for (int i = 0; i < propellants.Count; i++)
            {
                Propellant p = propellants[i];
                if (ignored != null && ignored.Contains(p.id))
                    continue;
                counted = true;
                part.GetConnectedResourceTotals(p.id, p.GetFlowMode(), out double amount, out double _);
                if (!(amount > 0))
                    return false;
            }
            return counted;
        }

        /// <summary>The delta-v calculator's stages, highest first; null while it is not ready.</summary>
        private static List<StageBurn> Stages(Vessel v)
        {
            VesselDeltaV dv = v.VesselDeltaV;
            if (dv == null || !dv.IsReady || dv.OperatingStageInfo == null)
                return null;
            List<StageBurn> stages = new List<StageBurn>();
            foreach (DeltaVStageInfo s in dv.OperatingStageInfo)
            {
                if (s == null)
                    continue;
                double maxFlow = FullThrottle.SteadyMaxFlow(s, out double exhaustVelocityVac);
                stages.Add(new StageBurn
                {
                    Stage = s.stage,
                    StartMass = s.startMass,
                    EndMass = s.endMass,
                    DvVac = s.deltaVinVac,
                    BurnTime = FullThrottle.BurnTime(s),
                    MaxFlow = maxFlow,
                    ExhaustVelocityVac = exhaustVelocityVac,
                });
            }
            stages.Sort((a, b) => b.Stage.CompareTo(a.Stage));
            return stages;
        }
    }
}
