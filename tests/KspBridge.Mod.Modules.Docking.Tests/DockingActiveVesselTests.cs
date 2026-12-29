using KspBridge.Mod.Core;
using KspBridge.Mod.Core.Tests;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Docking.Tests
{
    [TestClass]
    public sealed class DockingActiveVesselTests
    {
        [TestMethod]
        [DataRow(ApproachStepType.TypeName, "{}")]
        [DataRow(DockStepType.TypeName, "{\"part_id\":1,\"module_index\":0}")]
        public void ActiveOnlySteps_OnAnotherVessel_FailWithoutBeginning(string type, string parameters)
        {
            int worlds = 0;
            IStepType stepType = type == ApproachStepType.TypeName
                ? new ApproachStepType(new EventLog(() => 0), context =>
                {
                    worlds++;
                    return new FakeApproachWorld();
                })
                : (IStepType)new DockStepType(context =>
                {
                    worlds++;
                    return new FakeDockWorld();
                });

            ActiveOnlyStepCheck.FailsOnAnotherVessel(stepType, parameters);

            Assert.AreEqual(0, worlds);
        }
    }
}
