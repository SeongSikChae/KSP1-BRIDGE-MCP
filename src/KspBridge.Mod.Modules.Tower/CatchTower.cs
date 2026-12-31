using KspBridge.Mod.Core;
using System;
using System.Collections.Generic;

namespace KspBridge.Mod.Modules.Tower
{
    /// <summary>The arm state of a tower; its name in lower case is the state field of C01-E1.</summary>
    internal enum TowerState
    {
        Open,
        Armed,
        Closing,
        Holding,
    }

    /// <summary>
    /// One tower that has been built and the owner of its state: the prepared part, where its arms are and what it holds.
    /// Records vessel_caught, catch_missed and vessel_released.
    /// </summary>
    internal sealed class CatchTower
    {
        private readonly ITowerWorld world;
        private readonly ITowerStructure structure;
        private readonly EventLog events;
        private readonly Arm left = new Arm(ArmSide.Left);
        private readonly Arm right = new Arm(ArmSide.Right);

        /// <summary>The prepared part, then the held one.</summary>
        private uint partId;

        /// <summary>The height measured on the frame before while armed.</summary>
        private double? previousHeightM;

        private uint caughtVesselId;
        private string caughtVesselName;
        private IDisposable joint;

        public CatchTower(TowerSite site, ITowerStructure structure, ITowerWorld world, EventLog events)
        {
            Site = site;
            this.structure = structure;
            this.world = world;
            this.events = events;
        }

        public TowerSite Site { get; }
        public double GroundAltitudeM => structure.GroundAltitudeM;
        public double CatchAltitudeM => structure.CatchAltitudeM;
        public TowerState State { get; private set; }

        /// <summary>The caught field of C01-E1: null unless the tower holds a vessel.</summary>
        public Dictionary<string, object> Caught()
            => State == TowerState.Holding
                ? new Dictionary<string, object> { ["vessel_id"] = caughtVesselId, ["vessel"] = CaughtName() }
                : null;

        /// <summary>Waits from the next physics frame for the part to meet the limits, in place of a part prepared before.</summary>
        public void Prepare(uint preparedPartId)
        {
            partId = preparedPartId;
            previousHeightM = null;
            State = TowerState.Armed;
        }

        /// <summary>Lets go of the held vessel; the arms open on the following frames.</summary>
        public void Release()
        {
            Dictionary<string, object> data = VesselEvent(caughtVesselId, CaughtName());
            Unjoin();
            State = TowerState.Open;
            events.Add("vessel_released", data: data);
        }

        public void PhysicsUpdate(double stepS)
        {
            switch (State)
            {
                case TowerState.Open:
                    OpenArms(stepS);
                    break;
                case TowerState.Armed:
                    OpenArms(stepS);
                    Judge();
                    break;
                case TowerState.Closing:
                    CloseArms(stepS);
                    break;
            }
        }

        /// <summary>The game drops the joint of a vessel it unloads, so the held part is joined anew when its physics is back.</summary>
        public void OnVesselOffRails(uint vesselId)
        {
            if (State != TowerState.Holding || !world.TryGetVesselId(partId, out uint heldVesselId) || heldVesselId != vesselId)
                return;
            Unjoin();
            joint = structure.Join(partId);
        }

        public void Destroy()
        {
            Unjoin();
            structure.Destroy();
        }

        private void Judge()
        {
            if (!structure.TryMeasure(partId, out CatchMeasure measure))
                return;
            if (TowerJudgment.IsWithinLimits(measure))
            {
                left.IsTouching = false;
                right.IsTouching = false;
                State = TowerState.Closing;
            }
            else if (TowerJudgment.HasPassedDown(previousHeightM, measure.HeightM))
            {
                Miss(measure);
            }
            else
            {
                previousHeightM = measure.HeightM;
            }
        }

        private void Miss(CatchMeasure measure)
        {
            if (!world.TryGetVesselId(partId, out uint vesselId))
                return;
            Dictionary<string, object> data = VesselEvent(vesselId, world.VesselName(vesselId));
            data["offset_m"] = measure.OffsetM;
            data["surface_mps"] = measure.SurfaceMps;
            data["tilt_deg"] = measure.TiltDeg;
            data["exceeded"] = TowerJudgment.Exceeded(measure);
            State = TowerState.Open;
            events.Add("catch_missed", data: data);
        }

        private void CloseArms(double stepS)
        {
            CloseArm(left, stepS);
            CloseArm(right, stepS);
            if (left.IsTouching && right.IsTouching)
                Hold();
            else if (!left.CanClose && !right.CanClose)
                State = TowerState.Open;
        }

        private void CloseArm(Arm arm, double stepS)
        {
            if (!arm.CanClose)
                return;
            ArmStep step = ArmMotion.Close(arm.FaceM, structure.ArmGap(arm.Side, partId), stepS);
            arm.FaceM = step.FaceM;
            arm.IsTouching = step.IsTouching;
            structure.PlaceArm(arm.Side, arm.FaceM);
        }

        private void OpenArms(double stepS)
        {
            OpenArm(left, stepS);
            OpenArm(right, stepS);
        }

        private void OpenArm(Arm arm, double stepS)
        {
            if (arm.FaceM >= ArmMotion.OpenFaceM)
                return;
            arm.FaceM = ArmMotion.Open(arm.FaceM, stepS);
            structure.PlaceArm(arm.Side, arm.FaceM);
        }

        private void Hold()
        {
            IDisposable joined = world.TryGetVesselId(partId, out uint vesselId) ? structure.Join(partId) : null;
            if (joined == null)
            {
                State = TowerState.Open;
                return;
            }
            joint = joined;
            caughtVesselId = vesselId;
            caughtVesselName = world.VesselName(vesselId);
            State = TowerState.Holding;
            events.Add("vessel_caught", data: VesselEvent(vesselId, caughtVesselName));
        }

        private void Unjoin()
        {
            joint?.Dispose();
            joint = null;
        }

        /// <summary>The name the caught vessel has now, or the one it was caught with once the game no longer lists it.</summary>
        private string CaughtName() => world.VesselName(caughtVesselId) ?? caughtVesselName;

        private Dictionary<string, object> VesselEvent(uint vesselId, string vesselName)
            => new Dictionary<string, object> { ["tower"] = Site.Number, ["vessel_id"] = vesselId, ["vessel"] = vesselName };

        private sealed class Arm
        {
            public Arm(ArmSide side) => Side = side;

            public ArmSide Side { get; }
            public double FaceM { get; set; } = ArmMotion.OpenFaceM;
            public bool IsTouching { get; set; }
            public bool CanClose => !IsTouching && FaceM > ArmMotion.InnerEndFaceM;
        }
    }
}
