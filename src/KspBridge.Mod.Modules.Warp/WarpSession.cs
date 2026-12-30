using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Warp
{
    internal enum WarpProgress
    {
        Running,
        Arrived,
        Failed,
    }

    /// <summary>
    /// One warp step from start to end: keeps the rate where <see cref="WarpRule"/> wants it every physics frame (whoever changed
    /// it, D003), arrives at rate 1 off rails, and goes back to rate 1 when it ends otherwise.
    /// </summary>
    internal sealed class WarpSession
    {
        public const string GameSetting = "game_setting";
        public const string UnknownReason = "unknown";

        /// <summary>A plan runs on another vessel, which rails would put out of the physics too.</summary>
        public const string OtherVesselPlan = "other_vessel_plan";

        /// <summary>Another vessel that has had a plan is flying and burning or inside an atmosphere.</summary>
        public const string OtherVesselFlight = "other_vessel_flight";

        /// <summary>
        /// Physics frames from the start of the step in which rails are not entered (D017). The game judges acceleration by its mean
        /// over 20 frames (decompiled Vessel.accelSmoothingLength), so thrust that began just before the step does not show yet, and
        /// on rails it would be gone unnoticed.
        /// </summary>
        public const int FirstFrames = 25;

        private readonly IWarpGame game;
        private readonly WarpArgs args;
        private readonly List<string> blocked = new List<string>();
        private readonly OrbitCheck check = new OrbitCheck();
        private double startThrottle;
        private double startReal;
        private bool arrived;
        private int frames;
        private readonly WarpApplier applier;
        private readonly Func<bool> blockedByPlan;
        private readonly Func<bool> blockedByFlight;

        /// <param name="blockedByPlan">Whether a plan now rules rails warp out; null for never.</param>
        /// <param name="blockedByFlight">Whether another vessel's flight now rules rails warp out; null for never.</param>
        public WarpSession(IWarpGame game, WarpArgs args, Func<bool> blockedByPlan = null, Func<bool> blockedByFlight = null)
        {
            this.game = game;
            this.args = args;
            this.blockedByPlan = blockedByPlan;
            this.blockedByFlight = blockedByFlight;
            applier = new WarpApplier(game, () => blockedByPlan?.Invoke() == true || blockedByFlight?.Invoke() == true);
        }

        public double TargetUt { get; private set; }

        /// <summary>Why the step failed; null when it did not.</summary>
        public string Failure { get; private set; }

        public double MaxRailsRate { get; private set; } = 1;

        public double MaxPhysicsRate { get; private set; } = 1;

        /// <summary>Every reason rails warp was not possible while the step ran, in the order they came.</summary>
        public IReadOnlyList<string> Blocked => blocked;

        /// <summary>Why rails warp is not possible now; null when it is.</summary>
        public string BlockedNow { get; private set; }

        /// <summary>The orbit check of the step (R01).</summary>
        public OrbitCheck Check => check;

        public double RealSeconds => game.RealTime - startReal;

        public double Remaining(double ut) => Math.Max(0, TargetUt - ut);

        public void Start(double ut)
        {
            startReal = game.RealTime;
            if (!game.HasVessel)
            {
                Failure = NoVessel;
                return;
            }
            startThrottle = game.Throttle;
            check.Begin(game.ReadCheck(ut));
            WarpTarget target = WarpTarget.From(args, ut, game.ReadOrbit, game.ReadNode);
            TargetUt = target.Ut;
            Failure = target.Failure;
        }

        /// <summary>One physics frame.</summary>
        public WarpProgress Tick(double ut)
        {
            if (Failure == null && !game.HasVessel)
                Failure = NoVessel;
            if (Failure != null)
                return WarpProgress.Failed;

            game.CancelAutoWarp();
            WarpReading now = game.Read();
            CheckReading reading = game.ReadCheck(ut);
            check.Observe(reading);
            if (now.Rails)
                MaxRailsRate = Math.Max(MaxRailsRate, now.Rate);
            else
                MaxPhysicsRate = Math.Max(MaxPhysicsRate, now.Rate);

            if (ut >= TargetUt && !now.Warping && !now.OnRails)
            {
                Drop();
                if (game.Throttle != startThrottle)
                    game.SetThrottle(startThrottle);
                arrived = true;
                string changed = check.Complete(reading);
                if (changed != null)
                {
                    Failure = changed;
                    return WarpProgress.Failed;
                }
                return WarpProgress.Arrived;
            }
            frames++;
            Steer(now, ut);
            return WarpProgress.Running;
        }

        /// <summary>The step ended; returns the rate that was released when it was above 1.</summary>
        public double? Stop()
        {
            Drop();
            if (arrived || !game.Available)
                return null;
            game.CancelAutoWarp();
            WarpReading now = game.Read();
            if (!now.Warping)
                return null;
            game.SetRate(0, instant: true);
            return now.Rate > 1 ? now.Rate : (double?)null;
        }

        private static string NoVessel => "there is no active vessel";

        private void Steer(WarpReading now, double ut)
        {
            double remaining = TargetUt - ut;
            int wanted = WarpRule.RailsWanted(remaining, game.SoiSeconds(ut), game.RailsRates, args.MaxRate);
            int limit = wanted;
            string reason = null;
            // Before the rails in effect are kept: a plan that has started running takes them away.
            if (blockedByPlan != null && blockedByPlan())
            {
                limit = 0;
                reason = OtherVesselPlan;
            }
            else if (blockedByFlight != null && blockedByFlight())
            {
                limit = 0;
                reason = OtherVesselFlight;
            }
            else if (!game.RailsAllowed)
            {
                limit = 0;
                reason = GameSetting;
            }
            else if (!(now.Rails && now.Index > 0 && now.Index >= wanted))
            {
                // Asked also when no rate is wanted: near the target a vessel in the air is still blocked, not merely slow.
                limit = game.RailsLimit(Math.Max(1, wanted), out reason);
                reason = limit > 0 ? null : reason ?? UnknownReason;
            }

            BlockedNow = reason;
            if (reason != null && !blocked.Contains(reason))
                blocked.Add(reason);

            bool rails = reason == null;
            bool waits = frames <= FirstFrames && !now.OnRails;
            int index = rails
                ? waits ? 0 : Math.Min(wanted, limit)
                : game.PhysicsAllowed ? WarpRule.PhysicsWanted(remaining, game.PhysicsRates, args.PhysicsRate) : 0;
            WarpCommand command = WarpRule.Decide(now, rails, index, rails ? game.RailsRates : game.PhysicsRates);
            // A rate waiting for the LateUpdate is kept only while the rule still wants one raised from 0 (D01_08); anything else,
            // no command included, drops it and is followed in this physics frame.
            if (!(command.Change && command.AtLateUpdate))
                Drop();
            applier.Apply(command, now);
        }

        private void Drop() => applier.Drop();
    }
}
