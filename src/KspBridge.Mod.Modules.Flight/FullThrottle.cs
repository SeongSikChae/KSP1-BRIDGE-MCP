using System;

namespace KspBridge.Mod.Modules.Flight
{
    /// <summary>
    /// The stage values of the game's delta-v calculator at 100% main throttle, with the engines' thrust limiters as set
    /// (KSP side). The calculator counts an engine that is running at the throttle it has.
    /// </summary>
    public static class FullThrottle
    {
        /// <summary>
        /// The stage's burn time at 100% throttle, in seconds: the game's burn time scaled by the ratio of the flow it was
        /// counted with to the flow at 100% throttle.
        /// </summary>
        public static double BurnTime(DeltaVStageInfo stage)
        {
            if (IsCountedAtFullFlow(stage))
                return stage.stageBurnTime;

            // The calculator ends the stage when the engines dropped next run dry; when none is dropped, that is all of them.
            int nextDecoupleStage = int.MinValue;
            foreach (DeltaVEngineInfo info in stage.enginesActiveInStage)
                nextDecoupleStage = Math.Max(nextDecoupleStage, info.partInfo.decoupleStage);

            double countedFlow = 0;
            double fullFlow = 0;
            foreach (DeltaVEngineInfo info in stage.enginesActiveInStage)
            {
                if (info.partInfo.decoupleStage != nextDecoupleStage
                    || !info.stageBurnTotals.TryGetValue(stage.stage, out DeltaVEngineBurnTotals totals)
                    || totals.propellantInfo == null)
                    continue;
                // The flows stored for a stage are the ones its burn time was counted with, also for a later stage.
                foreach (DeltaVPropellantInfo propellant in totals.propellantInfo)
                {
                    countedFlow += RunningFlow(info, propellant);
                    fullFlow += propellant.amountPerSecondSetThrottle;
                }
            }
            return countedFlow == 0 || fullFlow == 0 ? stage.stageBurnTime : stage.stageBurnTime * countedFlow / fullFlow;
        }

        /// <summary>
        /// Whether the calculator counted a stage with slowly responding engines (jets) at full flow. It does so at zero throttle,
        /// but such an engine still draws propellant while it spools down, so its flow does not tell. The mass the stage burns does:
        /// it is the burn time times the flow that was counted.
        /// </summary>
        private static bool IsCountedAtFullFlow(DeltaVStageInfo stage)
        {
            bool respondsSlowly = false;
            double runningMassFlow = 0;
            double fullMassFlow = 0;
            foreach (DeltaVEngineInfo info in stage.enginesActiveInStage)
            {
                if (!info.stageBurnTotals.TryGetValue(stage.stage, out DeltaVEngineBurnTotals totals) || totals.propellantInfo == null)
                    continue;
                respondsSlowly |= info.engine.useEngineResponseTime && !info.engine.throttleLocked;
                foreach (DeltaVPropellantInfo propellant in totals.propellantInfo)
                {
                    if (DeltaVGlobals.PropellantsToIgnore.Contains(propellant.propellant.id))
                        continue;
                    double density = propellant.propellant.getPartResourceDefinition().density;
                    runningMassFlow += density * RunningFlow(info, propellant);
                    fullMassFlow += density * propellant.amountPerSecondSetThrottle;
                }
            }
            double countedMassFlow = (stage.startMass - stage.endMass) / stage.stageBurnTime;
            return respondsSlowly && runningMassFlow > 0 && fullMassFlow > 0 && countedMassFlow > 0
                && Math.Abs(Math.Log(countedMassFlow / fullMassFlow)) < Math.Abs(Math.Log(countedMassFlow / runningMassFlow));
        }

        /// <summary>The flow the calculator counts for an engine while the main throttle is above 0.</summary>
        private static double RunningFlow(DeltaVEngineInfo info, DeltaVPropellantInfo propellant)
        {
            return info.engine.EngineIgnited && propellant.amountPerSecondCurrentThrottle > 0
                ? propellant.amountPerSecondCurrentThrottle
                : propellant.amountPerSecondSetThrottle;
        }

        /// <summary>
        /// The stage's thrust-to-weight ratio where the vessel is, with its engines at 100% throttle: their thrust in the air
        /// around them over the stage's start weight on the surface of the body.
        /// </summary>
        public static double Twr(DeltaVStageInfo stage, CelestialBody body)
        {
            double thrust = 0;
            foreach (DeltaVEngineInfo info in stage.enginesActiveInStage)
            {
                ModuleEngines engine = info.engine;
                if (engine == null || engine.part == null)
                    continue;
                float pressureAtm = (float)engine.part.staticPressureAtm;
                // In air this follows the air density and the Mach number too, which set the flow of a jet engine.
                thrust += pressureAtm > 0
                    ? engine.MaxThrustOutputAtm(false, true, pressureAtm, engine.part.vessel.atmosphericTemperature,
                        engine.part.vessel.atmDensity)
                    : engine.MaxThrustOutputVac(true);
            }
            double weight = stage.startMass * PhysicsGlobals.GravitationalAcceleration * body.GeeASL;
            return weight > 0 ? thrust / weight : 0;
        }

        /// <summary>
        /// The summed flow at 100% throttle of the engines burning in the stage (t/s), and their summed vacuum thrust over that flow
        /// as their exhaust velocity (m/s). Both are 0 unless only rocket engines burn, all of them to the end of the stage.
        /// </summary>
        public static double SteadyMaxFlow(DeltaVStageInfo stage, out double exhaustVelocityVac)
        {
            exhaustVelocityVac = 0;
            foreach (DeltaVEngineInfo info in stage.enginesActiveInStage)
            {
                if (info.requiresAir)
                    return 0;
            }
            foreach (DeltaVCalc calc in stage.deltaVCalcs)
            {
                // Engines sharing a tank can leave an entry that burns no mass and lists only some of them.
                if (calc.startMass > calc.endMass && calc.activeEngines.Count != stage.enginesActiveInStage.Count)
                    return 0;
            }

            double thrust = 0;
            double flow = 0;
            foreach (DeltaVEngineInfo info in stage.enginesActiveInStage)
            {
                ModuleEngines engine = info.engine;
                if (engine == null)
                    continue;
                double engineThrust = engine.MaxThrustOutputVac(true);
                double engineExhaustVelocity = engine.getExhaustVelocity(engine.atmosphereCurve.Evaluate(0f));
                if (!(engineThrust > 0 && engineExhaustVelocity > 0))
                    continue;
                thrust += engineThrust;
                flow += engineThrust / engineExhaustVelocity;
            }
            if (flow == 0)
                return 0;
            exhaustVelocityVac = thrust / flow;
            return flow;
        }
    }
}
