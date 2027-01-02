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
                    countedFlow += info.engine.EngineIgnited && propellant.amountPerSecondCurrentThrottle > 0
                        ? propellant.amountPerSecondCurrentThrottle
                        : propellant.amountPerSecondSetThrottle;
                    fullFlow += propellant.amountPerSecondSetThrottle;
                }
            }
            return countedFlow == 0 || fullFlow == 0 ? stage.stageBurnTime : stage.stageBurnTime * countedFlow / fullFlow;
        }

        /// <summary>The stage's thrust-to-weight ratio where the vessel is, with its engines at 100% throttle.</summary>
        public static double Twr(DeltaVStageInfo stage)
        {
            double thrustHere = 0;
            double thrustVac = 0;
            foreach (DeltaVEngineInfo info in stage.enginesActiveInStage)
            {
                ModuleEngines engine = info.engine;
                if (engine == null || engine.part == null)
                    continue;
                float engineThrustVac = engine.MaxThrustOutputVac(true);
                float pressureAtm = (float)engine.part.staticPressureAtm;
                thrustHere += pressureAtm > 0
                    ? engine.MaxThrustOutputAtm(false, true, pressureAtm, engine.part.vessel.atmosphericTemperature,
                        engine.part.vessel.atmDensity)
                    : engineThrustVac;
                thrustVac += engineThrustVac;
            }
            // TWRVac is the vacuum thrust over the weight the calculator uses, so only the thrust is replaced.
            return thrustVac == 0 ? stage.TWRActual : stage.TWRVac * thrustHere / thrustVac;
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
