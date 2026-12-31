using System;
using UnityEngine;

namespace KspBridge.Mod.Modules.Tower
{
    /// <summary>
    /// A pillar and two arms made of primitive boxes on kinematic bodies. Everything is placed in the local coordinates of
    /// the tower (x right, y up, z forward, origin on the ground of the site): the parent of the space center is about
    /// 600 km from the planet's center, where placing a child through world coordinates is off by metres. A held part is
    /// joined to the body of the tower's root.
    /// </summary>
    internal sealed class GameTower : ITowerStructure
    {
        /// <summary>The game's layer of static scenery, which vessels collide with.</summary>
        private const int SceneryLayer = 15;

        /// <summary>How far ahead an arm looks for the vessel: its whole way.</summary>
        private const float ArmTravelM = (float)(ArmMotion.OpenFaceM - ArmMotion.InnerEndFaceM);

        private readonly CelestialBody body;
        private readonly Material pillarMaterial;
        private readonly Material armMaterial;
        private readonly GameObject root;
        private readonly Rigidbody leftArm;
        private readonly Rigidbody rightArm;

        public GameTower(TowerSite site, CelestialBody body, Transform spaceCenter)
        {
            this.body = body;
            GroundAltitudeM = body.TerrainAltitude(site.LatitudeDeg, site.LongitudeDeg, true);
            try
            {
                pillarMaterial = NewMaterial(Color.gray);
                armMaterial = NewMaterial(Color.yellow);
                root = new GameObject("KspBridgeTower" + site.Number);
                MakeSolidBody(root, spaceCenter);
                Place(site);
                AddBox(root.transform, new Vector3(0f, 17f, -12f), new Vector3(6f, 42f, 6f), pillarMaterial);
                leftArm = AddArm("LeftArm", ArmSide.Left);
                rightArm = AddArm("RightArm", ArmSide.Right);
                CatchAltitudeM = body.GetAltitude(
                    root.transform.TransformPoint(new Vector3(0f, (float)TowerSite.CatchHeightM, 0f)));
            }
            catch
            {
                Destroy();
                throw;
            }
        }

        public double GroundAltitudeM { get; }
        public double CatchAltitudeM { get; }

        public bool TryMeasure(uint partId, out CatchMeasure measure)
        {
            measure = default;
            Part part = GameTowerWorld.LoadedPart(partId);
            if (part == null || part.vessel.ReferenceTransform == null)
                return false;
            Vessel vessel = part.vessel;
            Vector3 position = part.transform.position;
            // The catch point is straight above the origin of the tower.
            Vector3 local = root.transform.InverseTransformPoint(position);
            // The height is a difference of altitudes: a plane of the tower would leave the curve of the body kilometres away.
            measure = new CatchMeasure(
                body.GetAltitude(position) - CatchAltitudeM,
                Math.Sqrt(local.x * local.x + local.z * local.z),
                vessel.srf_velocity.magnitude,
                Vector3.Angle(vessel.ReferenceTransform.up, vessel.up));
            return true;
        }

        public void PlaceArm(ArmSide side, double faceM)
        {
            Rigidbody arm = side == ArmSide.Left ? leftArm : rightArm;
            arm.transform.localPosition = ArmPosition(side, (float)faceM);
        }

        public double? ArmGap(ArmSide side, uint partId)
        {
            Part held = GameTowerWorld.LoadedPart(partId);
            if (held == null)
                return null;
            Rigidbody arm = side == ArmSide.Left ? leftArm : rightArm;
            Vector3 inward = root.transform.TransformDirection(new Vector3(-Sign(side), 0f, 0f));
            double? gap = null;
            foreach (RaycastHit hit in arm.SweepTestAll(inward, ArmTravelM, QueryTriggerInteraction.Ignore))
            {
                Part part = hit.collider.GetComponentInParent<Part>();
                if (part != null && part.vessel == held.vessel && !(gap <= hit.distance))
                    gap = hit.distance;
            }
            return gap;
        }

        public IDisposable Join(uint partId)
        {
            Part part = GameTowerWorld.LoadedPart(partId);
            // A part without physics of its own moves with the parent that has it.
            while (part != null && part.rb == null)
                part = part.parent;
            if (part == null)
                return null;
            FixedJoint joint = root.AddComponent<FixedJoint>();
            joint.connectedBody = part.rb;
            joint.enableCollision = true;
            return new HeldJoint(joint);
        }

        public void Destroy()
        {
            if (root != null)
                UnityEngine.Object.Destroy(root);
            if (pillarMaterial != null)
                UnityEngine.Object.Destroy(pillarMaterial);
            if (armMaterial != null)
                UnityEngine.Object.Destroy(armMaterial);
        }

        /// <summary>Puts the root on the ground of the site, upright and facing the heading of the site.</summary>
        private void Place(TowerSite site)
        {
            Vector3d up = body.GetSurfaceNVector(site.LatitudeDeg, site.LongitudeDeg);
            Vector3d north = Vector3d.Exclude(up, body.transform.up).normalized;
            Vector3d east = Vector3d.Cross(up, north);
            double heading = site.HeadingDeg * Math.PI / 180;
            Vector3d forward = north * Math.Cos(heading) + east * Math.Sin(heading);
            root.transform.position = body.GetWorldSurfacePosition(site.LatitudeDeg, site.LongitudeDeg, GroundAltitudeM);
            root.transform.rotation = Quaternion.LookRotation(forward, up);
        }

        /// <summary>An open arm; the object moves and its box hangs outside of its inner face.</summary>
        private Rigidbody AddArm(string name, ArmSide side)
        {
            GameObject arm = new GameObject(name);
            Rigidbody rigidbody = MakeSolidBody(arm, root.transform);
            arm.transform.localPosition = ArmPosition(side, (float)ArmMotion.OpenFaceM);
            AddBox(arm.transform, new Vector3(Sign(side) * 0.4f, 0f, -2f), new Vector3(0.8f, 2f, 14f), armMaterial);
            return rigidbody;
        }

        /// <summary>The side of the tower's x axis an arm is on.</summary>
        private static float Sign(ArmSide side) => side == ArmSide.Left ? -1f : 1f;

        private static Vector3 ArmPosition(ArmSide side, float faceM)
            => new Vector3(Sign(side) * faceM, (float)TowerSite.CatchHeightM, 0f);

        private static Rigidbody MakeSolidBody(GameObject target, Transform parent)
        {
            target.layer = SceneryLayer;
            target.transform.SetParent(parent, false);
            Rigidbody rigidbody = target.AddComponent<Rigidbody>();
            rigidbody.isKinematic = true;
            rigidbody.useGravity = false;
            return rigidbody;
        }

        private static void AddBox(Transform parent, Vector3 center, Vector3 size, Material material)
        {
            GameObject box = GameObject.CreatePrimitive(PrimitiveType.Cube);
            box.layer = SceneryLayer;
            box.transform.SetParent(parent, false);
            box.transform.localPosition = center;
            box.transform.localScale = size;
            box.GetComponent<Renderer>().sharedMaterial = material;
        }

        private static Material NewMaterial(Color color) => new Material(Shader.Find("KSP/Diffuse")) { color = color };

        private sealed class HeldJoint : IDisposable
        {
            private readonly FixedJoint joint;

            public HeldJoint(FixedJoint joint) => this.joint = joint;

            public void Dispose()
            {
                if (joint != null)
                    UnityEngine.Object.Destroy(joint);
            }
        }
    }
}
