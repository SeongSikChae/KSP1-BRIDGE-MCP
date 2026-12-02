using KspBridge.Mod.Modules.Flight;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Ascent
{
    /// <summary>What the ascend step does on one frame.</summary>
    internal sealed class AscendCommand
    {
        public double PitchDeg;
        public double HeadingDeg;
        public double Throttle;

        /// <summary>Thrust wanted before the dynamic pressure limit (spec terms).</summary>
        public bool WantThrust;

        public StageReason Stage;
        public bool Done;

        /// <summary>Why the step fails now; null when it does not.</summary>
        public string Failure;
    }

    /// <summary>
    /// The ascend step without the game (spec C3-C5, C7, C10): reached and refill state, phase, throttle from the apoapsis and the
    /// dynamic pressure, the target direction, completion, failures and what it records.
    /// </summary>
    internal sealed class AscendLogic
    {
        public const double KeepShare = 0.99;
        public const double FadeShare = 0.05;
        public const double MinThrottle = 0.05;
        public const double QFadeShare = 0.8;
        public const double NoThrustKn = 0.01;

        private readonly AscendArgs args;
        private readonly ControlLossRule loss = new ControlLossRule();
        private bool reached;
        private bool refilling;
        private AscendCommand last;
        private double apoapsis;
        private double noseError;
        private double q;
        private double? aoa;

        public AscendLogic(AscendArgs args, AscentReading start)
        {
            this.args = args;
            Profile = new TurnProfile(start.Altitude, args.ApoapsisM, start.AtmosphereTop, args.TurnStartM, args.TurnEndM);
        }

        public TurnProfile Profile { get; }

        public double MaxQKpa { get; private set; }

        /// <summary>Largest angle of attack at 1 kPa or more; null when there was none.</summary>
        public double? MaxAoaDeg { get; private set; }

        /// <summary>UT of the earliest frame with <see cref="MaxAoaDeg"/>; null when there was none.</summary>
        public double? MaxAoaUt { get; private set; }

        /// <summary>Sea level altitude (m) of that frame; null when there was none.</summary>
        public double? MaxAoaAltitudeM { get; private set; }

        /// <summary>Dynamic pressure (kPa) of that frame; null when there was none.</summary>
        public double? MaxAoaQKpa { get; private set; }

        /// <summary>The angle of attack limit (°) put on the target direction on that frame; null when it had none.</summary>
        public double? MaxAoaLimitDeg { get; private set; }

        /// <summary>Largest angle of attack minus the limit over the frames with both; 0 or less when never over; null when there was none.</summary>
        public double? MaxAoaExcessDeg { get; private set; }

        /// <summary>UT of the earliest frame with <see cref="MaxAoaExcessDeg"/>; null when there was none.</summary>
        public double? MaxAoaExcessUt { get; private set; }

        /// <summary>Dynamic pressure (kPa) of that frame; null when there was none.</summary>
        public double? MaxAoaExcessQKpa { get; private set; }

        public string Phase => last == null || last.WantThrust ? "climb" : "coast";

        /// <summary>Why the step cannot start (spec C7); null when it can. Controllability is checked by the step.</summary>
        public string StartFailure(AscentReading r)
        {
            string failure = Profile.StartFailure(r.BodyRadius, r.SoiRadius);
            if (failure == null && args.InclinationDeg.HasValue)
                failure = LaunchAzimuth.StartFailure(args.InclinationDeg.Value, r.Latitude);
            return failure;
        }

        public AscendCommand Tick(AscentReading r)
        {
            double target = args.ApoapsisM;
            apoapsis = r.Eccentricity >= 1 ? double.PositiveInfinity : r.ApA;
            q = r.DynamicPressureKpa;

            if (apoapsis >= target)
            {
                reached = true;
                refilling = false;
            }
            else if (reached && apoapsis < KeepShare * target)
            {
                refilling = true;
            }

            AscendCommand c = new AscendCommand { WantThrust = !reached || refilling };
            double apThrottle = c.WantThrust ? Clamp((target - apoapsis) / (FadeShare * target), MinThrottle, 1) : 0;
            double qThrottle = r.AtmosphereTop.HasValue ? Clamp((args.MaxQKpa - q) / ((1 - QFadeShare) * args.MaxQKpa), 0, 1) : 1;
            c.Throttle = Math.Min(apThrottle, qThrottle);

            aoa = r.SurfaceVelocity.Length >= AoaLimit.MinSpeed ? AoaLimit.AngleDeg(r.Nose, r.SurfaceVelocity) : (double?)null;

            Vec direction;
            double? limit;
            double heading = Heading(r);
            if (!c.WantThrust && r.InAtmosphere && r.SurfaceVelocity.Length >= AoaLimit.MinSpeed)
            {
                direction = r.SurfaceVelocity.Normalized();
                limit = null;
            }
            else
            {
                limit = AoaLimit.LimitDeg(args.MaxAoaDeg, q);
                // An angle of attack equal to the limit is not over it.
                if (limit.HasValue && aoa.HasValue && aoa.Value > limit.Value)
                {
                    direction = r.SurfaceVelocity.Normalized();
                }
                else
                {
                    double pitch = Math.Min(90, Profile.Pitch(r.Altitude, apoapsis) + Profile.Sag(reached, apoapsis, r.TimeToAp, r.VerticalSpeed));
                    direction = AoaLimit.Limit(AoaLimit.Direction(pitch, heading, r.Up, r.North, r.East), r.SurfaceVelocity, q, args.MaxAoaDeg);
                }
            }
            AoaLimit.PitchHeading(direction, r.Up, r.North, r.East, heading, out c.PitchDeg, out c.HeadingDeg);

            noseError = AoaLimit.AngleDeg(r.Nose, direction);
            MaxQKpa = Math.Max(MaxQKpa, q);
            if (aoa.HasValue && q >= ControlLossRule.MinQKpa)
            {
                // Only a larger angle moves the frame, so the earliest frame of the largest angle stays.
                if (!MaxAoaDeg.HasValue || aoa.Value > MaxAoaDeg.Value)
                {
                    MaxAoaDeg = aoa.Value;
                    MaxAoaUt = r.UT;
                    MaxAoaAltitudeM = r.Altitude;
                    MaxAoaQKpa = q;
                    MaxAoaLimitDeg = limit;
                }
            }
            if (aoa.HasValue && limit.HasValue)
            {
                double excess = aoa.Value - limit.Value;
                if (!MaxAoaExcessDeg.HasValue || excess > MaxAoaExcessDeg.Value)
                {
                    MaxAoaExcessDeg = excess;
                    MaxAoaExcessUt = r.UT;
                    MaxAoaExcessQKpa = q;
                }
            }

            c.Failure = loss.Update(r.UT, r.InAtmosphere, q, r.Thrust, noseError);
            if (c.Failure == null && StageRule.Exhausted(c.WantThrust, args.AutoStage, r.NextStage, r.Engines))
                c.Failure = "engines exhausted: thrust is wanted but no engine runs and staging cannot light one";
            c.Stage = StageRule.Judge(c.WantThrust, args.AutoStage, r.NextStage, r.Engines);

            c.Done = c.Failure == null && reached && apoapsis >= KeepShare * target
                     && (!r.AtmosphereTop.HasValue || r.Altitude > r.AtmosphereTop.Value) && r.Thrust < NoThrustKn;
            if (c.Done)
            {
                c.Throttle = 0;
                c.Stage = StageReason.None;
            }
            last = c;
            return c;
        }

        /// <summary>step_progress (spec C10); <paramref name="stages"/> is the number of stages activated by the step.</summary>
        public Dictionary<string, object> Progress(int stages) => new Dictionary<string, object>
        {
            ["phase"] = Phase,
            ["target_apoapsis_m"] = args.ApoapsisM,
            ["apoapsis_m"] = double.IsInfinity(apoapsis) ? (double?)null : apoapsis,
            ["pitch_deg"] = last?.PitchDeg,
            ["heading_deg"] = last?.HeadingDeg,
            ["nose_error_deg"] = last == null ? (double?)null : noseError,
            ["throttle"] = last?.Throttle,
            ["q_kpa"] = q,
            ["aoa_deg"] = aoa,
            ["stages"] = stages,
        };

        /// <summary>
        /// ascend_completed data on the completing frame <paramref name="r"/>; <paramref name="stages"/> is the number of stages activated
        /// by the step. max_aoa_deg and the max_aoa_ut to max_aoa_limit_deg fields are null when no frame counted the angle of attack;
        /// the max_aoa_excess_* fields are null when no frame had both the angle of attack and the limit.
        /// </summary>
        public Dictionary<string, object> CompletedData(AscentReading r, int index, int stages) => new Dictionary<string, object>
        {
            ["index"] = index,
            ["apoapsis_m"] = double.IsInfinity(r.ApA) ? (double?)null : r.ApA,
            ["periapsis_m"] = r.PeA,
            ["inclination_deg"] = r.Inclination,
            ["altitude_m"] = r.Altitude,
            ["max_q_kpa"] = MaxQKpa,
            ["max_aoa_deg"] = MaxAoaDeg,
            ["stages"] = stages,
            ["max_aoa_ut"] = MaxAoaUt,
            ["max_aoa_altitude_m"] = MaxAoaAltitudeM,
            ["max_aoa_q_kpa"] = MaxAoaQKpa,
            ["max_aoa_limit_deg"] = MaxAoaLimitDeg,
            ["max_aoa_excess_deg"] = MaxAoaExcessDeg,
            ["max_aoa_excess_ut"] = MaxAoaExcessUt,
            ["max_aoa_excess_q_kpa"] = MaxAoaExcessQKpa,
        };

        private double Heading(AscentReading r)
        {
            if (!args.InclinationDeg.HasValue)
                return args.Heading.Value;
            Vec horizontal = r.OrbitVelocity - r.Up * Vec.Dot(r.OrbitVelocity, r.Up);
            double targetSpeed = Math.Sqrt(r.Gm / (r.BodyRadius + args.ApoapsisM));
            return LaunchAzimuth.Heading(args.InclinationDeg.Value, r.Latitude, args.North, Vec.Dot(horizontal, r.North),
                Vec.Dot(horizontal, r.East), targetSpeed);
        }

        private static double Clamp(double x, double min, double max) => double.IsNaN(x) ? min : x < min ? min : x > max ? max : x;
    }
}
