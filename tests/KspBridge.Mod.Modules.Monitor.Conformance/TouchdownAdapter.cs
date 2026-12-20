using KspBridge.Mod.Core;
using System;
using System.Collections.Generic;
using System.Globalization;

namespace KspBridge.Mod.Modules.Monitor.Conformance
{
    /// <summary>Runs a TouchdownGuard over each plan of an oracle input and counts the touchdown events recorded per frame.</summary>
    internal static class TouchdownAdapter
    {
        private const int EarlierPlanId = 1;
        private const int JudgedPlanId = 2;
        private static readonly string[] EarlierPlanSituations = { "FLYING", "LANDED", "FLYING" };

        private static readonly HashSet<string> KnownSituations = new HashSet<string>
        {
            "LANDED", "SPLASHED", "PRELAUNCH", "FLYING", "SUB_ORBITAL", "ORBITING", "ESCAPING", "DOCKED",
        };

        /// <summary>One output line per input line, or null with the reason in <paramref name="error"/>.</summary>
        public static string[] Run(string inputText, out string error)
        {
            List<string> inputLines = SplitLines(inputText);
            string[] outputLines = new string[inputLines.Count];
            for (int i = 0; i < inputLines.Count; i++)
            {
                string[] situations = inputLines[i].Length == 0 ? new string[0] : inputLines[i].Split(',');
                foreach (string situation in situations)
                {
                    if (!KnownSituations.Contains(situation))
                    {
                        error = "line " + (i + 1).ToString(CultureInfo.InvariantCulture) + ": unknown situation '" + situation + "'";
                        return null;
                    }
                }
                outputLines[i] = RunPlan(situations);
            }

            error = null;
            return outputLines;
        }

        private static string RunPlan(string[] situations)
        {
            EventLog events = new EventLog(() => 0);
            string current = null;
            TouchdownGuard guard = new TouchdownGuard(events, () => current == null ? null : new TouchdownFrame(current, "Kerbin", 0, 0, 0, 0));

            guard.Start(EarlierPlanId);
            foreach (string situation in EarlierPlanSituations)
            {
                current = situation;
                guard.Check(name => true);
            }
            guard.Stop();

            guard.Start(JudgedPlanId);
            string[] counts = new string[situations.Length];
            for (int i = 0; i < situations.Length; i++)
            {
                long before = events.LastSeq;
                current = situations[i];
                guard.Check(name => true);
                counts[i] = CountTouchdowns(events, before);
            }
            guard.Stop();
            return string.Join(",", counts);
        }

        private static string CountTouchdowns(EventLog events, long since)
        {
            int ofJudgedPlan = 0;
            int other = 0;
            foreach (Dictionary<string, object> evt in events.Since(since, EventLog.Capacity))
            {
                if ((string)evt["type"] != "touchdown")
                    continue;
                if (evt.TryGetValue("plan_id", out object planId) && (int)planId == JudgedPlanId)
                    ofJudgedPlan++;
                else
                    other++;
            }
            return ofJudgedPlan.ToString(CultureInfo.InvariantCulture) + ":" + other.ToString(CultureInfo.InvariantCulture);
        }

        private static List<string> SplitLines(string text)
        {
            List<string> lines = new List<string>(text.Split('\n'));
            if (lines.Count > 0 && lines[lines.Count - 1].Length == 0)
                lines.RemoveAt(lines.Count - 1);
            for (int i = 0; i < lines.Count; i++)
                lines[i] = lines[i].TrimEnd('\r');
            return lines;
        }
    }
}
