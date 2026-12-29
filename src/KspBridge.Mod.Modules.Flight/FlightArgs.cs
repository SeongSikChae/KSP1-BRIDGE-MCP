using KspBridge.Mod.Core;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Flight
{
    /// <summary>The arguments of flight/get (pure).</summary>
    internal static class FlightArgs
    {
        /// <summary>The part_id argument, null when it is left out or JSON null; anything but an integer of a part id is bad_request.</summary>
        public static uint? PartId(Dictionary<string, object> args)
        {
            if (!args.TryGetValue("part_id", out object given) || given == null)
                return null;
            return given is double number && number >= 0 && number <= uint.MaxValue && number == Math.Floor(number)
                ? (uint)number
                : throw BridgeException.BadRequest("'part_id' must be an integer from 0 to " + uint.MaxValue);
        }
    }
}
