using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Ascent
{
    /// <summary>
    /// How long a delta-v takes, to center a burn on the apoapsis. From the game's delta-v calculator stages, highest first, with the
    /// rocket equation inside a stage: at the engines' full-throttle flow when they burn together to the end of the stage, else the
    /// stage's burn time shared out by the mass burned. Otherwise from the running engines' acceleration, or with no engine running
    /// from the engines staging lights first.
    /// </summary>
    public static class BurnEstimate
    {
        /// <summary>
        /// The calculator's stages that still describe the vessel: the game computes them for the active vessel only and leaves the
        /// old ones on a vessel that was active before, so another vessel has none.
        /// </summary>
        public static List<StageBurn> CurrentStages(bool activeVessel, List<StageBurn> stages) => activeVessel ? stages : null;

        /// <summary>
        /// Seconds with the usable engines of the highest stage number (the ones staging lights first): the rocket equation from
        /// their vacuum thrust and exhaust velocity and the mass left once that stage is activated. Null when there are none.
        /// </summary>
        public static double? AfterStaging(double dv, int? next, IReadOnlyList<EngineInfo> engines)
        {
            if (!(dv > 0))
                return 0;
            if (!next.HasValue)
                return null;
            int? first = null;
            foreach (EngineInfo e in engines)
            {
                if (StageRule.Usable(e, next.Value) && (!first.HasValue || e.Stage > first.Value))
                    first = e.Stage;
            }
            double thrust = 0;
            double massFlow = 0;
            double mass = 0;
            foreach (EngineInfo e in engines)
            {
                if (e.Stage != first || !StageRule.Usable(e, next.Value) || !(e.ThrustVac > 0 && e.ExhaustVelocityVac > 0))
                    continue;
                thrust += e.ThrustVac;
                massFlow += e.ThrustVac / e.ExhaustVelocityVac;
                mass = e.MassAfterStage;
            }
            if (!(thrust > 0 && mass > 0))
                return null;
            double ve = thrust / massFlow;
            return mass * (1 - Math.Exp(-dv / ve)) / massFlow;
        }

        /// <summary>Seconds, or null when it cannot be estimated (no stage data and no running engine).</summary>
        public static double? Seconds(double dv, IReadOnlyList<StageBurn> stages, double accel)
        {
            if (!(dv > 0))
                return 0;
            double left = dv;
            double time = 0;
            if (stages != null)
            {
                foreach (StageBurn s in stages)
                {
                    bool steady = s.MaxFlow > 0 && s.ExhaustVelocityVac > 0;
                    if (!(s.DvVac > 0 && (steady || s.BurnTime > 0) && s.StartMass > s.EndMass && s.EndMass > 0))
                        continue;
                    double burned = Math.Min(left, s.DvVac);
                    if (steady)
                    {
                        time += s.StartMass * (1 - Math.Exp(-burned / s.ExhaustVelocityVac)) / s.MaxFlow;
                    }
                    else if (left <= s.DvVac)
                    {
                        double ve = s.DvVac / Math.Log(s.StartMass / s.EndMass);
                        double end = s.StartMass * Math.Exp(-left / ve);
                        time += s.BurnTime * (s.StartMass - end) / (s.StartMass - s.EndMass);
                    }
                    else
                    {
                        time += s.BurnTime;
                    }
                    left -= burned;
                    if (!(left > 0))
                        return time;
                }
            }
            if (accel > 0)
                return time + left / accel;
            return time > 0 ? time : (double?)null;
        }
    }
}
