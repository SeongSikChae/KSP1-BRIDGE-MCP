using KspBridge.Mod.Core;
using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;

namespace KspBridge.Mod.Modules.Docking
{
    /// <summary>Checked input of the step dock (C03-I2). A JSON null is an input not given; bad input is bad_request.</summary>
    internal sealed class DockArgs
    {
        public const double DefaultMaxSpeedMps = 1;
        public const double DefaultFinalSpeedMps = 0.2;

        private const string PartIdKey = "part_id";
        private const string ModuleIndexKey = "module_index";
        private const string MaxSpeedKey = "max_speed_mps";
        private const string FinalSpeedKey = "final_speed_mps";

        private static readonly string[] Keys = { PartIdKey, ModuleIndexKey, MaxSpeedKey, FinalSpeedKey };

        private DockArgs(uint partId, double moduleIndex, double maxSpeedMps, double finalSpeedMps)
        {
            PartId = partId;
            ModuleIndex = moduleIndex;
            MaxSpeedMps = maxSpeedMps;
            FinalSpeedMps = finalSpeedMps;
        }

        /// <summary>The part of the active vessel that has the control port.</summary>
        public uint PartId { get; }

        /// <summary>A whole number that is not negative; it may be larger than any module number a part has.</summary>
        public double ModuleIndex { get; }

        public double MaxSpeedMps { get; }

        /// <summary>The limit of the closing speed on the last stretch; at most <see cref="MaxSpeedMps"/>.</summary>
        public double FinalSpeedMps { get; }

        public static DockArgs Read(Dictionary<string, object> parameters)
        {
            parameters = parameters ?? new Dictionary<string, object>();
            string unknown = parameters.Keys.FirstOrDefault(k => !Keys.Contains(k));
            if (unknown != null)
                throw BridgeException.BadRequest("unknown parameter '" + unknown + "' (" + string.Join(", ", Keys) + ")");

            double partId = WholeNumber(parameters, PartIdKey);
            if (partId > uint.MaxValue)
                throw BridgeException.BadRequest("'" + PartIdKey + "' must be an integer from 0 to " + uint.MaxValue);
            double moduleIndex = WholeNumber(parameters, ModuleIndexKey);
            double maxSpeed = Positive(parameters, MaxSpeedKey, DefaultMaxSpeedMps);
            double finalSpeed = Positive(parameters, FinalSpeedKey, DefaultFinalSpeedMps);
            if (finalSpeed > maxSpeed)
            {
                throw BridgeException.BadRequest("'" + FinalSpeedKey + "' (" + Text(finalSpeed) + ") must be at most '"
                    + MaxSpeedKey + "' (" + Text(maxSpeed) + ")");
            }
            return new DockArgs((uint)partId, moduleIndex, maxSpeed, finalSpeed);
        }

        private static double WholeNumber(Dictionary<string, object> parameters, string key)
        {
            double value = parameters.Num(key, required: true).Value;
            if (!(value >= 0 && value == Math.Floor(value)))
                throw BridgeException.BadRequest("'" + key + "' must be an integer >= 0 (got " + Text(value) + ")");
            return value;
        }

        private static double Positive(Dictionary<string, object> parameters, string key, double fallback)
        {
            double value = parameters.Num(key) ?? fallback;
            if (!(value > 0) || double.IsInfinity(value))
                throw BridgeException.BadRequest("'" + key + "' must be a finite number > 0 (got " + Text(value) + ")");
            return value;
        }

        private static string Text(double value) => value.ToString(CultureInfo.InvariantCulture);
    }
}
