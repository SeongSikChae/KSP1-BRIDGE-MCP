using KspBridge.Mod.Core;
using System;
using System.Collections.Generic;
using System.Globalization;

namespace KspBridge.Mod.Modules.Parts
{
    /// <summary>One event of a module: its name and whether it is an action that can be run (PartEventRule said so).</summary>
    public readonly struct ModuleEventFact
    {
        public ModuleEventFact(string name, bool canRun)
        {
            Name = name;
            CanRun = canRun;
        }

        public string Name { get; }
        public bool CanRun { get; }
    }

    /// <summary>One module of a part: its name, whether it is switched on and its events in the game's order.</summary>
    public sealed class ModuleEventsFact
    {
        public ModuleEventsFact(string module, bool enabled, IReadOnlyList<ModuleEventFact> events)
        {
            Module = module;
            Enabled = enabled;
            Events = events;
        }

        public string Module { get; }
        public bool Enabled { get; }
        public IReadOnlyList<ModuleEventFact> Events { get; }
    }

    public enum PartEventRejection
    {
        NoSuchModule,
        NoSuchEvent,
        NotRunnable,
    }

    /// <summary>Which event to run, or why none can be: exactly one of the two.</summary>
    public sealed class PartEventChoice
    {
        private PartEventChoice(int eventPosition, PartEventRejection? rejection, string reason)
        {
            EventPosition = eventPosition;
            Rejection = rejection;
            Reason = reason;
        }

        /// <summary>The place of the event in its module's event list; meaningful only when <see cref="Rejection"/> is null.</summary>
        public int EventPosition { get; }

        public PartEventRejection? Rejection { get; }

        public string Reason { get; }

        public static PartEventChoice Run(int eventPosition) => new PartEventChoice(eventPosition, null, null);

        public static PartEventChoice Reject(PartEventRejection rejection, string reason) => new PartEventChoice(-1, rejection, reason);
    }

    /// <summary>The request of invoke_part_event: which event of which module of which part, and the choice of the event to run.</summary>
    public sealed class PartEventRequest
    {
        private PartEventRequest(uint partId, int moduleIndex, string eventName)
        {
            PartId = partId;
            ModuleIndex = moduleIndex;
            EventName = eventName;
        }

        public uint PartId { get; }
        public int ModuleIndex { get; }
        public string EventName { get; }

        /// <summary>
        /// Reads id (a whole number from 0 to 4294967295), module_index (a whole number from 0 to 2147483647) and event (a string)
        /// from the parsed request. A missing field or one of the wrong type is bad_request and names the field.
        /// </summary>
        public static PartEventRequest Read(Dictionary<string, object> args)
        {
            double id = args.Num("id", required: true).Value;
            if (!IsWholeNumberFrom(id, 0, uint.MaxValue))
                throw BridgeException.BadRequest("'id' must be a part id (a whole number from 0 to 4294967295), got " + Show(id));

            double moduleIndex = args.Num("module_index", required: true).Value;
            if (!IsWholeNumberFrom(moduleIndex, 0, int.MaxValue))
                throw BridgeException.BadRequest("'module_index' must be a module number (a whole number from 0 to 2147483647), got " + Show(moduleIndex));

            string eventName = args.Str("event", required: true);
            return new PartEventRequest((uint)id, (int)moduleIndex, eventName);
        }

        /// <summary>
        /// The event to run among the modules of the part (in module number order). Only an action that can be run is chosen: an event of
        /// a switched-off module never is. When the module has several events of that name, the first one that can be run is chosen.
        /// </summary>
        public PartEventChoice Choose(IReadOnlyList<ModuleEventsFact> modules)
        {
            if (ModuleIndex >= modules.Count)
                return PartEventChoice.Reject(PartEventRejection.NoSuchModule,
                    "the part has no module " + ModuleIndex.ToString(CultureInfo.InvariantCulture) + " (it has "
                    + modules.Count.ToString(CultureInfo.InvariantCulture) + " modules, numbered from 0)");

            ModuleEventsFact module = modules[ModuleIndex];
            bool nameFound = false;
            for (int position = 0; position < module.Events.Count; position++)
            {
                ModuleEventFact candidate = module.Events[position];
                if (!string.Equals(candidate.Name, EventName, StringComparison.Ordinal))
                    continue;
                nameFound = true;
                if (module.Enabled && candidate.CanRun)
                    return PartEventChoice.Run(position);
            }

            if (!nameFound)
                return PartEventChoice.Reject(PartEventRejection.NoSuchEvent,
                    "module " + ModuleIndex.ToString(CultureInfo.InvariantCulture) + " (" + module.Module + ") has no event '" + EventName + "'");
            return PartEventChoice.Reject(PartEventRejection.NotRunnable,
                "event '" + EventName + "' of module " + ModuleIndex.ToString(CultureInfo.InvariantCulture) + " (" + module.Module
                + ") cannot be run now: it is not in the part's events of get_parts");
        }

        private static bool IsWholeNumberFrom(double value, double min, double max)
            => !double.IsNaN(value) && value == Math.Floor(value) && value >= min && value <= max;

        private static string Show(double value) => value.ToString("R", CultureInfo.InvariantCulture);
    }
}
