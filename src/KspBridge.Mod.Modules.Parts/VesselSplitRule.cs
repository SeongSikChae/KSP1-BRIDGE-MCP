using System;

namespace KspBridge.Mod.Modules.Parts
{
    /// <summary>The game module type an event belongs to, as far as splitting the vessel is concerned (inherited types count as their base).</summary>
    public enum EventModuleKind
    {
        Other,
        DecouplerBase,
        DockingNode,
        GrappleNode,
        LaunchClamp,
        EvaKerbal,
        TestSubject,
    }

    /// <summary>Which module events split the active vessel in two, and the refusal of them while the vessel is on rails.</summary>
    public static class VesselSplitRule
    {
        /// <summary>
        /// Whether running this event splits the vessel. The event name is compared exactly, case included. A test subject's
        /// RunTestEvent splits only when the same part has a module that separates stages (<paramref name="partHasStageSeparator"/>);
        /// whether that module is switched on does not matter.
        /// </summary>
        public static bool Splits(EventModuleKind kind, string eventName, bool partHasStageSeparator)
        {
            switch (kind)
            {
                case EventModuleKind.DecouplerBase:
                    return Is(eventName, "Decouple");
                case EventModuleKind.DockingNode:
                    return Is(eventName, "Undock") || Is(eventName, "Decouple");
                case EventModuleKind.GrappleNode:
                    return Is(eventName, "Release") || Is(eventName, "Decouple");
                case EventModuleKind.LaunchClamp:
                    return Is(eventName, "Release");
                case EventModuleKind.EvaKerbal:
                    return Is(eventName, "OnDeboardSeat");
                case EventModuleKind.TestSubject:
                    return partHasStageSeparator && Is(eventName, "RunTestEvent");
                default:
                    return false;
            }
        }

        /// <summary>The reason to refuse running an event that splits the vessel while the active vessel is on rails, or null.</summary>
        public static string RailsRejection(bool activeVesselOnRails, bool eventSplitsVessel)
        {
            if (!activeVesselOnRails || !eventSplitsVessel)
                return null;
            return "the active vessel is on rails (get_flight time_warp.on_rails is true), so an action that splits the vessel is not run; "
                + "run it when the vessel is off rails";
        }

        private static bool Is(string eventName, string expected) => string.Equals(eventName, expected, StringComparison.Ordinal);
    }
}
