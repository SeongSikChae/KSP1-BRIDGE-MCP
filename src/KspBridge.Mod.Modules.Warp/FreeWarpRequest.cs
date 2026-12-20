using KspBridge.Mod.Core;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Warp
{
    /// <summary>The input of set_time_warp: the requested rate and the mode. A JSON null counts as an input not given.</summary>
    internal sealed class FreeWarpRequest
    {
        public const string RailsName = "rails";
        public const string PhysicsName = "physics";

        private FreeWarpRequest(double rate, bool rails)
        {
            Rate = rate;
            Rails = rails;
        }

        /// <summary>The requested rate, finite and at least 1.</summary>
        public double Rate { get; }

        /// <summary>Rails (otherwise physics); rails when the mode was not given.</summary>
        public bool Rails { get; }

        public static FreeWarpRequest Read(Dictionary<string, object> args)
        {
            double rate = args.Num("rate", required: true).Value;
            if (double.IsNaN(rate) || double.IsInfinity(rate) || rate < 1)
                throw BridgeException.BadRequest("'rate' must be a finite number of at least 1");

            string mode = args.Str("mode");
            if (mode == null || mode == RailsName)
                return new FreeWarpRequest(rate, true);
            if (mode == PhysicsName)
                return new FreeWarpRequest(rate, false);
            throw BridgeException.BadRequest("'mode' must be \"" + RailsName + "\" or \"" + PhysicsName + "\"");
        }
    }
}
