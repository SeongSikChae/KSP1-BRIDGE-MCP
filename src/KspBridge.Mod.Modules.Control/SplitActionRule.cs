using System.Linq;

namespace KspBridge.Mod.Modules.Control
{
    /// <summary>Whether a part action that splits the vessel is bound to an action group.</summary>
    internal static class SplitActionRule
    {
        /// <summary>Looks at the actions the game would call for <paramref name="group"/> if the group were switched now.</summary>
        public static bool SplitsVessel(Vessel vessel, KSPActionGroup group)
        {
            int set = GameSettings.ADDITIONAL_ACTION_GROUPS ? vessel.GroupOverride : 0;
            bool setDefault = set > 0 && set <= vessel.OverrideDefault.Length && vessel.OverrideDefault[set - 1];
            return BaseAction.CreateActionList(vessel.parts, group, set, setDefault, true)
                .Any(action => Splits(action.listParent.module, action.name));
        }

        private static bool Splits(PartModule module, string action)
        {
            switch (module)
            {
                case ModuleDecouplerBase _:
                    return action == nameof(ModuleDecouplerBase.DecoupleAction);
                case ModuleDockingNode _:
                    return action == nameof(ModuleDockingNode.UndockAction) || action == nameof(ModuleDockingNode.DecoupleAction);
                case ModuleGrappleNode _:
                    return action == nameof(ModuleGrappleNode.ReleaseAction) || action == nameof(ModuleGrappleNode.DecoupleAction);
                case LaunchClamp _:
                    return action == nameof(LaunchClamp.ReleaseClamp);
                case KerbalSeat _:
                    return action == nameof(KerbalSeat.LeaveSeat);
                default:
                    return false;
            }
        }
    }
}
