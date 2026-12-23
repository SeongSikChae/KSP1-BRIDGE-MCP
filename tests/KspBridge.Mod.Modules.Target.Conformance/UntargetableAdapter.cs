using KspBridge.Mod.Core;
using KspBridge.Mod.Modules.Flight;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Target.Conformance
{
    /// <summary>
    /// R01-R7: sets the target each line describes in a game holding what the line says about it. The line format is in
    /// <c>lean/Oracles/R01R7.lean</c>.
    /// </summary>
    internal sealed class UntargetableAdapter : ILineAdapter
    {
        private const uint ActiveVesselId = 1;
        private const uint OtherVesselId = 2;
        private const uint PartId = 200;
        private const int ModuleIndex = 3;
        private const uint MissingId = 999;
        private const double NearM = 150;
        private const double FarM = 250;
        private const string MainBody = "Mun";

        private static readonly Vec ActivePosition = new Vec(1000, 2000, 3000);

        /// <summary>The Sun is the root; Kerbin and Duna go around it and Mun, which the active vessel orbits, around Kerbin.</summary>
        private static readonly Dictionary<string, BodyFacts> Bodies = new Dictionary<string, BodyFacts>
        {
            ["Sun"] = new BodyFacts(isMainBody: false, hasOrbit: false, isAboveMainBody: true),
            ["Kerbin"] = new BodyFacts(isMainBody: false, hasOrbit: true, isAboveMainBody: true),
            ["Duna"] = new BodyFacts(isMainBody: false, hasOrbit: true, isAboveMainBody: false),
            [MainBody] = new BodyFacts(isMainBody: true, hasOrbit: true, isAboveMainBody: false),
        };

        private static readonly string[] OtherBodies = { "Sun", "Duna" };

        private static readonly (string Phrase, string Reason)[] Reasons =
        {
            ("does not exist", "missing"),
            ("active vessel", "active"),
            ("not loaded", "unloaded"),
            ("not a docking port", "not_docking_port"),
            ("too far", "too_far"),
            ("cannot be targeted", "not_targetable_body"),
        };

        private int partsWithoutThePort;
        private int otherBodiesNamed;

        public string Answer(string[] words, int lineNumber)
        {
            if (words.Length < 2)
                return null;

            FactsWorld world = new FactsWorld
            {
                VesselIsActive = id => id == ActiveVesselId ? true : id == OtherVesselId ? false : (bool?)null,
                Body = name => Bodies.TryGetValue(name, out BodyFacts body) ? body : null,
                ActivePosition = ActivePosition,
            };

            Dictionary<string, object> args;
            switch (words[0])
            {
                case "vessel":
                    args = words.Length == 2 ? VesselArgs(words[1]) : null;
                    break;
                case "port":
                    args = PortArgs(words, world);
                    break;
                case "body":
                    args = words.Length == 2 ? BodyArgs(words[1]) : null;
                    break;
                default:
                    args = null;
                    break;
            }
            return args == null ? null : Send(world, args);
        }

        private static Dictionary<string, object> VesselArgs(string word)
        {
            uint id;
            switch (word)
            {
                case "missing":
                    id = MissingId;
                    break;
                case "active":
                    id = ActiveVesselId;
                    break;
                case "other":
                    id = OtherVesselId;
                    break;
                default:
                    return null;
            }
            return new Dictionary<string, object> { ["vessel_id"] = (double)id };
        }

        private Dictionary<string, object> PortArgs(string[] words, FactsWorld world)
        {
            uint id = PartId;
            PartFacts part;
            if (words.Length == 2 && words[1] == "missing")
            {
                id = MissingId;
                part = null;
            }
            else if (words.Length == 2 && words[1] == "unloaded")
                part = PartFacts.NotLoaded();
            else if (words.Length == 5 && words[1] == "loaded" && IsFlag(words[2]) && IsFlag(words[3]) && IsFlag(words[4])
                && !(words[3] == "0" && words[4] == "1"))
                part = LoadedPart(isOnActiveVessel: words[2] == "1", isDockingPort: words[3] == "1", isFar: words[4] == "1");
            else
                return null;

            world.Part = asked => asked == PartId ? part : null;
            return new Dictionary<string, object> { ["part_id"] = (double)id, ["module_index"] = (double)ModuleIndex };
        }

        private PartFacts LoadedPart(bool isOnActiveVessel, bool isDockingPort, bool isFar)
        {
            Pose node = new Pose(ActivePosition + new Vec(isFar ? FarM : NearM, 0, 0), new Vec(0, 1, 0));
            if (isDockingPort)
                return PartFacts.Loaded(isOnActiveVessel, new[] { new PortPose(ModuleIndex, node) });

            // Without a port at the number asked for: in turn a part with no port and one with its port at another number.
            PortPose[] ports = partsWithoutThePort++ % 2 == 0
                ? new PortPose[0]
                : new[] { new PortPose(ModuleIndex + 1, node) };
            return PartFacts.Loaded(isOnActiveVessel, ports);
        }

        private Dictionary<string, object> BodyArgs(string word)
        {
            string name;
            switch (word)
            {
                case "missing":
                    name = "Eve";
                    break;
                case "main":
                    name = MainBody;
                    break;
                case "ancestor":
                    name = "Kerbin";
                    break;
                case "other":
                    name = OtherBodies[otherBodiesNamed++ % OtherBodies.Length];
                    break;
                default:
                    return null;
            }
            return new Dictionary<string, object> { ["body"] = name };
        }

        private static bool IsFlag(string word) => word == "0" || word == "1";

        private static string Send(FactsWorld world, Dictionary<string, object> args)
        {
            try
            {
                new TargetCommands(world, isPlanRunning: false).Set(args);
                return "other";
            }
            catch (BridgeException e)
            {
                if (e.Code != "bad_request")
                    return "other";
                return "bad_request " + ReasonOf(e.Message) + (world.TargetChanged ? " changed" : " unchanged");
            }
        }

        /// <summary>The reason whose phrase the message holds; "-" when it holds none or more than one.</summary>
        private static string ReasonOf(string message)
        {
            string found = null;
            foreach ((string phrase, string reason) in Reasons)
            {
                if (!message.Contains(phrase))
                    continue;
                if (found != null)
                    return "-";
                found = reason;
            }
            return found ?? "-";
        }
    }
}
