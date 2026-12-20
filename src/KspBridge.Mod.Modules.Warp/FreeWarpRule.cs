using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Warp
{
    /// <summary>
    /// What set_time_warp does with the game's warp, free of the game. It is the rule the warp step follows
    /// (<see cref="WarpRule.Decide"/>) without waiting for the game to finish changing the rate, and the rate is decided once
    /// for the call.
    /// </summary>
    internal static class FreeWarpRule
    {
        /// <summary>Index of the highest rate not above <paramref name="rate"/>; 0 (rate 1) when there is none.</summary>
        public static int TopIndex(double rate, IReadOnlyList<float> rates)
        {
            for (int i = rates.Count - 1; i > 0; i--)
            {
                if (rates[i] <= rate)
                    return i;
            }
            return 0;
        }

        /// <summary>The game is warping in the other mode: it goes to rate 1 at once before anything else is done.</summary>
        public static bool LowersFirst(bool rails, WarpReading now) => now.Rails != rails && now.Warping;

        /// <summary>The game's warp right after it went to rate 1 at once, still in its mode.</summary>
        public static WarpReading AfterLowering(WarpReading now) => new WarpReading
        {
            Rails = now.Rails,
            Index = 0,
            Rate = 1,
            Settled = true,
            OnRails = now.OnRails,
        };

        /// <summary>The highest physics rate index the game's settings allow.</summary>
        public static int PhysicsLimit(bool allowed, IReadOnlyList<float> rates) => allowed ? rates.Count - 1 : 0;

        /// <summary>The index set: the highest not above the request and not above the limit.</summary>
        public static int Chosen(int top, int limit) => Math.Min(top, limit);

        /// <param name="now">The game's warp after any lowering to rate 1.</param>
        /// <param name="rails">Whether the requested mode is rails.</param>
        /// <param name="index">The index to set (0 for rate 1).</param>
        public static WarpCommand Decide(WarpReading now, bool rails, int index, IReadOnlyList<float> rates)
            => WarpRule.Decide(now, rails, index, rates, waitsForSettled: false);

        /// <summary>The name of the mode set for the response: none at rate 1.</summary>
        public static string ModeName(bool rails, int index)
            => index == 0 ? "none" : rails ? FreeWarpRequest.RailsName : FreeWarpRequest.PhysicsName;
    }
}
