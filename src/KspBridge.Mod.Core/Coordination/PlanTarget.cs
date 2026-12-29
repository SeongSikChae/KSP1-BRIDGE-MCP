using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Core
{
    /// <summary>What a waiting plan starts on: its target part getting onto another vessel than this part.</summary>
    internal sealed class StartCondition
    {
        public StartCondition(uint separatedFrom) => SeparatedFrom = separatedFrom;

        public uint SeparatedFrom { get; }
    }

    /// <summary>The part_id and start of a submitted plan.</summary>
    internal sealed class PlanTarget
    {
        private PlanTarget(uint? partId, StartCondition start)
        {
            PartId = partId;
            Start = start;
        }

        public uint? PartId { get; }

        /// <summary>Null when the plan starts right away.</summary>
        public StartCondition Start { get; }

        /// <summary>A JSON null is the same as leaving the name out.</summary>
        public static PlanTarget Parse(Dictionary<string, object> body)
        {
            uint? partId = body.TryGetValue("part_id", out object given) && given != null
                ? PartNumber(given, "part_id")
                : (uint?)null;

            Dictionary<string, object> start = body.Obj("start");
            if (start == null)
                return new PlanTarget(partId, null);
            foreach (KeyValuePair<string, object> pair in start)
            {
                if (pair.Key != "separated_from" && pair.Value != null)
                    throw BridgeException.BadRequest("start: unknown name '" + pair.Key + "' (only separated_from)");
            }
            if (!start.TryGetValue("separated_from", out object from) || from == null)
                throw BridgeException.BadRequest("start.separated_from is required");
            uint separatedFrom = PartNumber(from, "start.separated_from");
            if (!partId.HasValue)
                throw BridgeException.BadRequest("'start' needs 'part_id'");
            if (separatedFrom == partId.Value)
                throw BridgeException.BadRequest("start.separated_from must be another part than part_id");
            return new PlanTarget(partId, new StartCondition(separatedFrom));
        }

        private static uint PartNumber(object value, string name)
            => value is double number && number >= 0 && number <= uint.MaxValue && number == Math.Floor(number)
                ? (uint)number
                : throw BridgeException.BadRequest(name + " must be an integer 0.." + uint.MaxValue);
    }
}
