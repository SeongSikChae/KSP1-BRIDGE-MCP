using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Debug
{
    /// <summary>A part of a ship as debug_launch compares them: its id (craftID) and its part name.</summary>
    public sealed class LaunchPart
    {
        public LaunchPart(uint id, string name)
        {
            Id = id;
            Name = name;
        }

        public uint Id { get; }
        public string Name { get; }
    }

    /// <summary>The parts of a craft that debug_launch launches, split by whether the editor ship has the same part. Both lists keep the craft's order.</summary>
    public sealed class LaunchSplit
    {
        public LaunchSplit(IReadOnlyList<LaunchPart> matched, IReadOnlyList<LaunchPart> unmatched)
        {
            Matched = matched;
            Unmatched = unmatched;
        }

        /// <summary>Parts with the same id and the same name as a part of the editor ship: they take the editor crew assignment.</summary>
        public IReadOnlyList<LaunchPart> Matched { get; }

        /// <summary>Parts without a part of the same id in the editor ship, or whose name differs: they are handed to the game's default crew fill.</summary>
        public IReadOnlyList<LaunchPart> Unmatched { get; }
    }

    /// <summary>KSP-independent rule of debug_launch in the editor scene: which launched parts take the editor crew assignment. Unit tested.</summary>
    public static class LaunchCrew
    {
        public static LaunchSplit Split(IEnumerable<LaunchPart> editorParts, IEnumerable<LaunchPart> craftParts)
        {
            Dictionary<uint, string> editorNames = new Dictionary<uint, string>();
            foreach (LaunchPart part in editorParts)
            {
                if (!editorNames.ContainsKey(part.Id))
                    editorNames.Add(part.Id, part.Name);
            }

            List<LaunchPart> matched = new List<LaunchPart>();
            List<LaunchPart> unmatched = new List<LaunchPart>();
            foreach (LaunchPart part in craftParts)
            {
                if (editorNames.TryGetValue(part.Id, out string name) && name == part.Name)
                    matched.Add(part);
                else
                    unmatched.Add(part);
            }
            return new LaunchSplit(matched, unmatched);
        }
    }
}
