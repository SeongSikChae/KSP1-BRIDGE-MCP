using KspBridge.Mod.Core;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Editor
{
    /// <summary>
    /// Names of the game's action groups as the bridge tools show them. The 14 groups a player can assign
    /// (custom 1-10, gear, light, brakes, abort) use the names of the action_group step; stage, sas and rcs only appear in
    /// readouts. Pure calculation, no game calls.
    /// </summary>
    public static class ActionGroupNames
    {
        private static readonly (KSPActionGroup group, string name)[] Table =
        {
            (KSPActionGroup.Stage, "stage"),
            (KSPActionGroup.Gear, "gear"),
            (KSPActionGroup.Light, "light"),
            (KSPActionGroup.RCS, "rcs"),
            (KSPActionGroup.SAS, "sas"),
            (KSPActionGroup.Brakes, "brakes"),
            (KSPActionGroup.Abort, "abort"),
            (KSPActionGroup.Custom01, "1"),
            (KSPActionGroup.Custom02, "2"),
            (KSPActionGroup.Custom03, "3"),
            (KSPActionGroup.Custom04, "4"),
            (KSPActionGroup.Custom05, "5"),
            (KSPActionGroup.Custom06, "6"),
            (KSPActionGroup.Custom07, "7"),
            (KSPActionGroup.Custom08, "8"),
            (KSPActionGroup.Custom09, "9"),
            (KSPActionGroup.Custom10, "10"),
        };

        private static readonly string[] Assignable =
        {
            "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "gear", "light", "brakes", "abort",
        };

        /// <summary>Every name a readout can show, in the order of the game's group bits.</summary>
        public static IReadOnlyList<string> AllNames { get; } = BuildAllNames();

        /// <summary>The 14 group names a player can assign actions to.</summary>
        public static IReadOnlyList<string> AssignableNames => Assignable;

        /// <summary>Names of the groups switched on in <paramref name="groups"/>, in the order of the game's group bits. Bits without a name are skipped.</summary>
        public static List<string> ToNames(KSPActionGroup groups)
        {
            List<string> names = new List<string>();
            foreach ((KSPActionGroup group, string name) in Table)
            {
                if ((groups & group) != 0)
                    names.Add(name);
            }
            return names;
        }

        /// <summary>
        /// The groups named in <paramref name="names"/> (one of the 14 assignable names each; the same name twice counts once).
        /// A null list gives <see cref="KSPActionGroup.None"/>. <paramref name="what"/> names the list in the error.
        /// </summary>
        public static KSPActionGroup Parse(List<object> names, string what)
        {
            KSPActionGroup groups = KSPActionGroup.None;
            if (names == null)
                return groups;
            foreach (object item in names)
            {
                if (!(item is string name))
                    throw BridgeException.BadRequest("'" + what + "' must list group names (strings), got " + Describe(item));
                groups |= GroupOf(name, what);
            }
            return groups;
        }

        /// <summary>Refuses a request that changes no group (nothing to add and nothing to remove) or adds and removes the same group.</summary>
        public static void Check(KSPActionGroup add, KSPActionGroup remove)
        {
            if (add == KSPActionGroup.None && remove == KSPActionGroup.None)
                throw BridgeException.BadRequest("pass groups in 'add' and/or 'remove'");
            KSPActionGroup both = add & remove;
            if (both != KSPActionGroup.None)
                throw BridgeException.BadRequest("the same group is in both 'add' and 'remove': " + string.Join(", ", ToNames(both)));
        }

        /// <summary>
        /// Names of the requested groups that the game keeps locked: the default groups (gear, light, brakes, abort) while
        /// <paramref name="stockUnlocked"/> is false, the custom groups 1-10 while <paramref name="customUnlocked"/> is false.
        /// </summary>
        public static List<string> LockedNames(KSPActionGroup requested, bool stockUnlocked, bool customUnlocked)
        {
            KSPActionGroup locked = KSPActionGroup.None;
            if (!stockUnlocked)
                locked |= DefaultGroups;
            if (!customUnlocked)
                locked |= CustomGroups;
            return ToNames(requested & locked);
        }

        /// <summary>The groups of <paramref name="current"/> with <paramref name="add"/> switched on and <paramref name="remove"/> off; every other bit stays.</summary>
        public static KSPActionGroup Apply(KSPActionGroup current, KSPActionGroup add, KSPActionGroup remove)
            => (current | add) & ~remove;

        private const KSPActionGroup DefaultGroups = KSPActionGroup.Gear | KSPActionGroup.Light | KSPActionGroup.Brakes | KSPActionGroup.Abort;

        private const KSPActionGroup CustomGroups = KSPActionGroup.Custom01 | KSPActionGroup.Custom02 | KSPActionGroup.Custom03
            | KSPActionGroup.Custom04 | KSPActionGroup.Custom05 | KSPActionGroup.Custom06 | KSPActionGroup.Custom07
            | KSPActionGroup.Custom08 | KSPActionGroup.Custom09 | KSPActionGroup.Custom10;

        private static KSPActionGroup GroupOf(string name, string what)
        {
            foreach ((KSPActionGroup group, string tableName) in Table)
            {
                if (tableName == name && (group & (DefaultGroups | CustomGroups)) != 0)
                    return group;
            }
            throw BridgeException.BadRequest("'" + what + "' has the group name '" + name + "', which cannot be assigned; use one of: "
                                             + string.Join(", ", Assignable));
        }

        private static string Describe(object item) => item == null ? "null" : item.GetType().Name;

        private static string[] BuildAllNames()
        {
            string[] names = new string[Table.Length];
            for (int i = 0; i < Table.Length; i++)
                names[i] = Table[i].name;
            return names;
        }
    }
}
