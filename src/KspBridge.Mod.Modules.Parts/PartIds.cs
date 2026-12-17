using KspBridge.Mod.Core;
using System;
using System.Collections.Generic;
using System.Globalization;

namespace KspBridge.Mod.Modules.Parts
{
    /// <summary>Reads the part ids a request names and checks them against the active vessel.</summary>
    public static class PartIds
    {
        /// <summary>
        /// The ids to report, in the vessel's part order. <paramref name="raw"/> is the parsed JSON value of the request's ids:
        /// absent (null) or an empty array means every part; the same id given twice counts once. Anything that is not an array of
        /// whole numbers from 0 to 4294967295, and any id that is not a part of the vessel, is bad_request and names the value.
        /// </summary>
        public static IReadOnlyList<uint> Resolve(object raw, IReadOnlyList<uint> vesselPartIds)
        {
            if (raw == null)
                return vesselPartIds;
            List<object> items = raw as List<object> ?? throw BridgeException.BadRequest("'ids' must be an array of part ids");

            HashSet<uint> wanted = new HashSet<uint>();
            List<uint> requested = new List<uint>();
            foreach (object item in items)
            {
                uint id = ReadId(item);
                if (wanted.Add(id))
                    requested.Add(id);
            }
            if (requested.Count == 0)
                return vesselPartIds;

            HashSet<uint> known = new HashSet<uint>(vesselPartIds);
            List<uint> unknown = new List<uint>();
            foreach (uint id in requested)
                if (!known.Contains(id))
                    unknown.Add(id);
            if (unknown.Count > 0)
                throw BridgeException.BadRequest("not a part of the active vessel: " + string.Join(", ", unknown.ConvertAll(id => id.ToString(CultureInfo.InvariantCulture))));

            List<uint> selected = new List<uint>(wanted.Count);
            foreach (uint id in vesselPartIds)
                if (wanted.Contains(id))
                    selected.Add(id);
            return selected;
        }

        /// <summary>A part id from a parsed JSON value: a whole number from 0 to uint.MaxValue.</summary>
        public static uint ReadId(object item)
        {
            if (!(item is double value) || double.IsNaN(value) || value != Math.Floor(value) || value < 0 || value > uint.MaxValue)
                throw BridgeException.BadRequest("'ids' must hold part ids (whole numbers from 0 to 4294967295), got "
                    + (item == null ? "null" : Convert.ToString(item, CultureInfo.InvariantCulture)));
            return (uint)value;
        }
    }
}
