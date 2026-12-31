using KspBridge.Mod.Core;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Tower
{
    /// <summary>The arguments of tower/catch and tower/release (pure); anything outside the rules is bad_request.</summary>
    internal static class TowerArgs
    {
        public static int Tower(Dictionary<string, object> args)
            => args.TryGetValue("tower", out object given) && given is double number && (number == 1 || number == 2)
                ? (int)number
                : throw BridgeException.BadRequest("'tower' must be the number 1 or 2");

        public static uint PartId(Dictionary<string, object> args)
            => args.TryGetValue("part_id", out object given) && given is double number && number >= 0 && number <= uint.MaxValue
                    && number == Math.Floor(number)
                ? (uint)number
                : throw BridgeException.BadRequest("'part_id' must be an integer from 0 to " + uint.MaxValue);
    }
}
