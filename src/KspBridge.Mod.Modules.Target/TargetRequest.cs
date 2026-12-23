using KspBridge.Mod.Core;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Target
{
    /// <summary>What a set_target call names: a vessel, a docking port module or a celestial body (C01-I2).</summary>
    internal abstract class TargetRequest
    {
        private const string VesselIdKey = "vessel_id";
        private const string PartIdKey = "part_id";
        private const string ModuleIndexKey = "module_index";
        private const string BodyKey = "body";

        private static readonly string[] Keys = { VesselIdKey, PartIdKey, ModuleIndexKey, BodyKey };

        private TargetRequest()
        {
        }

        public sealed class ForVessel : TargetRequest
        {
            public ForVessel(uint vesselId) => VesselId = vesselId;

            public uint VesselId { get; }
        }

        public sealed class ForPort : TargetRequest
        {
            public ForPort(uint partId, double moduleIndex)
            {
                PartId = partId;
                ModuleIndex = moduleIndex;
            }

            public uint PartId { get; }

            /// <summary>A whole number that is not negative; it may be larger than any module number a part has.</summary>
            public double ModuleIndex { get; }
        }

        public sealed class ForBody : TargetRequest
        {
            public ForBody(string name) => Name = name;

            public string Name { get; }
        }

        /// <summary>The request of the call's arguments (a JSON null is an argument that was not given), otherwise bad_request.</summary>
        public static TargetRequest Read(Dictionary<string, object> args)
        {
            args = args ?? new Dictionary<string, object>();
            string unknown = args.Keys.FirstOrDefault(key => !Keys.Contains(key));
            if (unknown != null)
                throw BridgeException.BadRequest("unknown parameter '" + unknown + "' (" + string.Join(", ", Keys) + ")");

            uint? vesselId = Id(args, VesselIdKey);
            uint? partId = Id(args, PartIdKey);
            double? moduleIndex = WholeNumber(args, ModuleIndexKey);
            string body = args.Str(BodyKey);

            bool namesVessel = vesselId.HasValue;
            bool namesPort = partId.HasValue || moduleIndex.HasValue;
            bool namesBody = body != null;
            if ((namesVessel ? 1 : 0) + (namesPort ? 1 : 0) + (namesBody ? 1 : 0) != 1 || partId.HasValue != moduleIndex.HasValue)
                throw BridgeException.BadRequest("give exactly one of: 'vessel_id'; 'part_id' together with 'module_index'; 'body'");

            if (namesVessel)
                return new ForVessel(vesselId.Value);
            if (namesPort)
                return new ForPort(partId.Value, moduleIndex.Value);
            return new ForBody(body);
        }

        private static uint? Id(Dictionary<string, object> args, string key)
        {
            double? value = WholeNumber(args, key);
            if (value > uint.MaxValue)
                throw BridgeException.BadRequest("'" + key + "' must be an integer from 0 to " + uint.MaxValue);
            return (uint?)value;
        }

        private static double? WholeNumber(Dictionary<string, object> args, string key)
        {
            double? value = args.Num(key);
            if (value.HasValue && !(value.Value >= 0 && value.Value == Math.Floor(value.Value)))
                throw BridgeException.BadRequest("'" + key + "' must be an integer >= 0");
            return value;
        }
    }
}
