using KspBridge.Mod.Core;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Maneuver.Conformance
{
    /// <summary>
    /// R02-R9: makes the create_node request each line describes in a game holding what the line says about it. The line format is
    /// in <c>lean/Oracles/R02R9.lean</c>.
    /// </summary>
    internal static class RefusalAdapter
    {
        private const double InSeconds = 600;

        private static readonly (string Phrase, string Reason)[] Reasons =
        {
            ("no target is set", "no_target"),
            ("target is a celestial body", "body_target"),
            ("not in the same sphere of influence", "other_body"),
            ("target vessel is on the surface", "target_surface"),
            ("reference orbit is open", "open_orbit"),
        };

        /// <summary>The output line for the words of an input line; null when the line cannot be read.</summary>
        public static string Answer(string[] words)
        {
            if (words.Length < 3)
                return null;

            Dictionary<string, object> goal = Goal(words[0]);
            if (goal == null || !TryReference(words[1], out ReferenceOrbit reference) || !TryTarget(words, out RendezvousTarget target))
                return null;

            FactsRendezvousWorld world = new FactsRendezvousWorld(reference, target);
            Dictionary<string, object> args = new Dictionary<string, object> { ["goal"] = goal, ["in_s"] = InSeconds };
            try
            {
                new RendezvousCommand(world).Create(NodeArgs.Create(args));
                return "other";
            }
            catch (OrbitStateReadException)
            {
                return "other";
            }
            catch (BridgeException e) when (e.Code == "bad_request")
            {
                return "bad_request " + ReasonOf(e.Message) + (world.NodesChanged ? " changed" : " unchanged");
            }
        }

        private static Dictionary<string, object> Goal(string word)
        {
            switch (word)
            {
                case "intercept":
                    return new Dictionary<string, object> { [word] = true };
                case "closest":
                    return new Dictionary<string, object> { [word] = new Dictionary<string, object>() };
                default:
                    return null;
            }
        }

        private static bool TryReference(string word, out ReferenceOrbit reference)
        {
            switch (word)
            {
                case "none":
                    reference = null;
                    return true;
                case "closed":
                    reference = new ReferenceOrbit { Eccentricity = 0, Period = 2000, End = SegmentEnd.Final };
                    return true;
                case "open":
                    // The least eccentric orbit that is open.
                    reference = new ReferenceOrbit { Eccentricity = 1, End = SegmentEnd.Final };
                    return true;
                default:
                    reference = null;
                    return false;
            }
        }

        /// <summary>The target of the words after the goal and the reference orbit; null without a target.</summary>
        private static bool TryTarget(string[] words, out RendezvousTarget target)
        {
            target = null;
            if (words.Length == 3 && words[2] == "none")
                return true;
            if (words.Length == 3 && words[2] == "body")
                target = RendezvousTarget.Body();
            else if (words.Length == 5 && words[2] == "craft" && IsFlag(words[3]) && IsFlag(words[4]))
                target = RendezvousTarget.Craft(isSameBody: words[3] == "1", isOnSurface: words[4] == "1");
            return target != null;
        }

        private static bool IsFlag(string word) => word == "0" || word == "1";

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
