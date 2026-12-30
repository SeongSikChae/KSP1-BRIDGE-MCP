using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Control;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Warp
{
    /// <summary>set_time_warp: the game's time warp set outside a plan, in one fixed order that refuses before it changes anything.</summary>
    internal sealed class FreeWarpService
    {
        private readonly FreeControlEntry entry;
        private readonly IWarpGame game;
        private readonly Action<Vessel> useVessel;
        private readonly TranslationStatus translation;
        private readonly Func<double> clock;
        private readonly WarpApplier applier;
        private readonly Func<bool> blockedByFlight;

        /// <param name="blockedByFlight">Whether another vessel's flight rules rails warp out now; null for never.</param>
        public FreeWarpService(FreeControlEntry entry, IWarpGame game, Action<Vessel> useVessel, TranslationStatus translation,
            Func<double> clock, Func<bool> blockedByFlight = null)
        {
            this.blockedByFlight = blockedByFlight;
            this.entry = entry;
            this.game = game;
            this.useVessel = useVessel;
            this.translation = translation;
            this.clock = clock;
            // Only a rails rate waits for the LateUpdate.
            applier = new WarpApplier(game, blockedByFlight);
        }

        public Dictionary<string, object> Set(Dictionary<string, object> args)
        {
            Vessel vessel = entry.Enter();
            FreeWarpRequest request = FreeWarpRequest.Read(args);
            if (request.Rate > 1 && request.Rails && translation.IsActive(clock()))
                throw BridgeException.BadRequest("an RCS translation is running: rails warp would end it by taking the vessel off the controls, so rails warp above 1 is refused until it stops");

            useVessel(vessel);
            IReadOnlyList<float> rates = request.Rails ? game.RailsRates : game.PhysicsRates;
            int top = FreeWarpRule.TopIndex(request.Rate, rates);
            WarpReading now = game.Read();

            int index;
            if (top == 0)
            {
                applier.Drop();
                game.CancelAutoWarp();
                index = 0;
                applier.Apply(FreeWarpRule.Decide(now, request.Rails, 0, rates), now);
            }
            else
            {
                bool lowered = FreeWarpRule.LowersFirst(request.Rails, now);
                if (lowered)
                    game.SetRate(0, instant: true);
                index = FreeWarpRule.Chosen(top, Limit(request.Rails, top, rates));
                game.CancelAutoWarp();
                WarpReading seen = lowered ? FreeWarpRule.AfterLowering(now) : now;
                WarpCommand command = FreeWarpRule.Decide(seen, request.Rails, index, rates);
                // A rate waiting for the LateUpdate is kept only while this call raises a rails rate from 0 too; anything else drops it.
                if (!(command.Change && command.AtLateUpdate))
                    applier.Drop();
                applier.Apply(command, seen);
            }

            return new Dictionary<string, object>
            {
                ["rate"] = (double)rates[index],
                ["mode"] = FreeWarpRule.ModeName(request.Rails, index),
                ["requested_rate"] = request.Rate,
            };
        }

        /// <summary>Forgets a rate waiting for the LateUpdate: a plan starts, the scene or the active vessel changes, or the logic stops.</summary>
        public void DropPending() => applier.Drop();

        private int Limit(bool rails, int top, IReadOnlyList<float> rates)
        {
            if (!rails)
                return FreeWarpRule.PhysicsLimit(game.PhysicsAllowed, rates);
            if (blockedByFlight != null && blockedByFlight())
                return 0;
            return game.RailsAllowed ? game.RailsLimit(top, out _) : 0;
        }
    }
}
