using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Target;
using System;
using System.Linq;

namespace KspBridge.Mod.Modules.Docking
{
    /// <summary>The two ports a step dock started with.</summary>
    internal readonly struct DockPair
    {
        public DockPair(DockPort control, DockTarget target)
        {
            Control = control;
            Target = target;
        }

        public DockPort Control { get; }
        public DockTarget Target { get; }
    }

    /// <summary>The start of the step dock: the conditions that fail it (R03-R9, R03-R24) and what it changes when it starts.</summary>
    internal static class DockStart
    {
        private const string ReadyState = "Ready";

        /// <summary>
        /// The ports the step starts with. When the step cannot start, nothing has been written and the exception says why.
        /// </summary>
        public static DockPair Run(IDockWorld world, IPlanScope plan, DockArgs args)
        {
            DockTarget target = world.ReadTarget();
            DockPort control = world.ReadControlPort(args.PartId, args.ModuleIndex);
            string failure = Failure(world, target, control);
            if (failure != null)
                throw new InvalidOperationException(failure);

            world.TakeControlFrom(control);
            world.TurnSasOff();
            world.TurnRcsOn();
            plan.ReleaseHold(DockStepType.TypeName);
            world.WriteThrottle(0);
            return new DockPair(control, target);
        }

        private static string Failure(IDockWorld world, DockTarget target, DockPort control)
        {
            if (target == null)
                return "there is no target (set a docking port with set_target)";
            if (!target.IsPort)
                return "the target is not a docking port";
            if (!target.IsLoaded)
                return "the target vessel is not loaded";
            if (control == null)
                return "part_id and module_index name no docking port of the vessel";
            string mismatch = Mismatch(control, target.Port);
            if (mismatch != null)
                return "the two ports cannot dock: " + mismatch;
            if (!target.IsAtSameBody)
                return "the target vessel orbits another body";
            if (world.ReadIsOnSurface())
                return "the vessel is landed, splashed or on the pad";
            if (!world.ReadIsControllable())
                return "the vessel is not controllable";
            DockMotion motion = world.ReadMotion(control);
            if (!(PortOffset.Of(motion.Own, new Pose(motion.TargetPosition, motion.PortAxis)).AxialDistanceM > 0))
                return "the control port is not in front of the target port";
            if (target.IsOnRails && world.ReadIsPhysicsWarp())
                return "physics time warp keeps the target vessel on rails, so the ports cannot dock: release the warp first "
                    + "(set_time_warp rate 1)";
            return null;
        }

        /// <summary>Null when the two ports can dock to each other.</summary>
        private static string Mismatch(DockPort control, DockPort target)
        {
            if (control.State != ReadyState)
                return "the control port is " + control.State + ", not " + ReadyState;
            if (target.State != ReadyState)
                return "the target port is " + target.State + ", not " + ReadyState;
            if (!control.NodeTypes.Any(type => target.NodeTypes.Contains(type)))
                return "their sizes differ";
            if (control.IsGendered != target.IsGendered)
                return "only one of them is gendered";
            if (control.IsGendered && control.IsFemale == target.IsFemale)
                return "they have the same gender";
            if (control.HasSnapRotation != target.HasSnapRotation)
                return "only one of them snaps its rotation";
            if (control.HasSnapRotation && control.SnapOffset != target.SnapOffset)
                return "their snap offsets differ";
            return null;
        }
    }
}
