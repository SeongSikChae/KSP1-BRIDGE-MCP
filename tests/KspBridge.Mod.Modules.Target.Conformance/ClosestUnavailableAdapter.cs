using KspBridge.Mod.Modules.Flight;
using KspBridge.Mod.Modules.Target.Tests;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Target.Conformance
{
    /// <summary>
    /// R01-R17: reads the target of each line's game and writes whether closest is given and the reason code. The line format is
    /// in <c>lean/Oracles/R01R17.lean</c>.
    /// </summary>
    internal sealed class ClosestUnavailableAdapter : ILineAdapter
    {
        private const string MainBody = "Mun";
        private const string OtherBody = "Kerbin";
        private const double Now = 1000;

        private static readonly string[] SurfaceSituations = { "LANDED", "SPLASHED", "PRELAUNCH" };

        private int surfaceCraft;

        public string Answer(string[] words, int lineNumber)
        {
            FactsWorld world = words.Length == 1 && words[0] == "body" ? BodyTarget() : CraftTarget(words);
            if (world == null)
                return null;

            Dictionary<string, object> answer = new TargetCommands(world, isPlanRunning: false).Get();
            return (answer["closest"] == null ? "null" : "present") + " " + ((string)answer["closest_unavailable"] ?? "null");
        }

        private static FactsWorld BodyTarget()
        {
            return new FactsWorld
            {
                Control = NoDockingPort(),
                Current = FactsWorld.Targeted(TargetIdentity.Body("Duna")),
                TargetState = TargetStateFacts.VesselOrBody(Vec.Zero, new Vec[0]),
                ActiveOrbitVelocities = new Vec[0],
            };
        }

        /// <summary>The game of a vessel or port target line; null when the line cannot be read.</summary>
        private FactsWorld CraftTarget(string[] words)
        {
            if (words.Length != 5 || !IsFlag(words[2]) || !IsFlag(words[3]) || !IsFlag(words[4]))
                return null;

            TargetIdentity target;
            TargetStateFacts state;
            switch (words[0])
            {
                case "vessel":
                    target = TargetIdentity.Vessel(2, "Target");
                    state = TargetStateFacts.VesselOrBody(Vec.Zero, new Vec[0]);
                    break;
                case "port":
                    target = TargetIdentity.Port(2, 200, 0, "Target");
                    state = TargetStateFacts.Port(new Pose(Vec.Zero, new Vec(0, 1, 0)), new Vec[0]);
                    break;
                default:
                    return null;
            }

            // Without a reference orbit the vessel is still on an orbit now; what is missing is the orbit after its node.
            NodeFacts[] nodes = new NodeFacts[0];
            double eccentricity = 0.1;
            switch (words[1])
            {
                case "none":
                    nodes = new[] { new NodeFacts(Now + 100, null) };
                    break;
                case "closed":
                    break;
                case "open":
                    eccentricity = 1.5;
                    break;
                default:
                    return null;
            }

            string targetBody = words[2] == "1" ? MainBody : OtherBody;
            return new FactsWorld
            {
                Control = NoDockingPort(),
                Current = FactsWorld.Targeted(target),
                TargetState = state,
                ActiveOrbitVelocities = new Vec[0],
                Now = Now,
                Nodes = nodes,
                ActiveCraft = new CraftFacts(Situation(words[3]), new TestOrbit(250000, eccentricity).Around(MainBody)),
                TargetCraft = new CraftFacts(Situation(words[4]),
                    new TestOrbit(260000, 0.1, argumentDeg: 30).Around(targetBody)),
            };
        }

        private string Situation(string isOnSurface)
            => isOnSurface == "1" ? SurfaceSituations[surfaceCraft++ % SurfaceSituations.Length] : "ORBITING";

        private static OwnControlFacts NoDockingPort()
            => new OwnControlFacts(new PortPose[0], new Pose(Vec.Zero, new Vec(0, 1, 0)));

        private static bool IsFlag(string word) => word == "0" || word == "1";
    }
}
