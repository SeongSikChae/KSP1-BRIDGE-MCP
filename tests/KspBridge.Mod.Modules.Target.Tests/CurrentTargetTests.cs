using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Target.Tests
{
    [TestClass]
    public sealed class CurrentTargetTests
    {
        private static readonly TargetIdentity Station = TargetIdentity.Vessel(2, "Station");

        private static TargetIdentity Read(CurrentTargetFacts current) => CurrentTarget.Read(new FakeWorld { Current = current });

        private static CurrentTargetFacts Facts(bool sharesMainBodyOrbitDriver = false, bool isBodyAboveMainBody = false,
            bool hasTransform = true, bool isActiveTargetable = false, bool isOfActiveVessel = false)
            => CurrentTargetFacts.Alive(Station, sharesMainBodyOrbitDriver, isBodyAboveMainBody, hasTransform, isActiveTargetable,
                isOfActiveVessel);

        [TestMethod]
        public void TargetTheGameKeeps_IsRead()
        {
            Assert.AreSame(Station, Read(Facts()));
        }

        [TestMethod]
        public void NoGameTarget_IsNoTarget()
        {
            Assert.IsNull(Read(null));
        }

        [TestMethod]
        public void DestroyedTargetObject_IsNoTarget()
        {
            Assert.IsNull(Read(CurrentTargetFacts.Destroyed()));
        }

        [TestMethod]
        public void TargetOnTheMainBodyOrbitDriver_IsNoTarget()
        {
            Assert.IsNull(Read(Facts(sharesMainBodyOrbitDriver: true)));
        }

        [TestMethod]
        public void BodyThatTheMainBodyOrbits_IsNoTarget()
        {
            Assert.IsNull(Read(Facts(isBodyAboveMainBody: true)));
        }

        [TestMethod]
        public void TargetWithoutTransform_IsNoTarget()
        {
            Assert.IsNull(Read(Facts(hasTransform: false)));
        }

        [TestMethod]
        public void PartOfTheActiveVesselThatIsNotActiveTargetable_IsNoTarget()
        {
            Assert.IsNull(Read(Facts(isActiveTargetable: false, isOfActiveVessel: true)));
        }

        [TestMethod]
        public void ActiveTargetableTargetOfTheActiveVessel_IsRead()
        {
            Assert.AreSame(Station, Read(Facts(isActiveTargetable: true, isOfActiveVessel: true)));
        }
    }
}
