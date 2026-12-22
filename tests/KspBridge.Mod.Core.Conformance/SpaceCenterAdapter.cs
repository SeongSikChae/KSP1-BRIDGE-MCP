using System;
using System.Collections.Generic;
using System.Globalization;

namespace KspBridge.Mod.Core.Conformance
{
    /// <summary>How the logic generation is replaced while a space center entry runs.</summary>
    internal enum GenerationSwaps
    {
        /// <summary>One generation serves the whole entry.</summary>
        None,

        /// <summary>Up to two reloads, each handing over everything Snapshot() returns.</summary>
        Reload,

        /// <summary>
        /// One reload between the load request and the GUI-ready signal, handing over only the id, loading and requested_scene
        /// keys of a generation that does not remember the signal frame.
        /// </summary>
        Legacy,

        /// <summary>
        /// One reload between the load request and the GUI-ready signal that loses the old generation's state, then one that
        /// hands over everything Snapshot() returns.
        /// </summary>
        Lost,
    }

    internal sealed class AdapterRun
    {
        public AdapterRun(string[] outputLines, string summary)
        {
            OutputLines = outputLines;
            Summary = summary;
        }

        /// <summary>One line per input line: 1 (blocked) or 0 for every frame, joined with commas.</summary>
        public string[] OutputLines { get; }

        public string Summary { get; }
    }

    /// <summary>
    /// Drives a FlightSession through each space center entry of an oracle input with the real GameEvents and records for every
    /// frame whether it blocks. An input line is "placement frames": the number of the marker placement frame, counted from the
    /// scene load request at frame 0, and the number of frames to look at. Stock's MessageSystem.Ready is played by a flag that
    /// is false from a load request to the GUI-ready signal.
    /// </summary>
    internal static class SpaceCenterAdapter
    {
        // Frames from the GUI-ready signal to the marker placement. Entries at least this long leave FlightSession's own default
        // in place, so a wrong default shows up in their output.
        private const int StockMarkerPlacementDelayFrames = 14;

        private static readonly string[] LegacySnapshotKeys = { "id", "loading", "requested_scene" };

        /// <summary>The run, or null with the reason in <paramref name="error"/>.</summary>
        public static AdapterRun Run(string inputText, GenerationSwaps swaps, out string error)
        {
            List<string> inputLines = SplitLines(inputText);
            Entry[] entries = new Entry[inputLines.Count];
            for (int i = 0; i < inputLines.Count; i++)
            {
                if (!TryParseEntry(inputLines[i], out entries[i]))
                {
                    error = "line " + Text(i + 1) + ": expected '<placement> <frames>', got '" + inputLines[i] + "'";
                    return null;
                }
            }

            HighLogic.LoadedScene = GameScenes.SPACECENTER;
            string[] outputLines = new string[entries.Length];
            int swapCount = 0;
            int swapsBeforeSignal = 0;
            int swapsInMarkerWindow = 0;
            int swapsAfterPlacement = 0;
            int linesWithoutSwap = 0;
            int lostEmpty = 0;
            int lostOtherScene = 0;
            int lostEarlierSpaceCenter = 0;
            int followupSwaps = 0;
            for (int i = 0; i < entries.Length; i++)
            {
                Entry entry = entries[i];
                int delayFrames = Math.Min(entry.Placement, StockMarkerPlacementDelayFrames);
                int signalFrame = entry.Placement - delayFrames;
                List<Swap> schedule = ScheduleSwaps(swaps, i, signalFrame, entry.Frames);
                outputLines[i] = RunEntry(entry.Frames, delayFrames, signalFrame, schedule);

                swapCount += schedule.Count;
                if (schedule.Count == 0)
                    linesWithoutSwap++;
                foreach (Swap swap in schedule)
                {
                    if (swap.Frame < signalFrame)
                        swapsBeforeSignal++;
                    else if (swap.Frame <= entry.Placement)
                        swapsInMarkerWindow++;
                    else
                        swapsAfterPlacement++;

                    switch (swap.HandOver)
                    {
                        case HandOver.Nothing:
                            lostEmpty++;
                            break;
                        case HandOver.EarlierEditorLoad:
                            lostOtherScene++;
                            break;
                        case HandOver.EarlierSpaceCenterLoad:
                            lostEarlierSpaceCenter++;
                            break;
                        case HandOver.Snapshot:
                            followupSwaps++;
                            break;
                    }
                }
            }

            string summary = "lines=" + Text(entries.Length);
            if (swaps == GenerationSwaps.Reload)
            {
                summary += " swaps_before_signal=" + Text(swapsBeforeSignal) + " swaps_in_marker_window=" + Text(swapsInMarkerWindow)
                    + " swaps_after_placement=" + Text(swapsAfterPlacement) + " lines_without_swap=" + Text(linesWithoutSwap);
            }
            else if (swaps == GenerationSwaps.Legacy)
                summary += " legacy_swaps=" + Text(swapCount);
            else if (swaps == GenerationSwaps.Lost)
            {
                summary += " lost_empty=" + Text(lostEmpty) + " lost_other_scene=" + Text(lostOtherScene)
                    + " lost_earlier_space_center=" + Text(lostEarlierSpaceCenter) + " followup_swaps=" + Text(followupSwaps);
            }

            error = null;
            return new AdapterRun(outputLines, summary);
        }

        private static List<Swap> ScheduleSwaps(GenerationSwaps swaps, int lineIndex, int signalFrame, int frames)
        {
            List<Swap> schedule = new List<Swap>();
            if (swaps == GenerationSwaps.Reload)
            {
                int first = lineIndex % (frames + 1);
                if (first < frames)
                {
                    bool firstAfterEvents = lineIndex / (frames + 1) % 2 == 1;
                    schedule.Add(new Swap(first, firstAfterEvents ? SwapPoint.AfterEvents : SwapPoint.BeforeEvents));
                    int second = first + lineIndex / 3 % 4;
                    if (second < frames)
                        schedule.Add(new Swap(second, firstAfterEvents ? SwapPoint.BeforeEvents : SwapPoint.AfterEvents));
                }
            }
            else if (swaps == GenerationSwaps.Legacy)
            {
                int frame = lineIndex % (signalFrame + 1);
                if (frame < frames)
                    schedule.Add(new Swap(frame, SwapPoint.BetweenEvents, HandOver.LegacyKeys));
            }
            else if (swaps == GenerationSwaps.Lost)
            {
                int first = lineIndex % (signalFrame + 1);
                if (first < frames)
                {
                    HandOver lost = lineIndex % 3 == 0 ? HandOver.Nothing
                        : lineIndex % 3 == 1 ? HandOver.EarlierEditorLoad
                        : HandOver.EarlierSpaceCenterLoad;
                    schedule.Add(new Swap(first, SwapPoint.BetweenEvents, lost));
                    int second = first + 1 + lineIndex / 3 % 4;
                    if (second < frames)
                        schedule.Add(new Swap(second, lineIndex / 12 % 2 == 0 ? SwapPoint.BeforeEvents : SwapPoint.AfterEvents));
                }
            }
            return schedule;
        }

        private static string RunEntry(int frames, int delayFrames, int signalFrame, List<Swap> schedule)
        {
            int now = 0;
            bool stockSceneReady = true;
            Func<int> currentFrame = () => now;
            Func<bool> readStockSceneReady = () => stockSceneReady;

            Generation StartGeneration(string carry) => Generation.Start(currentFrame, delayFrames, readStockSceneReady, carry);

            void RequestScene(GameScenes scene)
            {
                stockSceneReady = false;
                GameEvents.onGameSceneLoadRequested.Fire(scene);
            }

            void RaiseGuiReady(GameScenes scene)
            {
                stockSceneReady = true;
                GameEvents.onLevelWasLoadedGUIReady.Fire(scene);
            }

            string StateAfterEarlierLoad(GameScenes scene)
            {
                now = -100;
                Generation earlier = StartGeneration(null);
                RequestScene(scene);
                RaiseGuiReady(scene);
                string carry = earlier.Stop(legacyKeysOnly: false);
                now = 0;
                return carry;
            }

            // What a reload that loses the old state passes on. An earlier load is run before the entry's first generation
            // starts, so that its events reach no other generation.
            string replacementCarry = null;
            foreach (Swap swap in schedule)
            {
                switch (swap.HandOver)
                {
                    case HandOver.Nothing:
                        replacementCarry = "";
                        break;
                    case HandOver.EarlierEditorLoad:
                        replacementCarry = StateAfterEarlierLoad(GameScenes.EDITOR);
                        break;
                    case HandOver.EarlierSpaceCenterLoad:
                        replacementCarry = StateAfterEarlierLoad(GameScenes.SPACECENTER);
                        break;
                }
            }

            Generation generation = StartGeneration(null);

            void ReloadAt(int frame, SwapPoint point)
            {
                foreach (Swap swap in schedule)
                {
                    if (swap.Frame == frame && swap.Point == point)
                    {
                        string stopped = generation.Stop(swap.HandOver == HandOver.LegacyKeys);
                        bool passesStopResult = swap.HandOver == HandOver.Snapshot || swap.HandOver == HandOver.LegacyKeys;
                        generation = StartGeneration(passesStopResult ? stopped : replacementCarry);
                    }
                }
            }

            string[] flags = new string[frames];
            for (int i = 0; i < frames; i++)
            {
                now = i;
                ReloadAt(i, SwapPoint.BeforeEvents);
                if (i == 0)
                    RequestScene(GameScenes.SPACECENTER);
                ReloadAt(i, SwapPoint.BetweenEvents);
                if (i == signalFrame)
                    RaiseGuiReady(GameScenes.SPACECENTER);
                ReloadAt(i, SwapPoint.AfterEvents);
                flags[i] = generation.Session.BlockReason() != null ? "1" : "0";
            }

            generation.Release();
            return string.Join(",", flags);
        }

        private static bool TryParseEntry(string line, out Entry entry)
        {
            string[] fields = line.Split(' ');
            if (fields.Length == 2
                && int.TryParse(fields[0], NumberStyles.None, CultureInfo.InvariantCulture, out int placement)
                && int.TryParse(fields[1], NumberStyles.None, CultureInfo.InvariantCulture, out int frames))
            {
                entry = new Entry(placement, frames);
                return true;
            }
            entry = default;
            return false;
        }

        private static string Text(int number) => number.ToString(CultureInfo.InvariantCulture);

        private static List<string> SplitLines(string text)
        {
            List<string> lines = new List<string>(text.Split('\n'));
            if (lines.Count > 0 && lines[lines.Count - 1].Length == 0)
                lines.RemoveAt(lines.Count - 1);
            for (int i = 0; i < lines.Count; i++)
                lines[i] = lines[i].TrimEnd('\r');
            return lines;
        }

        private readonly struct Entry
        {
            public Entry(int placement, int frames)
            {
                Placement = placement;
                Frames = frames;
            }

            public int Placement { get; }
            public int Frames { get; }
        }

        /// <summary>Where in a frame a reload happens, relative to the load request and the GUI-ready signal.</summary>
        private enum SwapPoint
        {
            BeforeEvents,
            BetweenEvents,
            AfterEvents,
        }

        /// <summary>What a reload passes to the new generation.</summary>
        private enum HandOver
        {
            /// <summary>Everything Snapshot() returns.</summary>
            Snapshot,

            /// <summary>Only the id, loading and requested_scene keys.</summary>
            LegacyKeys,

            /// <summary>The empty string, which the loader passes when the old generation's Stop throws.</summary>
            Nothing,

            /// <summary>The state of a generation that finished an editor load earlier.</summary>
            EarlierEditorLoad,

            /// <summary>The state of a generation that finished a space center load earlier.</summary>
            EarlierSpaceCenterLoad,
        }

        private readonly struct Swap
        {
            public Swap(int frame, SwapPoint point, HandOver handOver = HandOver.Snapshot)
            {
                Frame = frame;
                Point = point;
                HandOver = handOver;
            }

            public int Frame { get; }
            public SwapPoint Point { get; }
            public HandOver HandOver { get; }
        }

        /// <summary>A FlightSession with its event hooks, handed over the way LogicEntry's Stop and Start do it.</summary>
        private sealed class Generation
        {
            private readonly Subscriptions subscriptions;

            private Generation(FlightSession session, Subscriptions subscriptions)
            {
                Session = session;
                this.subscriptions = subscriptions;
            }

            public FlightSession Session { get; }

            public static Generation Start(Func<int> currentFrame, int delayFrames, Func<bool> readStockSceneReady, string carry)
            {
                FlightSession session = delayFrames == StockMarkerPlacementDelayFrames
                    ? new FlightSession(currentFrame, readStockSceneReady: readStockSceneReady)
                    : new FlightSession(currentFrame, delayFrames, readStockSceneReady);
                if (carry != null)
                    session.Restore(Json.ParseObject(carry).Obj("session"));
                Subscriptions subscriptions = new Subscriptions(Console.Error.WriteLine);
                session.Hook(subscriptions, null);
                return new Generation(session, subscriptions);
            }

            /// <summary>Releases the hooks and returns the state for the next generation.</summary>
            public string Stop(bool legacyKeysOnly)
            {
                Dictionary<string, object> snapshot = Session.Snapshot();
                if (legacyKeysOnly)
                {
                    Dictionary<string, object> legacy = new Dictionary<string, object>();
                    foreach (string key in LegacySnapshotKeys)
                        legacy[key] = snapshot[key];
                    snapshot = legacy;
                }
                string carry = Json.Write(new Dictionary<string, object> { ["session"] = snapshot });
                Release();
                return carry;
            }

            public void Release() => subscriptions.ReleaseAll();
        }
    }
}
