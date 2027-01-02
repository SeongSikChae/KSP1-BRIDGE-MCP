using System.Collections.Generic;

namespace KspBridge.Mod.Core.Tests
{
    internal sealed class FakePlanVessel : IPlanVessel
    {
        public uint Id { get; set; }
        public string Name { get; set; }
        public Vessel Vessel { get; set; }
        public bool Controllable { get; set; } = true;
        public double? OutOfRangeDistanceM { get; set; }
        public bool OnRails { get; set; }
    }

    /// <summary>Vessels and the parts on them, moved and destroyed by the test. No game object is made.</summary>
    internal sealed class FakePlanWorld : IPlanWorld
    {
        private readonly Dictionary<uint, FakePlanVessel> parts = new Dictionary<uint, FakePlanVessel>();
        private uint nextId = 2;

        public FakePlanWorld() => Active = new FakePlanVessel { Id = 1, Name = "active" };

        public FakePlanVessel Active { get; set; }

        public bool RailsWarp { get; set; }

        public FakePlanVessel AddVessel(string name, params uint[] partIds)
        {
            FakePlanVessel vessel = new FakePlanVessel { Id = nextId++, Name = name };
            MoveParts(vessel, partIds);
            return vessel;
        }

        /// <summary>A separation or a coupling: the parts are on this vessel from now on.</summary>
        public void MoveParts(FakePlanVessel vessel, params uint[] partIds)
        {
            foreach (uint partId in partIds)
                parts[partId] = vessel;
        }

        public void DestroyPart(uint partId) => parts.Remove(partId);

        public IPlanVessel FindByPart(uint partId) => parts.TryGetValue(partId, out FakePlanVessel vessel) ? vessel : null;

        IPlanVessel IPlanWorld.Active => Active;
    }
}
