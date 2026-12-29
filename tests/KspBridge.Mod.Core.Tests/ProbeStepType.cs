using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Core.Tests
{
    /// <summary>What one probe step was asked to do, and what it does when asked.</summary>
    internal sealed class Probe
    {
        public int Begins;
        public int Judges;
        public int Controls;
        public readonly List<Vessel> BeginVessels = new List<Vessel>();
        public readonly List<Vessel> ControlVessels = new List<Vessel>();
        public bool Done;
        public bool Fail;
        public Action<StepContext> OnBegin;
    }

    /// <summary>A step "probe" whose params.id picks the probe it reports to; it runs until the probe says otherwise.</summary>
    internal sealed class ProbeStepType : IStepType
    {
        private readonly Dictionary<string, Probe> probes = new Dictionary<string, Probe>();

        public Probe this[string id]
        {
            get
            {
                if (!probes.TryGetValue(id, out Probe probe))
                    probes[id] = probe = new Probe();
                return probe;
            }
        }

        public string Name => "probe";

        public string Describe() => "test step";

        public IStepRun Create(Dictionary<string, object> parameters) => new Run(this[(string)parameters["id"]]);

        public static string Step(string id, string extra = "") => "{\"type\":\"probe\",\"params\":{\"id\":\"" + id + "\"}" + extra + "}";

        /// <summary>A plan of the given steps; part_id and start are left out when not given.</summary>
        public static Dictionary<string, object> Plan(uint? partId, uint? separatedFrom, params string[] steps)
            => Json.ParseObject("{\"steps\":[" + string.Join(",", steps) + "]"
                + (partId.HasValue ? ",\"part_id\":" + partId : "")
                + (separatedFrom.HasValue ? ",\"start\":{\"separated_from\":" + separatedFrom + "}" : "")
                + "}");

        private sealed class Run : IStepRun
        {
            private readonly Probe probe;

            public Run(Probe probe) => this.probe = probe;

            public void Begin(StepContext context)
            {
                probe.Begins++;
                probe.BeginVessels.Add(context.Vessel);
                probe.OnBegin?.Invoke(context);
            }

            public StepResult Judge(StepContext context)
            {
                probe.Judges++;
                if (probe.Fail)
                    return StepResult.Failed("probe failure");
                return probe.Done ? StepResult.Done : StepResult.Running;
            }

            public void Control(FlightCtrlState state, StepContext context)
            {
                probe.Controls++;
                probe.ControlVessels.Add(context.Vessel);
            }

            public void End(string reason)
            {
            }
        }
    }
}
