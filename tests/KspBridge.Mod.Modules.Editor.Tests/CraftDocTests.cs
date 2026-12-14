using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;

namespace KspBridge.Mod.Modules.Editor.Tests
{
    [TestClass]
    public sealed class CraftDocTests
    {
        // ---- builders ----

        private static string AttN(string id, Vec3 pos, Vec3 dir, string other = "Null", uint otherId = 0)
            => id + "," + other + "_" + otherId + "_" + Geo.Format(pos, "|") + "_" + Geo.Format(dir, "|") + "_" + Geo.Format(pos, "|") + "_" + Geo.Format(dir, "|");

        /// <summary>Stack part with top/bottom nodes at ±half (or the given nodes).</summary>
        private static CfgNode Part(string name, uint id, Vec3 pos, double half = 1, params string[] extraAttN)
        {
            CfgNode p = new CfgNode("PART");
            p.AddValue("part", name + "_" + id);
            p.AddValue("partName", "Part");
            p.AddValue("pos", Geo.Format(pos));
            p.AddValue("attPos", "0,0,0");
            p.AddValue("attPos0", Geo.Format(pos));
            p.AddValue("rot", "0,0,0,1");
            p.AddValue("attRot", "0,0,0,1");
            p.AddValue("attRot0", "0,0,0,1");
            p.AddValue("mir", "1,1,1");
            p.AddValue("symMethod", "Radial");
            p.AddValue("istg", "-1");
            p.AddValue("dstg", "0");
            p.AddValue("sidx", "-1");
            p.AddValue("attm", "0");
            if (half > 0)
            {
                p.AddValue("attN", AttN("top", new Vec3(0, half, 0), Vec3.Up));
                p.AddValue("attN", AttN("bottom", new Vec3(0, -half, 0), -Vec3.Up));
            }
            foreach (string a in extraAttN)
                p.AddValue("attN", a);
            return p;
        }

        private static void Stack(CfgNode parent, string parentNode, CfgNode child, string childNode)
        {
            uint pid = CraftDoc.IdOf(parent), cid = CraftDoc.IdOf(child);
            parent.AddValue("link", CraftDoc.NameOf(child) + "_" + cid);
            SetNode(parent, parentNode, CraftDoc.NameOf(child), cid);
            SetNode(child, childNode, CraftDoc.NameOf(parent), pid);
        }

        private static void SetNode(CfgNode part, string nodeId, string other, uint otherId)
        {
            List<CraftDoc.AttN> nodes = CraftDoc.AttNs(part);
            CraftDoc.AttN n = nodes.First(x => x.NodeId == nodeId);
            n.PartName = other;
            n.PartId = otherId;
            part.SetValues("attN", nodes.Select(x => x.ToString()));
        }

        private static void Surface(CfgNode parent, CfgNode child)
        {
            parent.AddValue("link", CraftDoc.NameOf(child) + "_" + CraftDoc.IdOf(child));
            child.SetValue("attm", "1");
            child.SetValue("srfN", "srfAttach," + CraftDoc.NameOf(parent) + "_" + CraftDoc.IdOf(parent) + ",,0|0|0,1|0|0,0|0|0");
        }

        private static void Sym(params CfgNode[] group)
        {
            foreach (CfgNode p in group)
                p.SetValues("sym", group.Where(o => o != p).Select(o => CraftDoc.NameOf(o) + "_" + CraftDoc.IdOf(o)));
        }

        private static CfgNode Craft(params CfgNode[] parts)
        {
            CfgNode c = new CfgNode("");
            c.AddValue("ship", "test");
            c.AddValue("type", "VAB");
            foreach (CfgNode p in parts)
                c.AddNode(p);
            return c;
        }

        private static readonly Dictionary<string, PartRules> Kinds = new Dictionary<string, PartRules>
        {
            ["pod"] = new PartRules { AllowRoot = true, AcceptsSurface = true },
            ["tank"] = new PartRules { AllowRoot = true, AcceptsSurface = true, CanSurfaceAttach = false },
            ["noSurface"] = new PartRules { AllowRoot = true, AcceptsSurface = false },
            ["radial"] = new PartRules { AllowRoot = false, AcceptsSurface = true, CanSurfaceAttach = true },
        };

        private static CraftDoc Doc(CfgNode craft, params uint[] stagedIds)
        {
            Dictionary<uint, bool> staged = craft.GetNodes("PART").ToDictionary(CraftDoc.IdOf, p => stagedIds.Contains(CraftDoc.IdOf(p)));
            return new CraftDoc(craft, name => Kinds.TryGetValue(name, out PartRules r) ? r : new PartRules(), staged);
        }

        private static PartTemplate Template(string name, double half = 1, PartRules rules = null, bool surfaceNode = false, Vec3? surfaceDirection = null)
        {
            CfgNode node = Part(name, 0, Vec3.Zero, half);
            node.AddNode(new CfgNode("MODULE"));
            node.GetNode("MODULE").AddValue("name", "ModuleTest");
            return new PartTemplate
            {
                Name = name,
                Node = node,
                Rules = rules ?? new PartRules { AllowRoot = true, AcceptsSurface = true, CanSurfaceAttach = surfaceNode },
                SurfaceNode = surfaceNode ? new NodeDef("srfAttach", new Vec3(-0.1, 0, 0), surfaceDirection ?? Vec3.Right) : (NodeDef?)null,
            };
        }

        private static string Text(CfgNode n)
        {
            StringBuilder b = new StringBuilder();
            Write(n, b, 0);
            return b.ToString();
        }

        private static void Write(CfgNode n, StringBuilder b, int depth)
        {
            b.Append(' ', depth).Append(n.Name).Append('{').AppendLine();
            foreach (KeyValuePair<string, string> v in n.Values)
                b.Append(' ', depth + 1).Append(v.Key).Append('=').Append(v.Value).AppendLine();
            foreach (CfgNode c in n.Nodes)
                Write(c, b, depth + 1);
            b.Append(' ', depth).Append('}').AppendLine();
        }

        private static void Refused(CfgNode craft, System.Action edit)
        {
            string before = Text(craft);
            Assert.ThrowsExactly<BridgeException>(edit);
            Assert.AreEqual(before, Text(craft), "a refused edit leaves the craft unchanged");
        }

        private static Pose PoseOf(CraftDoc doc, uint id) => CraftDoc.PoseOf(doc.Find(id));

        // ---- root ----

        [TestMethod]
        public void PlaceRoot_EmptyShipOnly()
        {
            CfgNode craft = Craft();
            CraftDoc doc = Doc(craft);
            EditOutcome o = doc.PlaceRoot(Template("pod"), new Vec3(0, 15, 0), null);
            Assert.AreEqual(1, doc.PartCount);
            Assert.AreEqual(o.Added[0], CraftDoc.IdOf(doc.Root));
            Assert.IsNull(doc.IntegrityError());
            Refused(craft, () => doc.PlaceRoot(Template("pod"), Vec3.Zero, null));
        }

        [TestMethod]
        public void PlaceRoot_RefusesPartThatCannotBeRoot()
        {
            CfgNode craft = Craft();
            Refused(craft, () => Doc(craft).PlaceRoot(Template("radial", rules: new PartRules { AllowRoot = false }), Vec3.Zero, null));
        }

        // ---- node attach ----

        [TestMethod]
        public void AttachNode_TankUnderPod()
        {
            CfgNode craft = Craft(Part("pod", 1, new Vec3(0, 10, 0), 0.5));
            CraftDoc doc = Doc(craft);
            uint tank = doc.AttachNode(1, "bottom", Template("tank", 1), null, null).Added.Single();
            PartRelation r = doc.Relations()[tank];
            Assert.AreEqual(1u, r.Parent);
            Assert.AreEqual("stack", r.Attach);
            Assert.AreEqual("bottom", r.ParentNode);
            Assert.AreEqual("top", r.Node);
            AttachMathTests.Near(new Vec3(0, 8.5, 0), PoseOf(doc, tank).Position);
            Assert.IsNull(doc.IntegrityError());
            Assert.AreEqual("ModuleTest", doc.Find(tank).GetNode("MODULE").GetValue("name"), "template modules kept");
        }

        [TestMethod]
        public void AttachNode_RefusesUsedMissingNodeOrNodelessPart()
        {
            CfgNode craft = Craft(Part("pod", 1, Vec3.Zero, 0.5));
            CraftDoc doc = Doc(craft);
            doc.AttachNode(1, "bottom", Template("tank"), null, null);
            Refused(craft, () => doc.AttachNode(1, "bottom", Template("tank"), null, null));
            Refused(craft, () => doc.AttachNode(1, "side", Template("tank"), null, null));
            Refused(craft, () => doc.AttachNode(1, "top", Template("tank", half: 0), null, null));
            Refused(craft, () => doc.AttachNode(1, "top", Template("tank"), "nope", null));
            Refused(craft, () => doc.AttachNode(99, "top", Template("tank"), null, null));
        }

        [TestMethod]
        public void AttachNode_ToSymmetryGroup_AttachesToEveryPartner()
        {
            CfgNode tank = Part("tank", 1, Vec3.Zero);
            CfgNode a = Part("radial", 2, new Vec3(1, 0, 0), 0.5);
            CfgNode b = Part("radial", 3, new Vec3(-1, 0, 0), 0.5);
            b.SetValue("rot", Geo.Format(Quat.AngleAxis(180, Vec3.Up)));
            Surface(tank, a);
            Surface(tank, b);
            Sym(a, b);
            CfgNode craft = Craft(tank, a, b);
            CraftDoc doc = Doc(craft);
            List<uint> added = doc.AttachNode(2, "bottom", Template("tank"), null, null).Added;
            Assert.AreEqual(2, added.Count);
            Dictionary<uint, PartRelation> rel = doc.Relations();
            CollectionAssert.AreEquivalent(new[] { 2u, 3u }, added.Select(x => rel[x].Parent.Value).ToArray());
            CollectionAssert.AreEqual(new[] { added[1] }, rel[added[0]].Symmetry);
            Assert.IsNull(doc.IntegrityError());
        }

        // ---- surface attach ----

        [TestMethod]
        public void AttachSurface_RadialThree_FormsSymmetryGroup()
        {
            CfgNode craft = Craft(Part("tank", 1, Vec3.Zero));
            CraftDoc doc = Doc(craft);
            List<SurfaceHit> hits = AttachMath.RadialAngles(0, 3)
                .Select(a => { (Vec3 o, Vec3 d) = AttachMath.SurfaceProbe(new Pose(Vec3.Zero, Quat.Identity), 0, a, 10); return new SurfaceHit(o + d * 9.375, -d, -d); })
                .ToList();
            List<uint> added = doc.AttachSurface(1, Template("radial", surfaceNode: true), hits, 3, null).Added;
            Assert.AreEqual(3, added.Count);
            Dictionary<uint, PartRelation> rel = doc.Relations();
            foreach (uint id in added)
            {
                Assert.AreEqual("surface", rel[id].Attach);
                Assert.AreEqual(1u, rel[id].Parent);
                Assert.AreEqual(2, rel[id].Symmetry.Count);
            }
            Vec3[] p = added.Select(id => PoseOf(doc, id).Position).ToArray();
            double side = (p[0] - p[1]).Length;
            Assert.IsTrue(side > 0.1, "spread around the axis");
            Assert.AreEqual(side, (p[1] - p[2]).Length, 1e-4, "evenly spaced");
            Assert.AreEqual(side, (p[2] - p[0]).Length, 1e-4, "evenly spaced");
            Assert.IsNull(doc.IntegrityError());
        }

        [TestMethod]
        public void AttachSurface_RefusesWrongTargetOrPart()
        {
            CfgNode craft = Craft(Part("noSurface", 1, Vec3.Zero));
            SurfaceHit[] hit = { new SurfaceHit(new Vec3(1, 0, 0), Vec3.Right, Vec3.Right) };
            Refused(craft, () => Doc(craft).AttachSurface(1, Template("radial", surfaceNode: true), hit, 1, null));
            CfgNode craft2 = Craft(Part("tank", 1, Vec3.Zero));
            Refused(craft2, () => Doc(craft2).AttachSurface(1, Template("tank"), hit, 1, null));
            Refused(craft2, () => Doc(craft2).AttachSurface(1, Template("radial", surfaceNode: true), hit, 9, null));
        }

        [TestMethod]
        public void AttachSurface_OnSymmetryGroup_CopiesToPartnersAndRefusesMoreSymmetry()
        {
            CfgNode tank = Part("tank", 1, Vec3.Zero);
            CfgNode a = Part("radial", 2, new Vec3(1.5, 0, 0));
            CfgNode b = Part("radial", 3, new Vec3(-1.5, 0, 0));
            b.SetValue("rot", Geo.Format(Quat.AngleAxis(180, Vec3.Up)));
            Surface(tank, a);
            Surface(tank, b);
            Sym(a, b);
            CfgNode craft = Craft(tank, a, b);
            CraftDoc doc = Doc(craft);
            SurfaceHit hit = new SurfaceHit(new Vec3(2, 0.3, 0), Vec3.Right, Vec3.Right);
            Refused(craft, () => doc.AttachSurface(2, Template("radial", surfaceNode: true), new[] { hit }, 2, null));
            List<uint> added = doc.AttachSurface(2, Template("radial", surfaceNode: true), new[] { hit }, 1, null).Added;
            Assert.AreEqual(2, added.Count);
            Pose onA = PoseOf(doc, added[0]);
            Pose onB = PoseOf(doc, added[1]);
            AttachMathTests.Near(new Vec3(-onA.Position.X, onA.Position.Y, -onA.Position.Z), onB.Position, "partner copy turned 180° about the axis");
            Assert.AreEqual(3u, doc.Relations()[added[1]].Parent);
        }

        /// <summary>A hit <paramref name="radius"/> m from the target's axis on the probe ray at height 0 and <paramref name="angle"/>.</summary>
        private static SurfaceHit ProbeHit(Pose target, double angle, double radius, Vec3 normal)
        {
            (Vec3 o, Vec3 d) = AttachMath.SurfaceProbe(target, 0, angle, 10);
            return new SurfaceHit(o + d * (10 - radius), normal, -d);
        }

        /// <summary>The part-local direction the surface formula turns onto the normal, LookRotation(node, up)⁻¹ · +Z, in world space.</summary>
        private static Vec3 AttachDirection(Pose part, Vec3 nodeDirection)
            => part.Rotation * (Quat.LookRotation(nodeDirection, Vec3.Up).Inverse * Vec3.Forward);

        private static CraftDoc TankAt(Quat rotation)
        {
            CfgNode tank = Part("tank", 1, new Vec3(0.3, 5, -0.2));
            tank.SetValue("rot", Geo.Format(rotation));
            return Doc(Craft(tank));
        }

        /// <summary>Each copy k is the original turned k × 360/n° about the target's up axis.</summary>
        private static void CopiesAreOriginalTurned(CraftDoc doc, List<uint> added, string what)
        {
            Pose target = PoseOf(doc, 1);
            Vec3 up = (target.Rotation * Vec3.Up).Normalized;
            Pose original = PoseOf(doc, added[0]);
            for (int k = 1; k < added.Count; k++)
            {
                Quat turn = Quat.AngleAxis(k * 360.0 / added.Count, up);
                Pose copy = PoseOf(doc, added[k]);
                AttachMathTests.Near(target.Position + turn * (original.Position - target.Position), copy.Position, what + " copy " + k + " pos");
                AttachMathTests.Near(turn * original.Rotation, copy.Rotation, what + " copy " + k + " rot");
            }
        }

        [TestMethod]
        [DataRow(0.0, 0.0, 0.0)]
        [DataRow(10.0, 30.0, 5.0)]
        public void AttachSurface_RadialFour_CopiesAreOriginalTurned(double ex, double ey, double ez)
        {
            foreach (int n in new[] { 4, 3 })
            {
                CraftDoc doc = TankAt(Quat.Euler(ex, ey, ez));
                Pose target = PoseOf(doc, 1);
                List<SurfaceHit> hits = AttachMath.RadialAngles(20, n)
                    .Select(a => ProbeHit(target, a, 0.625, AttachMathTests.Outward(target.Rotation, a)))
                    .ToList();
                List<uint> added = doc.AttachSurface(1, Template("radial", surfaceNode: true), hits, n, null).Added;
                Assert.AreEqual(n, added.Count);
                CopiesAreOriginalTurned(doc, added, "symmetry " + n);
                Assert.IsNull(doc.IntegrityError());
            }
        }

        [TestMethod]
        [DataRow(0.0, 0.0, 0.0)]
        [DataRow(10.0, 30.0, 5.0)]
        public void AttachSurface_RadialFour_VertexNormalsPerAngle_CopiesStillTurned(double ex, double ey, double ez)
        {
            // Each angle's ray hits a different side of a polygon collider: normals turned ±15° about the axis, and the
            // hits at a vertex (0.625 m) or a face center (0.604 m).
            double[] turns = { 15, -15, -15, 15 };
            double[] radii = { 0.625, 0.604, 0.625, 0.604 };
            CraftDoc doc = TankAt(Quat.Euler(ex, ey, ez));
            Pose target = PoseOf(doc, 1);
            List<double> angles = AttachMath.RadialAngles(20, 4);
            List<SurfaceHit> hits = Enumerable.Range(0, 4)
                .Select(k => ProbeHit(target, angles[k], radii[k], AttachMathTests.VertexNormal(target.Rotation, angles[k], turns[k], 0)))
                .ToList();
            List<uint> added = doc.AttachSurface(1, Template("radial", surfaceNode: true), hits, 4, null).Added;
            Assert.AreEqual(4, added.Count);
            CopiesAreOriginalTurned(doc, added, "vertex normals");
        }

        [TestMethod]
        [DataRow(0.0, 0.0, 0.0, 1.0, 0.0, 0.0)]
        [DataRow(0.0, 0.0, 0.0, 0.0, 0.0, -1.0)]
        [DataRow(10.0, 30.0, 5.0, 1.0, 0.0, 0.0)]
        [DataRow(10.0, 30.0, 5.0, 0.0, 0.0, -1.0)]
        public void AttachSurface_VertexNormal_AttachDirectionFacesAngle(double ex, double ey, double ez, double nx, double ny, double nz)
        {
            Vec3 nodeDirection = new Vec3(nx, ny, nz);
            foreach (int n in new[] { 1, 4 })
            {
                CraftDoc doc = TankAt(Quat.Euler(ex, ey, ez));
                Pose target = PoseOf(doc, 1);
                Vec3 up = (target.Rotation * Vec3.Up).Normalized;
                Vec3 normal = AttachMathTests.VertexNormal(target.Rotation, 45, 15, 0.2);
                List<double> angles = AttachMath.RadialAngles(45, n);
                List<SurfaceHit> hits = angles
                    .Select((a, k) => ProbeHit(target, a, 0.625, k == 0 ? normal : AttachMathTests.Outward(target.Rotation, a)))
                    .ToList();
                uint original = doc.AttachSurface(1, Template("radial", surfaceNode: true, surfaceDirection: nodeDirection), hits, n, null).Added[0];
                Vec3 d = AttachDirection(PoseOf(doc, original), nodeDirection);
                Vec3 horizontal = d - Vec3.Dot(d, up) * up;
                string what = "symmetry " + n + ", node " + nodeDirection;
                AttachMathTests.Near(AttachMathTests.Outward(target.Rotation, 45), horizontal.Normalized, what + ": horizontal part faces the angle");
                Assert.AreEqual(Vec3.Dot(normal.Normalized, up), Vec3.Dot(d, up), 1e-5, what + ": tilt of the hit normal kept");
            }
        }

        /// <summary>Tank with a radial pair a (id 2) and b (id 3) turned 180° from a about the tank's axis.</summary>
        private static CraftDoc RadialPair(Quat aRotation)
        {
            CfgNode tank = Part("tank", 1, Vec3.Zero);
            CfgNode a = Part("radial", 2, new Vec3(1.5, 0, 0));
            CfgNode b = Part("radial", 3, new Vec3(-1.5, 0, 0));
            a.SetValue("rot", Geo.Format(aRotation));
            b.SetValue("rot", Geo.Format(Quat.AngleAxis(180, Vec3.Up) * aRotation));
            Surface(tank, a);
            Surface(tank, b);
            Sym(a, b);
            return Doc(Craft(tank, a, b));
        }

        [TestMethod]
        [DataRow(0.0, 0.0, 0.0, 1.0, 0.0, 0.0)]
        [DataRow(0.0, 0.0, 0.0, 0.0, 0.0, -1.0)]
        [DataRow(10.0, 30.0, 5.0, 1.0, 0.0, 0.0)]
        [DataRow(10.0, 30.0, 5.0, 0.0, 0.0, -1.0)]
        public void AttachSurface_OnSymmetryGroup_FirstPlacementAligned(double ex, double ey, double ez, double nx, double ny, double nz)
        {
            Vec3 nodeDirection = new Vec3(nx, ny, nz);
            CraftDoc doc = RadialPair(Quat.Euler(ex, ey, ez));
            Pose a = PoseOf(doc, 2);
            Vec3 up = (a.Rotation * Vec3.Up).Normalized;
            Vec3 normal = AttachMathTests.VertexNormal(a.Rotation, 45, 15, 0.2);
            SurfaceHit hit = ProbeHit(a, 45, 0.625, normal);
            List<uint> added = doc.AttachSurface(2, Template("radial", surfaceNode: true, surfaceDirection: nodeDirection), new[] { hit }, 1, null).Added;
            Assert.AreEqual(2, added.Count);
            Vec3 d = AttachDirection(PoseOf(doc, added[0]), nodeDirection);
            Vec3 horizontal = d - Vec3.Dot(d, up) * up;
            AttachMathTests.Near(AttachMathTests.Outward(a.Rotation, 45), horizontal.Normalized, "horizontal part faces the angle on a");
            Assert.AreEqual(Vec3.Dot(normal.Normalized, up), Vec3.Dot(d, up), 1e-5, "tilt of the hit normal kept");
        }

        [TestMethod]
        [DataRow(0.0, 0.0, 0.0)]
        [DataRow(10.0, 30.0, 5.0)]
        public void AttachSurface_OnSymmetryGroup_PartnerIsMappedFirstPlacement(double ex, double ey, double ez)
        {
            CraftDoc doc = RadialPair(Quat.Euler(ex, ey, ez));
            Pose a = PoseOf(doc, 2);
            SurfaceHit hit = ProbeHit(a, 45, 0.625, AttachMathTests.VertexNormal(a.Rotation, 45, 15, 0.2));
            List<uint> added = doc.AttachSurface(2, Template("radial", surfaceNode: true), new[] { hit }, 1, null).Added;
            Assert.AreEqual(2, added.Count);
            Assert.AreEqual(3u, doc.Relations()[added[1]].Parent);
            Pose first = PoseOf(doc, added[0]);
            CounterpartMap map = doc.MapBetween(doc.Find(2), doc.Find(3));
            Pose onB = PoseOf(doc, added[1]);
            AttachMathTests.Near(map.MapPoint(first.Position), onB.Position, "partner pos");
            AttachMathTests.Near(map.MapRotation(first.Rotation), onB.Rotation, "partner rot");
        }

        // ---- remove ----

        [TestMethod]
        public void Remove_TakesPartnersAndSubtrees()
        {
            CfgNode tank = Part("tank", 1, Vec3.Zero);
            CfgNode a = Part("radial", 2, new Vec3(1, 0, 0));
            CfgNode b = Part("radial", 3, new Vec3(-1, 0, 0));
            CfgNode below = Part("tank", 4, new Vec3(1, -2, 0));
            Surface(tank, a);
            Surface(tank, b);
            Sym(a, b);
            Stack(a, "bottom", below, "top");
            CfgNode craft = Craft(tank, a, b, below);
            CraftDoc doc = Doc(craft);
            Refused(craft, () => doc.Remove(1));
            EditOutcome o = doc.Remove(2);
            CollectionAssert.AreEqual(new[] { 2u, 3u, 4u }, o.Removed);
            Assert.AreEqual(1, doc.PartCount);
            Assert.AreEqual(0, doc.Find(1).GetValues("link").Count);
            Assert.IsNull(doc.IntegrityError());
        }

        // ---- replace ----

        private static (CfgNode craft, CraftDoc doc) PodTankEngine(params uint[] staged)
        {
            CfgNode pod = Part("pod", 1, new Vec3(0, 10, 0), 0.5);
            CfgNode tank = Part("tank", 2, new Vec3(0, 8.5, 0), 1);
            CfgNode engine = Part("engine", 3, new Vec3(0, 7, 0), 0.5);
            Stack(pod, "bottom", tank, "top");
            Stack(tank, "bottom", engine, "top");
            engine.SetValue("istg", "0");
            engine.SetValue("sidx", "0");
            CfgNode craft = Craft(pod, tank, engine);
            return (craft, Doc(craft, staged));
        }

        [TestMethod]
        public void Replace_LongerTank_KeepsPlaceAndMovesStackChild()
        {
            (CfgNode craft, CraftDoc doc) = PodTankEngine(3);
            EditOutcome o = doc.Replace(2, Template("tank", half: 2));
            uint fresh = o.Added.Single();
            CollectionAssert.AreEqual(new[] { 2u }, o.Removed);
            Assert.AreNotEqual(2u, fresh, "a new id");
            Dictionary<uint, PartRelation> rel = doc.Relations();
            Assert.AreEqual(1u, rel[fresh].Parent);
            Assert.AreEqual("bottom", rel[fresh].ParentNode);
            Assert.AreEqual(fresh, rel[3].Parent);
            Assert.AreEqual("bottom", rel[3].ParentNode);
            AttachMathTests.Near(new Vec3(0, 7.5, 0), PoseOf(doc, fresh).Position, "top node stays under the pod");
            AttachMathTests.Near(new Vec3(0, 5, 0), PoseOf(doc, 3).Position, "engine moved down with the bottom node");
            Assert.IsNull(doc.IntegrityError());
            List<uint> changed = CraftDoc.Changed(new Dictionary<uint, PartRelation>(), rel, o);
            CollectionAssert.Contains(changed, 3u);
        }

        [TestMethod]
        public void Replace_RefusesMissingNodesSurfaceAndRoot()
        {
            (CfgNode craft, CraftDoc doc) = PodTankEngine();
            Refused(craft, () => doc.Replace(2, Template("tank", half: 0)));
            Refused(craft, () => doc.Replace(1, Template("pod", rules: new PartRules { AllowRoot = false })));

            CfgNode tank = Part("tank", 1, Vec3.Zero);
            CfgNode a = Part("radial", 2, new Vec3(1, 0, 0));
            Surface(tank, a);
            CfgNode craft2 = Craft(tank, a);
            Refused(craft2, () => Doc(craft2).Replace(1, Template("noSurface", rules: new PartRules { AllowRoot = true, AcceptsSurface = false })));
            Refused(craft2, () => Doc(craft2).Replace(2, Template("tank")));
        }

        [TestMethod]
        public void Replace_SurfacePartWithOtherNodeDirection_KeepsSurfacePointAndAttachFrame()
        {
            CfgNode tank = Part("tank", 1, Vec3.Zero);
            CfgNode craft = Craft(tank);
            CraftDoc doc = Doc(craft);
            SurfaceHit hit = new SurfaceHit(new Vec3(0.625, 0.2, 0), Vec3.Right, Vec3.Right);
            uint old = doc.AttachSurface(1, Template("radial", surfaceNode: true, surfaceDirection: Vec3.Right), new[] { hit }, 1, null).Added.Single();
            Pose before = PoseOf(doc, old);
            NodeDef oldNode = new NodeDef("srfAttach", new Vec3(-0.1, 0, 0), Vec3.Right);

            PartTemplate panel = Template("radial", surfaceNode: true, surfaceDirection: -Vec3.Forward);
            uint fresh = doc.Replace(old, panel).Added.Single();
            Pose after = PoseOf(doc, fresh);
            NodeDef newNode = panel.SurfaceNode.Value;

            AttachMathTests.Near(before.Position + before.Rotation * oldNode.Position, after.Position + after.Rotation * newNode.Position, "node on the same surface point");
            AttachMathTests.Near(before.Rotation * Quat.LookRotation(oldNode.Direction, Vec3.Up).Inverse,
                after.Rotation * Quat.LookRotation(newNode.Direction, Vec3.Up).Inverse, "same LookRotation(normal, up) frame as the editor formula");
            AttachMathTests.Near(AttachMath.SurfaceAttach(hit.Point, hit.Normal, Quat.Identity, newNode).Rotation, after.Rotation, "as if attached fresh at that point");
        }

        [TestMethod]
        public void Replace_MirrorSurfacePair_PartnerIsReflectionOfNewPart()
        {
            // The editor places a mirror counterpart by reflecting the placed part; computing each member on its own
            // with the surface formula would not give the reflection when the node direction changes.
            CfgNode body = Part("tank", 1, Vec3.Zero);
            CfgNode a = Part("radial", 2, new Vec3(0.6, 0.2, 0.1));
            CfgNode b = Part("radial", 3, new Vec3(-0.6, 0.2, 0.1));
            Quat ra = Quat.AngleAxis(30, Vec3.Up) * Quat.AngleAxis(10, Vec3.Forward);
            a.SetValue("rot", Geo.Format(ra));
            b.SetValue("rot", Geo.Format(AttachMath.MirrorRotation(ra, Vec3.Right)));
            foreach (CfgNode w in new[] { a, b })
                w.SetValue("symMethod", "Mirror");
            b.SetValue("mir", "-1,1,1");
            Surface(body, a);
            Surface(body, b);
            Sym(a, b);
            CraftDoc doc = Doc(Craft(body, a, b));

            EditOutcome o = doc.Replace(2, Template("radial", surfaceNode: true, surfaceDirection: -Vec3.Forward));
            Pose first = PoseOf(doc, o.Added[0]);
            Pose partner = PoseOf(doc, o.Added[1]);
            AttachMathTests.Near(AttachMath.Reflect(first.Position, Vec3.Right), partner.Position, "partner position reflected across x = 0");
            AttachMathTests.Near(AttachMath.MirrorRotation(first.Rotation, Vec3.Right), partner.Rotation, "partner rotation mirrored");
            Assert.IsNull(doc.IntegrityError());
        }

        [TestMethod]
        public void Replace_RelinkedChildrenKeepOffsetOnNewAttachBase()
        {
            (CfgNode craft, CraftDoc doc) = PodTankEngine();
            CfgNode radial = Part("radial", 4, new Vec3(0.7, 8.5, 0));
            Surface(doc.Find(2), radial);
            craft.AddNode(radial);
            doc = Doc(craft);
            doc.Move(3, new Vec3(0.2, 0, 0), new Vec3(0, 30, 0));
            doc.Move(4, new Vec3(0.1, 0.3, 0), new Vec3(0, 0, 15));
            Dictionary<uint, (string pos, string rot)> offsets = new[] { 3u, 4u }.ToDictionary(id => id, id => (doc.Find(id).GetValue("attPos"), doc.Find(id).GetValue("attRot")));

            uint fresh = doc.Replace(2, Template("tank", half: 2)).Added.Single();
            Pose parent = PoseOf(doc, fresh);
            foreach (uint id in new[] { 3u, 4u })
            {
                CfgNode child = doc.Find(id);
                Assert.AreEqual(offsets[id].pos, child.GetValue("attPos"), "offset kept");
                Assert.AreEqual(offsets[id].rot, child.GetValue("attRot"), "offset kept");
                Pose world = PoseOf(doc, id);
                Vec3 localPos = parent.Rotation.Inverse * (world.Position - parent.Position);
                Quat localRot = parent.Rotation.Inverse * world.Rotation;
                Vec3 basePos = Geo.ParseVec(child.GetValue("attPos0"), "attPos0");
                Quat baseRot = Geo.ParseQuat(child.GetValue("attRot0"), "attRot0");
                AttachMathTests.Near(localPos, basePos + Geo.ParseVec(child.GetValue("attPos"), "attPos"), "attPos0 + attPos is the local position under the new part");
                AttachMathTests.Near(localRot, (baseRot * Geo.ParseQuat(child.GetValue("attRot"), "attRot")).Normalized, "attRot0 · attRot is the local rotation");
            }
            Assert.IsNull(doc.IntegrityError());
        }

        [TestMethod]
        public void AttachBaseIsParentLocal_MoveSetsOffsetFromIt()
        {
            CfgNode craft = Craft(Part("pod", 1, new Vec3(0, 10, 0), 0.5));
            CraftDoc doc = Doc(craft);
            uint tank = doc.AttachNode(1, "bottom", Template("tank", 1), null, null).Added.Single();
            CfgNode node = doc.Find(tank);
            AttachMathTests.Near(new Vec3(0, -1.5, 0), Geo.ParseVec(node.GetValue("attPos0"), "attPos0"), "attPos0 is the local position under the pod");
            AttachMathTests.Near(Quat.Identity, Geo.ParseQuat(node.GetValue("attRot0"), "attRot0"));

            doc.Move(tank, new Vec3(0.2, 0, 0), new Vec3(0, 30, 0));
            node = doc.Find(tank);
            AttachMathTests.Near(new Vec3(0.2, 0, 0), Geo.ParseVec(node.GetValue("attPos"), "attPos"), "attPos = local - attPos0");
            AttachMathTests.Near(Quat.Euler(0, 30, 0), Geo.ParseQuat(node.GetValue("attRot"), "attRot"), "attRot = attRot0⁻¹ · local rotation");
            AttachMathTests.Near(new Vec3(0, -1.5, 0), Geo.ParseVec(node.GetValue("attPos0"), "attPos0"), "base unchanged by a move");
        }

        [TestMethod]
        public void Replace_Root_NewPartIsFirst()
        {
            (CfgNode craft, CraftDoc doc) = PodTankEngine();
            uint fresh = doc.Replace(1, Template("pod", half: 0.5)).Added.Single();
            Assert.AreEqual(fresh, CraftDoc.IdOf(doc.PartNodes[0]));
            Assert.AreEqual(fresh, doc.Relations()[2].Parent);
            Assert.IsNull(doc.IntegrityError());
        }

        [TestMethod]
        public void Replace_StageRules()
        {
            // New parts are written as possibly staged; the game decides (checked by Staging.StageMismatch after loading).
            (_, CraftDoc keep) = PodTankEngine(3);
            uint engine = keep.Replace(3, Template("engine", 0.5)).Added.Single();
            Assert.AreEqual(0, keep.StageMap()[engine], "replacing a staged part writes the new part into its stage");

            (_, CraftDoc fresh) = PodTankEngine(3);
            uint tankEngine = fresh.Replace(2, Template("engine", 1)).Added.Single();
            Assert.AreEqual(1, fresh.StageMap()[tankEngine], "replacing an unstaged part writes the new part into a new first stage");
            Assert.AreEqual(0, fresh.StageMap()[3], "other stages keep their order");
        }

        // ---- move ----

        [TestMethod]
        public void Move_RadialPartnerFollows()
        {
            CfgNode tank = Part("tank", 1, Vec3.Zero);
            CfgNode a = Part("radial", 2, new Vec3(1, 0, 0));
            CfgNode b = Part("radial", 3, new Vec3(-1, 0, 0));
            b.SetValue("rot", Geo.Format(Quat.AngleAxis(180, Vec3.Up)));
            Surface(tank, a);
            Surface(tank, b);
            Sym(a, b);
            CfgNode craft = Craft(tank, a, b);
            CraftDoc doc = Doc(craft);
            Refused(craft, () => doc.Move(1, new Vec3(0, 1, 0), null));
            EditOutcome o = doc.Move(2, new Vec3(0.5, 0.5, 0), null);
            AttachMathTests.Near(new Vec3(1.5, 0.5, 0), PoseOf(doc, 2).Position);
            AttachMathTests.Near(new Vec3(-1.5, 0.5, 0), PoseOf(doc, 3).Position, "partner moved outward and up too");
            CollectionAssert.AreEquivalent(new[] { 2u, 3u }, o.Touched.ToArray());
            Assert.AreEqual(1u, doc.Relations()[2].Parent, "attachment kept");
        }

        [TestMethod]
        public void Move_MirrorPartnerReflects()
        {
            CfgNode body = Part("tank", 1, Vec3.Zero);
            CfgNode a = Part("radial", 2, new Vec3(1, 0, 0));
            CfgNode b = Part("radial", 3, new Vec3(-1, 0, 0));
            foreach (CfgNode w in new[] { a, b })
                w.SetValue("symMethod", "Mirror");
            b.SetValue("mir", "-1,1,1");
            Surface(body, a);
            Surface(body, b);
            Sym(a, b);
            CfgNode craft = Craft(body, a, b);
            CraftDoc doc = Doc(craft);
            doc.Move(2, new Vec3(0.5, 0, 1), new Vec3(0, 20, 0));
            AttachMathTests.Near(new Vec3(1.5, 0, 1), PoseOf(doc, 2).Position);
            AttachMathTests.Near(new Vec3(-1.5, 0, 1), PoseOf(doc, 3).Position, "reflected across the x plane");
            AttachMathTests.Near(Quat.AngleAxis(20, Vec3.Up), PoseOf(doc, 2).Rotation);
            AttachMathTests.Near(Quat.AngleAxis(-20, Vec3.Up), PoseOf(doc, 3).Rotation, "yaw mirrored");
        }

        // ---- stages ----

        [TestMethod]
        public void SetStage_OnlyStagedPartsAndValidNumbers()
        {
            (CfgNode craft, CraftDoc doc) = PodTankEngine(3);
            Refused(craft, () => doc.SetStage(2, 0));
            Refused(craft, () => doc.SetStage(3, 5));
            doc.SetStage(3, 1);
            Assert.AreEqual(0, doc.StageMap()[3], "a lone stage renumbers to 0");
        }

        [TestMethod]
        public void NewStagedPart_DefaultsToNewFirstStage()
        {
            (CfgNode craft, CraftDoc doc) = PodTankEngine(3);
            EditOutcome first = doc.AttachNode(1, "top", Template("chute", 0.2), null, null);
            uint chute = first.Added.Single();
            Assert.AreEqual(1, doc.StageMap()[chute], "default: a new stage that fires first");
            Assert.AreEqual(0, doc.StageMap()[3]);
            Assert.AreEqual(0, first.StageRequested.Count, "no stage requested");
            EditOutcome second = doc.AttachNode(chute, "top", Template("tank"), null, 0);
            Assert.AreEqual(0, doc.StageMap()[second.Added.Single()]);
            CollectionAssert.AreEqual(second.Added, second.StageRequested.ToList(), "explicit stage is recorded for the settled-ship check");
            Refused(craft, () => doc.AttachNode(1, "bottom", Template("tank"), null, 7));
        }

        [TestMethod]
        public void Changed_IgnoresRenumberOnly()
        {
            (CfgNode craft, CraftDoc first) = PodTankEngine();
            CfgNode chute = Part("chute", 4, new Vec3(0, 11, 0), 0.2);
            Stack(first.Find(1), "top", chute, "bottom");
            craft.AddNode(chute);
            first.Find(3).SetValue("istg", "1");
            chute.SetValue("istg", "0");
            chute.SetValue("sidx", "0");
            CraftDoc doc = Doc(craft, 3, 4);
            Assert.IsNull(doc.IntegrityError());
            Dictionary<uint, PartRelation> before = doc.Relations();
            EditOutcome o = doc.Remove(4);
            Assert.AreEqual(0, doc.StageMap()[3], "engine renumbered from 1 to 0");
            List<uint> changed = CraftDoc.Changed(before, doc.Relations(), o);
            CollectionAssert.DoesNotContain(changed, 3u, "renumbering alone is not a change");
            CollectionAssert.DoesNotContain(changed, 1u, "the pod's own parent, attachment and symmetry did not change");
            CollectionAssert.DoesNotContain(changed, 4u, "removed parts are reported as removed, not changed");
        }

        [TestMethod]
        public void Changed_ListsRelationChangesAddedAndTouchedNotRemoved()
        {
            Dictionary<uint, PartRelation> before = new Dictionary<uint, PartRelation>
            {
                [1] = new PartRelation { Name = "pod" },
                [2] = new PartRelation { Name = "tank", Parent = 1, Attach = "stack", ParentNode = "bottom", Node = "top" },
                [3] = new PartRelation { Name = "engine", Parent = 2, Attach = "stack", ParentNode = "bottom", Node = "top" },
                [4] = new PartRelation { Name = "fin", Parent = 2, Attach = "surface", Node = "srfAttach" },
            };
            Dictionary<uint, PartRelation> after = new Dictionary<uint, PartRelation>
            {
                [1] = new PartRelation { Name = "pod" },
                [5] = new PartRelation { Name = "tank", Parent = 1, Attach = "stack", ParentNode = "bottom", Node = "top" },
                [3] = new PartRelation { Name = "engine", Parent = 5, Attach = "stack", ParentNode = "bottom", Node = "top" },
                [4] = new PartRelation { Name = "fin", Parent = 5, Attach = "surface", Node = "srfAttach" },
            };
            EditOutcome o = new EditOutcome();
            o.Added.Add(5);
            o.Removed.Add(2);
            CollectionAssert.AreEqual(new[] { 3u, 4u, 5u }, CraftDoc.Changed(before, after, o));
        }

        // ---- integrity ----

        [TestMethod]
        public void IntegrityError_FindsBrokenReferences()
        {
            (CfgNode craft, CraftDoc doc) = PodTankEngine();
            Assert.IsNull(doc.IntegrityError());

            doc.Find(1).AddValue("link", "ghost_77");
            Assert.IsNotNull(doc.IntegrityError(), "link to a missing part");

            (craft, doc) = PodTankEngine();
            doc.Find(2).AddValue("sym", "tank_3");
            Assert.IsNotNull(doc.IntegrityError(), "one-sided symmetry");

            (craft, doc) = PodTankEngine();
            doc.Find(2).AddValue("sym", "tank_88");
            Assert.IsNotNull(doc.IntegrityError(), "missing partner");

            (craft, doc) = PodTankEngine();
            doc.Find(3).AddValue("attN", AttN("side", Vec3.Zero, Vec3.Right, "ghost", 99));
            Assert.IsNotNull(doc.IntegrityError(), "attN to a missing part");

            (craft, doc) = PodTankEngine();
            doc.Find(3).SetValue("srfN", "srfAttach,ghost_99,,0|0|0,1|0|0,0|0|0");
            Assert.IsNotNull(doc.IntegrityError(), "srfN to a missing part");

            (craft, doc) = PodTankEngine();
            craft.AddNode(Part("pod", 9, Vec3.Zero));
            Assert.IsNotNull(doc.IntegrityError(), "two roots");

            (craft, doc) = PodTankEngine();
            CfgNode first = craft.GetNodes("PART")[0];
            craft.RemoveNode(first);
            craft.AddNode(first);
            Assert.IsNotNull(doc.IntegrityError(), "root not first");
        }

        [TestMethod]
        public void IntegrityError_StageIndexesPerSymmetryGroup()
        {
            CfgNode tank = Part("tank", 1, Vec3.Zero);
            CfgNode a = Part("radial", 2, new Vec3(1, 0, 0));
            CfgNode b = Part("radial", 3, new Vec3(-1, 0, 0));
            CfgNode c = Part("radial", 4, new Vec3(0, 0, 1));
            foreach (CfgNode p in new[] { a, b, c })
            {
                Surface(tank, p);
                p.SetValue("istg", "0");
                p.SetValue("sidx", "0");
            }
            Sym(a, b);
            CfgNode craft = Craft(tank, a, b, c);
            CraftDoc doc = Doc(craft, 2, 3, 4);
            Assert.IsNotNull(doc.IntegrityError(), "4 is not a partner of 2/3 but shares index 0");
            c.SetValue("sidx", "1");
            Assert.IsNull(doc.IntegrityError(), "partners share 0, the other part has 1");
            doc.NormalizeStages();
            Assert.IsNull(doc.IntegrityError());
            c.SetValue("istg", "2");
            Assert.IsNotNull(doc.IntegrityError(), "gap in stage numbers");
        }

        [TestMethod]
        public void NormalizeStages_StagedPartsWithClearedSymmetry_KeepStagesAndGetOneIndexEach()
        {
            CfgNode tank = Part("tank", 1, Vec3.Zero);
            CfgNode[] parts =
            {
                Part("radial", 2, new Vec3(1, 0, 0)),
                Part("radial", 3, new Vec3(-1, 0, 0)),
                Part("radial", 4, new Vec3(0, 0, 1)),
                Part("radial", 5, new Vec3(0, 0, -1)),
                Part("radial", 6, new Vec3(0, 1, 0)),
            };
            int[] stages = { 1, 1, 2, 2, 0 };
            for (int i = 0; i < parts.Length; i++)
            {
                Surface(tank, parts[i]);
                parts[i].SetValue("istg", stages[i].ToString());
                parts[i].SetValue("sidx", "0");
            }
            CraftDoc doc = Doc(Craft(new[] { tank }.Concat(parts).ToArray()), 2, 3, 4, 5, 6);
            Dictionary<uint, int> before = doc.StageMap();
            Assert.IsNotNull(doc.IntegrityError(), "two parts of one stage share index 0 without being partners");

            doc.NormalizeStages();

            Assert.IsNull(doc.IntegrityError());
            CollectionAssert.AreEquivalent(before.ToList(), doc.StageMap().ToList(), "stages are kept");
            Assert.AreEqual(0, before[6]);
            Assert.AreEqual(1, before[2]);
            Assert.AreEqual(2, before[4]);
            foreach (int stage in new[] { 1, 2 })
            {
                List<int> indexes = doc.StageEntries().Where(e => e.Stage == stage).Select(e => e.Index).OrderBy(x => x).ToList();
                CollectionAssert.AreEqual(new[] { 0, 1 }, indexes, "stage " + stage);
            }
        }

        [TestMethod]
        public void UnknownValuesAndNodesAreKept()
        {
            (CfgNode craft, CraftDoc doc) = PodTankEngine();
            doc.Find(1).AddValue("custom", "keep me");
            CfgNode module = new CfgNode("MODULE");
            module.AddValue("name", "ModuleCommand");
            doc.Find(1).AddNode(module);
            craft.AddValue("description", "header kept");
            doc.AttachNode(1, "top", Template("tank"), null, null);
            Assert.AreEqual("keep me", doc.Find(1).GetValue("custom"));
            Assert.AreEqual("ModuleCommand", doc.Find(1).GetNode("MODULE").GetValue("name"));
            Assert.AreEqual("header kept", craft.GetValue("description"));
        }

        [TestMethod]
        public void RollbackFor_EmptyOriginalReopens()
        {
            Assert.AreEqual(RollbackMode.ReopenEmpty, CraftDoc.RollbackFor(0));
            Assert.AreEqual(RollbackMode.ReloadOriginal, CraftDoc.RollbackFor(3));
        }

        // ---- two-ended part attach ----

        private static readonly SurfaceHit LinkHit = new SurfaceHit(new Vec3(1.2, 5.3, -0.2), Vec3.Right, Vec3.Right);

        private static readonly LinkAim LinkRay = new LinkAim(new Vec3(0.9, 3.7, 0.1), new Vec3(0, 1, 0), "Cyl");

        private static PartTemplate Strut() => Template("strutConnector", surfaceNode: true);

        /// <summary>A start tank (id 1, turned by <paramref name="startRotation"/>) with an end tank (id 2) stacked under it.</summary>
        private static CfgNode LinkCraft(Quat startRotation)
        {
            CfgNode start = Part("tank", 1, new Vec3(0.3, 5, -0.2));
            start.SetValue("rot", Geo.Format(startRotation));
            CfgNode end = Part("tank", 2, new Vec3(0.3, 3, -0.2));
            end.AddValue("persistentId", "42");
            Stack(start, "bottom", end, "top");
            return Craft(start, end);
        }

        private static Func<Pose, LinkAim> AimAt(LinkAim ray) => _ => ray;

        private static Func<Pose, LinkAim> AimNotCalled() => _ =>
        {
            Assert.Fail("the joining ray must not be shot for a refused request");
            return default;
        };

        [TestMethod]
        public void AttachLink_AddsOnePartOnStartSurfaceWithPartData()
        {
            CfgNode craft = LinkCraft(Quat.Identity);
            CraftDoc doc = Doc(craft);
            Pose spot = default;
            EditOutcome outcome = doc.AttachLink(1, 2, Strut(), LinkHit, pose =>
            {
                spot = pose;
                return LinkRay;
            });

            Assert.AreEqual(3, doc.PartCount);
            uint id = outcome.Added.Single();
            PartRelation relation = doc.Relations()[id];
            Assert.AreEqual("strutConnector", relation.Name);
            Assert.AreEqual(1u, relation.Parent);
            Assert.AreEqual("surface", relation.Attach);
            Assert.AreEqual(0, relation.Symmetry.Count);
            Assert.IsNull(doc.IntegrityError());

            CfgNode data = doc.Find(id).GetNode("PARTDATA");
            Assert.IsNotNull(data);
            Assert.AreEqual("2", data.GetValue("tgt"));
            Assert.AreEqual("42", data.GetValue("tpersID"));
            Assert.AreEqual("Cyl", data.GetValue("col"));
            Quat inverse = spot.Rotation.Inverse;
            Vec3 pos = Geo.ParseVec(data.GetValue("pos"), "pos");
            AttachMathTests.Near(inverse * (LinkRay.Point - spot.Position), pos, "pos is the hit point in the part's space");
            AttachMathTests.Near(pos.Normalized, Geo.ParseVec(data.GetValue("dir"), "dir"), "dir is pos at length 1");
            Assert.AreEqual(1.0, Geo.ParseVec(data.GetValue("dir"), "dir").Length, 1e-4);
            Quat rot = Geo.ParseQuat(data.GetValue("rot"), "rot");
            AttachMathTests.Near(inverse * LinkRay.Normal, rot * Vec3.Right, "rot turns +X onto the hit normal");

            Assert.AreEqual(2u, doc.LinkEnds()[id]);
        }

        [TestMethod]
        public void AttachLink_WithoutPersistentIdOrColliderName_WritesZeroAndNoCol()
        {
            CfgNode craft = LinkCraft(Quat.Identity);
            craft.GetNodes("PART")[1].RemoveValues("persistentId");
            CraftDoc doc = Doc(craft);
            uint id = doc.AttachLink(1, 2, Strut(), LinkHit, AimAt(new LinkAim(LinkRay.Point, LinkRay.Normal, ""))).Added.Single();
            CfgNode data = doc.Find(id).GetNode("PARTDATA");
            Assert.AreEqual("0", data.GetValue("tpersID"));
            Assert.IsFalse(data.HasValue("col"));
        }

        [TestMethod]
        public void AttachLink_SpotIsTheSameAsAttachSurface()
        {
            foreach (Quat rotation in new[] { Quat.Identity, Quat.AngleAxis(37, Vec3.Up) * Quat.AngleAxis(20, Vec3.Right) })
            {
                CraftDoc surface = Doc(LinkCraft(rotation));
                uint expected = surface.AttachSurface(1, Strut(), new[] { LinkHit }, 1, null).Added.Single();
                CraftDoc link = Doc(LinkCraft(rotation));
                uint actual = link.AttachLink(1, 2, Strut(), LinkHit, AimAt(LinkRay)).Added.Single();

                Pose a = PoseOf(surface, expected);
                Pose b = PoseOf(link, actual);
                Assert.IsTrue(a.Position.ApproxEquals(b.Position, 1e-9), "pos " + a.Position + " vs " + b.Position);
                Assert.IsTrue(Quat.Angle(a.Rotation, b.Rotation) < 1e-6, "rot " + a.Rotation + " vs " + b.Rotation);
                Assert.AreEqual(surface.Find(expected).GetValue("srfN"), link.Find(actual).GetValue("srfN"));
                Assert.AreEqual(surface.Find(expected).GetValue("attm"), link.Find(actual).GetValue("attm"));
            }
        }

        [TestMethod]
        public void AttachLink_RefusesStartThatDoesNotAcceptSurfaceAndLeavesCraftUnchanged()
        {
            CfgNode noSurface = Part("noSurface", 1, new Vec3(0, 5, 0));
            CfgNode end = Part("tank", 2, new Vec3(0, 3, 0));
            Stack(noSurface, "bottom", end, "top");
            CfgNode craft = Craft(noSurface, end);
            Refused(craft, () => Doc(craft).AttachLink(1, 2, Strut(), LinkHit, AimNotCalled()));

            CfgNode ok = LinkCraft(Quat.Identity);
            PartTemplate noRule = Template("strutConnector", surfaceNode: true, rules: new PartRules { AllowRoot = false, AcceptsSurface = true, CanSurfaceAttach = false });
            Refused(ok, () => Doc(ok).AttachLink(1, 2, noRule, LinkHit, AimNotCalled()));
            PartTemplate noNode = Template("strutConnector", surfaceNode: false, rules: new PartRules { AllowRoot = false, AcceptsSurface = true, CanSurfaceAttach = true });
            Refused(ok, () => Doc(ok).AttachLink(1, 2, noNode, LinkHit, AimNotCalled()));
        }

        [TestMethod]
        public void AttachLink_AimRefusalLeavesCraftUnchanged()
        {
            CfgNode craft = LinkCraft(Quat.AngleAxis(37, Vec3.Up));
            Pose seen = default;
            Refused(craft, () => Doc(craft).AttachLink(1, 2, Strut(), LinkHit, pose =>
            {
                seen = pose;
                throw BridgeException.BadRequest("the ray hits another part first");
            }));

            CraftDoc surface = Doc(LinkCraft(Quat.AngleAxis(37, Vec3.Up)));
            Pose expected = PoseOf(surface, surface.AttachSurface(1, Strut(), new[] { LinkHit }, 1, null).Added.Single());
            Assert.IsTrue(expected.Position.ApproxEquals(seen.Position, 1e-9), "aim gets the AttachSurface spot");
            Assert.IsTrue(Quat.Angle(expected.Rotation, seen.Rotation) < 1e-6);
        }

        [TestMethod]
        public void AttachLink_RefusesSameStartAndEndMissingIdsAndNonLinkPart()
        {
            CfgNode craft = LinkCraft(Quat.Identity);
            Refused(craft, () => Doc(craft).AttachLink(1, 1, Strut(), LinkHit, AimNotCalled()));
            Refused(craft, () => Doc(craft).AttachLink(99, 2, Strut(), LinkHit, AimNotCalled()));
            Refused(craft, () => Doc(craft).AttachLink(1, 99, Strut(), LinkHit, AimNotCalled()));
            Refused(craft, () => Doc(craft).AttachLink(1, 2, Template("radial", surfaceNode: true), LinkHit, AimNotCalled()));
            Refused(craft, () => Doc(craft).AttachLink(1, 2, Template("tank"), LinkHit, AimNotCalled()));
        }

        [TestMethod]
        public void AttachLink_StartInSymmetryGroup_AddsOnlyToStart()
        {
            CfgNode tank = Part("tank", 1, Vec3.Zero);
            CfgNode a = Part("radial", 2, new Vec3(1.5, 0, 0));
            CfgNode b = Part("radial", 3, new Vec3(-1.5, 0, 0));
            b.SetValue("rot", Geo.Format(Quat.AngleAxis(180, Vec3.Up)));
            Surface(tank, a);
            Surface(tank, b);
            Sym(a, b);
            CfgNode craft = Craft(tank, a, b);
            CraftDoc doc = Doc(craft);
            uint id = doc.AttachLink(2, 1, Template("fuelLine", surfaceNode: true), new SurfaceHit(new Vec3(2, 0.3, 0), Vec3.Right, Vec3.Right), AimAt(LinkRay)).Added.Single();

            Assert.AreEqual(4, doc.PartCount);
            Assert.AreEqual(0, doc.Find(id).GetValues("sym").Count);
            Assert.AreEqual(1, doc.Find(2).GetValues("sym").Count, "the start keeps its partner only");
            Assert.AreEqual(1, doc.Find(3).GetValues("sym").Count, "the partner keeps the start only");
            CollectionAssert.AreEqual(new[] { id }, CraftDoc.Links(doc.Find(2)));
            Assert.AreEqual(0, CraftDoc.Links(doc.Find(3)).Count);
            Assert.AreEqual(1u, doc.LinkEnds()[id]);
            Assert.IsNull(doc.IntegrityError());
        }

        [TestMethod]
        public void LinkEnds_NamesPartsOfTheCraftOnly()
        {
            CfgNode tank = Part("tank", 1, Vec3.Zero);
            CfgNode joined = Part("strutConnector", 2, new Vec3(1, 0, 0));
            CfgNode lost = Part("fuelLine", 3, new Vec3(-1, 0, 0));
            CfgNode zero = Part("strutConnector", 4, new Vec3(0, 0, 1));
            CfgNode none = Part("strutConnector", 5, new Vec3(0, 0, -1));
            foreach (CfgNode link in new[] { joined, lost, zero, none })
                Surface(tank, link);
            joined.AddNode(PartData("1"));
            lost.AddNode(PartData("99"));
            zero.AddNode(PartData("0"));
            Dictionary<uint, uint?> ends = Doc(Craft(tank, joined, lost, zero, none)).LinkEnds();

            Assert.AreEqual(4, ends.Count, "only two-ended parts are listed");
            Assert.AreEqual(1u, ends[2]);
            Assert.IsNull(ends[3]);
            Assert.IsNull(ends[4]);
            Assert.IsNull(ends[5]);
        }

        private static CfgNode PartData(string target)
        {
            CfgNode data = new CfgNode("PARTDATA");
            data.AddValue("tgt", target);
            return data;
        }

        /// <summary>The PARTDATA the game saves for a joined two-ended part (every value set).</summary>
        private static CfgNode FullPartData(string target)
        {
            CfgNode data = PartData(target);
            data.AddValue("tpersID", "42");
            data.AddValue("pos", "0.5,-1.6,0.2");
            data.AddValue("rot", "0,0,0.7071068,0.7071068");
            data.AddValue("dir", "0.2,-0.9,0.3");
            data.AddValue("col", "Cyl");
            return data;
        }

        /// <summary>The start tank (1) with the end tank (2) stacked under it, and a two-ended part (3) on the start joined to the end.</summary>
        private static CfgNode JoinedCraft()
        {
            CfgNode craft = LinkCraft(Quat.Identity);
            CfgNode link = Part("strutConnector", 3, new Vec3(1.2, 5.3, -0.2));
            Surface(craft.GetNodes("PART")[0], link);
            link.AddNode(FullPartData("2"));
            craft.AddNode(link);
            return craft;
        }

        private static void AssertBrokenKeepingPosRotCol(CfgNode part)
        {
            CfgNode data = part.GetNode("PARTDATA");
            Assert.IsNotNull(data);
            Assert.AreEqual("0", data.GetValue("tgt"));
            Assert.AreEqual("0", data.GetValue("tpersID"));
            Assert.AreEqual("0,0,0", data.GetValue("dir"));
            Assert.AreEqual("0.5,-1.6,0.2", data.GetValue("pos"));
            Assert.AreEqual("0,0,0.7071068,0.7071068", data.GetValue("rot"));
            Assert.AreEqual("Cyl", data.GetValue("col"));
        }

        [TestMethod]
        public void Remove_EndOfLinkPart_KeepsLinkPartAndMakesItBroken()
        {
            CraftDoc doc = Doc(JoinedCraft());
            Assert.AreEqual(2u, doc.LinkEnds()[3]);

            EditOutcome outcome = doc.Remove(2);

            CollectionAssert.AreEqual(new[] { 2u }, outcome.Removed);
            Assert.IsNotNull(doc.Find(3), "the two-ended part stays");
            CollectionAssert.AreEqual(new[] { 3u }, CraftDoc.Links(doc.Find(1)), "it stays on its start part");
            AssertBrokenKeepingPosRotCol(doc.Find(3));
            Assert.IsNull(doc.LinkEnds()[3]);
            Assert.IsNull(doc.IntegrityError());
        }

        [TestMethod]
        public void Remove_PartThatIsNotAnEnd_LeavesLinkPartJoined()
        {
            CfgNode craft = JoinedCraft();
            CfgNode other = Part("tank", 4, new Vec3(0.3, 7, -0.2));
            Stack(craft.GetNodes("PART")[0], "top", other, "bottom");
            craft.AddNode(other);
            CraftDoc doc = Doc(craft);
            string before = Text(doc.Find(3));

            doc.Remove(4);

            Assert.AreEqual(before, Text(doc.Find(3)));
            Assert.AreEqual(2u, doc.LinkEnds()[3]);
        }

        [TestMethod]
        public void Replace_EndOfLinkPart_KeepsLinkPartAndMakesItBroken()
        {
            CraftDoc doc = Doc(JoinedCraft());

            EditOutcome outcome = doc.Replace(2, Template("tank"));

            CollectionAssert.AreEqual(new[] { 2u }, outcome.Removed);
            uint fresh = outcome.Added.Single();
            Assert.AreNotEqual(2u, fresh);
            Assert.IsNotNull(doc.Find(3), "the two-ended part keeps its id");
            Assert.AreEqual(1u, doc.Relations()[3].Parent);
            AssertBrokenKeepingPosRotCol(doc.Find(3));
            Assert.IsNull(doc.LinkEnds()[3], "the new part is not the end");
            Assert.IsNull(doc.IntegrityError());
        }

        [TestMethod]
        public void Move_EndOfLinkPart_KeepsPartDataAndLink()
        {
            CraftDoc doc = Doc(JoinedCraft());
            string data = Text(doc.Find(3).GetNode("PARTDATA"));
            Dictionary<uint, uint?> ends = doc.LinkEnds();
            Vec3 at = PoseOf(doc, 2).Position;

            doc.Move(2, new Vec3(12, 0, 0), null);

            Assert.IsFalse(at.ApproxEquals(PoseOf(doc, 2).Position, 1e-6), "the end part moved");
            Assert.AreEqual(data, Text(doc.Find(3).GetNode("PARTDATA")), "tgt, pos and rot are not rewritten");
            CollectionAssert.AreEquivalent(ends, doc.LinkEnds());
            Assert.AreEqual(2u, doc.LinkEnds()[3]);
        }

        [TestMethod]
        public void Replace_StartOfLinkPart_KeepsLink()
        {
            CraftDoc doc = Doc(JoinedCraft());
            string data = Text(doc.Find(3).GetNode("PARTDATA"));
            Dictionary<uint, uint?> ends = doc.LinkEnds();

            EditOutcome outcome = doc.Replace(1, Template("tank"));

            uint start = outcome.Added.Single();
            Assert.IsNotNull(doc.Find(3), "the two-ended part keeps its id");
            Assert.AreEqual(start, CraftDoc.SrfNOf(doc.Find(3)).PartId, "srfN points to the new start part");
            Assert.AreEqual(data, Text(doc.Find(3).GetNode("PARTDATA")), "tgt, pos and rot are not rewritten");
            CollectionAssert.AreEquivalent(ends, doc.LinkEnds());
            Assert.IsNull(doc.IntegrityError());
        }

        [TestMethod]
        public void Replace_LinkPartByOtherLinkPart_CarriesPartDataWhileEndRemains()
        {
            CraftDoc doc = Doc(JoinedCraft());
            CfgNode old = doc.Find(3);
            string data = Text(old.GetNode("PARTDATA"));
            Assert.AreEqual(2u, doc.LinkEnds()[3]);

            EditOutcome outcome = doc.Replace(3, Template("fuelLine", surfaceNode: true));

            CollectionAssert.AreEqual(new[] { 3u }, outcome.Removed);
            uint fresh = outcome.Added.Single();
            CfgNode part = doc.Find(fresh);
            Assert.AreEqual("fuelLine", CraftDoc.NameOf(part));
            Assert.AreEqual(1, part.GetNodes("PARTDATA").Count);
            Assert.AreEqual(data, Text(part.GetNode("PARTDATA")), "every value of the old PARTDATA, none recomputed");
            foreach (string key in new[] { "tgt", "tpersID", "pos", "rot", "dir", "col" })
                Assert.AreEqual(old.GetNode("PARTDATA").GetValue(key), part.GetNode("PARTDATA").GetValue(key), key);
            Assert.AreEqual(2u, doc.LinkEnds()[fresh]);
            Assert.IsFalse(doc.LinkEnds().ContainsKey(3));
            Assert.IsNull(doc.IntegrityError());
        }

        [TestMethod]
        public void Replace_BrokenLinkPart_NewPartHasNoLink()
        {
            foreach (bool withPartData in new[] { true, false })
            {
                CfgNode craft = JoinedCraft();
                CfgNode link = craft.GetNodes("PART")[2];
                link.RemoveNode(link.GetNode("PARTDATA"));
                if (withPartData)
                    link.AddNode(PartData("0"));
                CraftDoc doc = Doc(craft);

                uint fresh = doc.Replace(3, Template("fuelLine", surfaceNode: true)).Added.Single();

                CfgNode data = doc.Find(fresh).GetNode("PARTDATA");
                Assert.IsTrue(data == null || data.GetValue("tgt") == "0", "withPartData=" + withPartData);
                Assert.IsNull(doc.LinkEnds()[fresh], "withPartData=" + withPartData);
            }
        }

        [TestMethod]
        public void Replace_LinkPartWhoseEndIsGone_NewPartHasNoPartData()
        {
            CfgNode craft = JoinedCraft();
            craft.GetNodes("PART")[2].GetNode("PARTDATA").SetValue("tgt", "99");
            CraftDoc doc = Doc(craft);

            uint fresh = doc.Replace(3, Template("fuelLine", surfaceNode: true)).Added.Single();

            Assert.IsNull(doc.Find(fresh).GetNode("PARTDATA"));
            Assert.IsNull(doc.LinkEnds()[fresh]);
        }

        [TestMethod]
        public void SyncLinks_BrokenLinkPartWithStaleTargetAndDirection_IsMadeBroken()
        {
            CfgNode tank = Part("tank", 1, Vec3.Zero);
            CfgNode joined = Part("strutConnector", 2, new Vec3(1, 0, 0));
            CfgNode stale = Part("strutConnector", 3, new Vec3(-1, 0, 0));
            CfgNode unlisted = Part("fuelLine", 4, new Vec3(0, 0, 1));
            CfgNode bare = Part("strutConnector", 5, new Vec3(0, 0, -1));
            foreach (CfgNode link in new[] { joined, stale, unlisted, bare })
                Surface(tank, link);
            joined.AddNode(FullPartData("1"));
            stale.AddNode(FullPartData("1"));
            unlisted.AddNode(FullPartData("1"));
            CraftDoc doc = Doc(Craft(tank, joined, stale, unlisted, bare));
            string joinedBefore = Text(joined);
            Assert.AreEqual(1u, doc.LinkEnds()[3], "the stale PARTDATA names a part that exists");

            doc.SyncLinks(new Dictionary<uint, uint?> { [2] = 1, [3] = null, [5] = null });

            Assert.AreEqual(joinedBefore, Text(doc.Find(2)), "a joined part keeps its PARTDATA");
            Assert.AreEqual(1u, doc.LinkEnds()[2]);
            AssertBrokenKeepingPosRotCol(doc.Find(3));
            Assert.IsNull(doc.LinkEnds()[3]);
            AssertBrokenKeepingPosRotCol(doc.Find(4));
            Assert.IsNull(doc.LinkEnds()[4]);
            Assert.IsNull(doc.Find(5).GetNode("PARTDATA"), "a part without PARTDATA gets none");
            Assert.IsNull(doc.LinkEnds()[5]);
        }

        [TestMethod]
        [DataRow("strutConnector", true)]
        [DataRow("fuelLine", true)]
        [DataRow("fuelTank", false)]
        [DataRow("radialDecoupler", false)]
        [DataRow("solidBooster1-1", false)]
        [DataRow("strutconnector", false)]
        [DataRow("", false)]
        [DataRow(null, false)]
        public void IsLinkPart_OnlyStrutAndFuelLine(string name, bool expected)
        {
            Assert.AreEqual(expected, CraftDoc.IsLinkPart(name));
        }

        [TestMethod]
        public void AttN_RoundTrips()
        {
            string text = "bottom,Rockomax32.BW_4294550948_0|-1.875|0_0|-1|0_0|-1.875|0_0|-1|0";
            CraftDoc.AttN n = CraftDoc.AttN.Parse(text);
            Assert.AreEqual("bottom", n.NodeId);
            Assert.AreEqual(4294550948u, n.PartId);
            Assert.AreEqual(text, n.ToString());
            Assert.AreEqual("top,Null_0_0|1|0_0|1|0_0|1|0_0|1|0", CraftDoc.AttN.Parse("top,Null_0_0|1|0_0|1|0_0|1|0_0|1|0").ToString());
        }
    }
}
