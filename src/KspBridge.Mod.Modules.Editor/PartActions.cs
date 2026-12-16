using KspBridge.Mod.Core;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Editor
{
    /// <summary>
    /// The actions of a part that a player can put in action groups in the editor: the part's own actions and those of
    /// enabled modules, without inactive actions, advanced-tweakable ones while the game setting is off, and actions the
    /// game marks as no longer assignable. The list is built per call; nothing is kept.
    /// </summary>
    internal static class PartActions
    {
        /// <summary>An assignable action with the module that owns it (null module index: the part's own action).</summary>
        internal readonly struct Entry
        {
            public Entry(BaseAction action, int? moduleIndex)
            {
                Action = action;
                ModuleIndex = moduleIndex;
            }

            public BaseAction Action { get; }
            public int? ModuleIndex { get; }
        }

        /// <summary>The part's own actions first, then module by module, each in the game's action order.</summary>
        internal static List<Entry> List(Part part)
        {
            return BaseAction.CreateActionList(part, KSPActionGroup.None, 0, false, false)
                .Where(action => !action.noLongerAssignable)
                .Select(action =>
                {
                    PartModule module = action.listParent?.module;
                    return new Entry(action, module == null ? (int?)null : part.Modules.IndexOf(module));
                })
                .ToList();
        }

        /// <summary>The assignable action named <paramref name="actionName"/> of the module at <paramref name="moduleIndex"/> (null: the part itself), or null.</summary>
        internal static BaseAction Find(Part part, int? moduleIndex, string actionName)
        {
            foreach (Entry entry in List(part))
            {
                if (entry.ModuleIndex == moduleIndex && entry.Action.name == actionName)
                    return entry.Action;
            }
            return null;
        }

        /// <summary>
        /// Puts the action in the groups of <paramref name="add"/> and takes it out of those of <paramref name="remove"/>, on the
        /// part and, with <paramref name="symmetry"/> and the part's <c>mapActionsToSymmetryParts</c>, on its symmetry
        /// partners as the game's editor does. Every refusal comes before the first change. Answers the described parts, the
        /// requested one first.
        /// </summary>
        internal static object Set(Part part, int? moduleIndex, string actionName, List<object> add, List<object> remove, bool symmetry)
        {
            KSPActionGroup addGroups = ActionGroupNames.Parse(add, "add");
            KSPActionGroup removeGroups = ActionGroupNames.Parse(remove, "remove");
            ActionGroupNames.Check(addGroups, removeGroups);

            SpaceCenterFacility facility = EditorDriver.editorFacility.ToFacility();
            float level = ScenarioUpgradeableFacilities.GetFacilityLevel(facility);
            bool isVab = EditorDriver.editorFacility == EditorFacility.VAB;
            List<string> locked = ActionGroupNames.LockedNames(addGroups | removeGroups,
                GameVariables.Instance.UnlockedActionGroupsStock(level, isVab),
                GameVariables.Instance.UnlockedActionGroupsCustom(level, isVab));
            if (locked.Count > 0)
                throw BridgeException.BadRequest("the action groups " + string.Join(", ", locked) + " are locked at this editor's facility level");

            BaseAction action = Find(part, moduleIndex, actionName)
                ?? throw BridgeException.BadRequest("part " + part.craftID + " has no assignable action '" + actionName
                                                    + "'" + (moduleIndex.HasValue ? " in module " + moduleIndex.Value : " of its own")
                                                    + "; see editor_get_actions");

            List<(Part part, BaseAction action)> targets = new List<(Part, BaseAction)> { (part, action) };
            if (symmetry && part.partInfo != null && part.partInfo.mapActionsToSymmetryParts)
            {
                foreach (Part counterpart in part.symmetryCounterparts)
                {
                    BaseAction counterAction = CounterpartAction(counterpart, moduleIndex, actionName);
                    if (counterAction != null)
                        targets.Add((counterpart, counterAction));
                }
            }

            foreach ((Part _, BaseAction target) in targets)
                target.actionGroup = ActionGroupNames.Apply(target.actionGroup, addGroups, removeGroups);

            return new Dictionary<string, object>
            {
                ["parts"] = targets.Select(t => Describe(t.part)).ToList(),
            };
        }

        private static BaseAction CounterpartAction(Part counterpart, int? moduleIndex, string actionName)
        {
            if (!moduleIndex.HasValue)
                return counterpart.Actions[actionName];
            if (moduleIndex.Value >= counterpart.Modules.Count)
                return null;
            return counterpart.Modules[moduleIndex.Value]?.Actions[actionName];
        }

        public static object Describe(Part part)
        {
            return new Dictionary<string, object>
            {
                ["id"] = (double)part.craftID,
                ["name"] = part.partInfo?.name,
                ["actions"] = List(part).Select(e => (object)new Dictionary<string, object>
                {
                    ["module"] = e.ModuleIndex.HasValue ? e.Action.listParent.module.moduleName : null,
                    ["module_index"] = e.ModuleIndex.HasValue ? (object)(double)e.ModuleIndex.Value : null,
                    ["action"] = e.Action.name,
                    ["title"] = e.Action.guiName,
                    ["groups"] = ActionGroupNames.ToNames(e.Action.actionGroup).Cast<object>().ToList(),
                }).ToList(),
            };
        }
    }
}
