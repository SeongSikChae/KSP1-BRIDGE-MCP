using System;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Tower.Tests
{
    /// <summary>
    /// A game whose parts, their vessels, what each tower measures and what the arms reach are set by the test; it counts
    /// what is built, moved, joined and destroyed. The ground of each site has its own altitude.
    /// </summary>
    internal sealed class FakeTowerWorld : ITowerWorld
    {
        private readonly List<Structure> structures = new List<Structure>();
        private readonly Dictionary<uint, uint> vesselOfPart = new Dictionary<uint, uint>();
        private readonly Dictionary<uint, string> vesselNames = new Dictionary<uint, string>();
        private readonly HashSet<uint> unloaded = new HashSet<uint>();
        private readonly Dictionary<(int Tower, uint Part), CatchMeasure> measures =
            new Dictionary<(int Tower, uint Part), CatchMeasure>();

        /// <summary>A tower number whose tower cannot be built.</summary>
        public int? FailingTower { get; set; }

        public int StandingCount => structures.Count(s => !s.IsDestroyed);

        public int DestroyCount => structures.Sum(s => s.DestroyCount);

        /// <summary>The joints that hold a part now.</summary>
        public int LiveJointCount => structures.Sum(s => s.Joints.Count(j => !j.IsDisposed));

        public static double GroundAltitudeOf(int tower) => tower == 1 ? 64.5 : 71.25;

        public int BuildCount(int tower) => structures.Count(s => s.Tower == tower);

        /// <summary>The structure of the tower built last with that number.</summary>
        public Structure Tower(int tower) => structures.Last(s => s.Tower == tower);

        /// <summary>A loaded vessel with one part, or the part moved to another vessel.</summary>
        public void AddPart(uint partId, uint vesselId, string vesselName)
        {
            vesselOfPart[partId] = vesselId;
            vesselNames[vesselId] = vesselName;
        }

        /// <summary>The vessel stays listed, its parts are not found any more.</summary>
        public void Unload(uint vesselId) => unloaded.Add(vesselId);

        public void Load(uint vesselId) => unloaded.Remove(vesselId);

        /// <summary>What the tower measures on the part from now on; a part never set is far above and aside.</summary>
        public void Measure(int tower, uint partId, double height, double offset = 0, double speed = 1, double tilt = 0)
            => measures[(tower, partId)] = new CatchMeasure(height, offset, speed, tilt);

        public ITowerStructure Build(TowerSite site)
        {
            if (site.Number == FailingTower)
                throw new InvalidOperationException("cannot build tower " + site.Number);
            Structure structure = new Structure(this, site.Number);
            structures.Add(structure);
            return structure;
        }

        public bool TryGetVesselId(uint partId, out uint vesselId)
            => vesselOfPart.TryGetValue(partId, out vesselId) && !unloaded.Contains(vesselId);

        public string VesselName(uint vesselId) => vesselNames.TryGetValue(vesselId, out string name) ? name : null;

        internal sealed class Joint : IDisposable
        {
            public Joint(uint partId) => PartId = partId;

            public uint PartId { get; }
            public bool IsDisposed { get; private set; }

            public void Dispose() => IsDisposed = true;
        }

        internal sealed class Structure : ITowerStructure
        {
            /// <summary>A gap an arm closes in one step.</summary>
            private const double TouchingGapM = 0.02;

            private readonly FakeTowerWorld world;
            private readonly HashSet<ArmSide> reaching = new HashSet<ArmSide>();

            public Structure(FakeTowerWorld world, int tower)
            {
                this.world = world;
                Tower = tower;
            }

            public int Tower { get; }
            public int DestroyCount { get; private set; }
            public bool IsDestroyed => DestroyCount > 0;
            public double GroundAltitudeM => GroundAltitudeOf(Tower);
            public double CatchAltitudeM => GroundAltitudeOf(Tower) + TowerSite.CatchHeightM;
            public List<Joint> Joints { get; } = new List<Joint>();

            /// <summary>How often an arm was moved.</summary>
            public int ArmMoveCount { get; private set; }

            public double LeftFaceM { get; private set; } = ArmMotion.OpenFaceM;
            public double RightFaceM { get; private set; } = ArmMotion.OpenFaceM;

            /// <summary>The arm meets the vessel on its next closing step.</summary>
            public void Reach(params ArmSide[] sides) => reaching.UnionWith(sides);

            public void ReachBoth() => Reach(ArmSide.Left, ArmSide.Right);

            public bool TryMeasure(uint partId, out CatchMeasure measure)
            {
                if (!world.measures.TryGetValue((Tower, partId), out measure))
                    measure = new CatchMeasure(500, 400, 0, 0);
                return world.TryGetVesselId(partId, out _);
            }

            public void PlaceArm(ArmSide side, double faceM)
            {
                ArmMoveCount++;
                if (side == ArmSide.Left)
                    LeftFaceM = faceM;
                else
                    RightFaceM = faceM;
            }

            public double? ArmGap(ArmSide side, uint partId) => reaching.Contains(side) ? TouchingGapM : (double?)null;

            public IDisposable Join(uint partId)
            {
                Joint joint = new Joint(partId);
                Joints.Add(joint);
                return joint;
            }

            public void Destroy() => DestroyCount++;
        }
    }
}
