using KspBridge.Mod.Core;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;

namespace KspBridge.Mod.Modules.Docking
{
    /// <summary>Checked input of the step approach (C03-I1). A JSON null is an input not given; bad input is bad_request.</summary>
    internal sealed class ApproachArgs
    {
        public const double DefaultDistanceM = 50;
        public const double DefaultMaxSpeedMps = 5;

        private const string DistanceKey = "distance_m";
        private const string MaxSpeedKey = "max_speed_mps";

        private static readonly string[] Keys = { DistanceKey, MaxSpeedKey };

        private ApproachArgs(double distanceM, double maxSpeedMps)
        {
            DistanceM = distanceM;
            MaxSpeedMps = maxSpeedMps;
        }

        /// <summary>The stopping distance the arrival point and the arrival condition use.</summary>
        public double DistanceM { get; }

        public double MaxSpeedMps { get; }

        public static ApproachArgs Read(Dictionary<string, object> parameters)
        {
            parameters = parameters ?? new Dictionary<string, object>();
            string unknown = parameters.Keys.FirstOrDefault(k => !Keys.Contains(k));
            if (unknown != null)
                throw BridgeException.BadRequest("unknown parameter '" + unknown + "' (" + string.Join(", ", Keys) + ")");
            return new ApproachArgs(Positive(parameters, DistanceKey, DefaultDistanceM),
                Positive(parameters, MaxSpeedKey, DefaultMaxSpeedMps));
        }

        private static double Positive(Dictionary<string, object> parameters, string key, double fallback)
        {
            double value = parameters.Num(key) ?? fallback;
            if (!(value > 0) || double.IsInfinity(value))
            {
                throw BridgeException.BadRequest(
                    "'" + key + "' must be a finite number > 0 (got " + value.ToString(CultureInfo.InvariantCulture) + ")");
            }
            return value;
        }
    }
}
