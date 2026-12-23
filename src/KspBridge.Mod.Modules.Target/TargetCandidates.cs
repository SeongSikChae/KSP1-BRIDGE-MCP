using KspBridge.Mod.Modules.Flight;
using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Target
{
    /// <summary>
    /// The list_targets answer: vessel items by distance from the own reference point (then vessel id), each loaded vessel's
    /// docking ports by part id (then module number) with their node types in ordinal order.
    /// </summary>
    internal static class TargetCandidates
    {
        public static Dictionary<string, object> Build(ITargetWorld world)
        {
            Vec own = SelfReference.Choose(world.ReadOwnControl()).Position;
            List<object> vessels = world.ReadOtherVessels()
                .Select(vessel => new { Facts = vessel, Distance = (vessel.Position - own).Length })
                .OrderBy(item => item.Distance)
                .ThenBy(item => item.Facts.Id)
                .Select(item => (object)VesselItem(item.Facts, item.Distance))
                .ToList();
            return new Dictionary<string, object> { ["vessels"] = vessels };
        }

        private static Dictionary<string, object> VesselItem(VesselFacts vessel, double distance)
        {
            return new Dictionary<string, object>
            {
                ["id"] = vessel.Id,
                ["name"] = vessel.Name,
                ["type"] = vessel.Type,
                ["situation"] = vessel.Situation,
                ["body"] = vessel.Body,
                ["loaded"] = vessel.Loaded,
                ["distance_m"] = distance,
                ["ports"] = PortItems(vessel.Ports),
            };
        }

        /// <summary>Null stays null (a vessel that is not loaded).</summary>
        private static List<object> PortItems(IReadOnlyList<PortFacts> ports)
        {
            return ports?
                .OrderBy(port => port.PartId)
                .ThenBy(port => port.ModuleIndex)
                .Select(port => (object)PortItem(port))
                .ToList();
        }

        private static Dictionary<string, object> PortItem(PortFacts port)
        {
            return new Dictionary<string, object>
            {
                ["part_id"] = port.PartId,
                ["module_index"] = port.ModuleIndex,
                ["name"] = port.PartName,
                ["state"] = port.State,
                ["node_types"] = port.NodeTypes.OrderBy(type => type, StringComparer.Ordinal).ToList(),
            };
        }
    }
}
