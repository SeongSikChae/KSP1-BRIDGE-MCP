using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace KspBridge.Mod.Modules.Parts.Tests
{
    [TestClass]
    public sealed class ResourceTransferRuleTests
    {
        private const uint FromId = 11;
        private const uint ToId = 22;

        private static TransferEnd Sender(double amount = 60, double max = 100, bool visible = true, ResourceFlowDirection flow = ResourceFlowDirection.Both)
            => new TransferEnd(FromId, amount, max, visible, flow);

        private static TransferEnd Receiver(double amount = 30, double max = 100, bool visible = true, ResourceFlowDirection flow = ResourceFlowDirection.Both)
            => new TransferEnd(ToId, amount, max, visible, flow);

        private static ResourceTransferInput Input(TransferEnd? from = null, TransferEnd? to = null, bool transferModeIsNone = false,
            bool fuelTransferUnlocked = true, bool obeyCrossfeed = false, bool senderCanCrossfeed = true, bool receiverCanCrossfeed = true)
            => new ResourceTransferInput("LiquidFuel", from ?? Sender(), to ?? Receiver(), transferModeIsNone, fuelTransferUnlocked,
                obeyCrossfeed, senderCanCrossfeed, receiverCanCrossfeed);

        private static ResourceTransferDecision Judge(ResourceTransferInput input, double? requested = null)
            => ResourceTransferRule.Judge(input, requested);

        private static string RejectionOf(ResourceTransferInput input)
        {
            ResourceTransferDecision decision = Judge(input);
            Assert.IsNotNull(decision.Rejection, "the transfer should have been rejected");
            Assert.AreEqual(0, decision.Moved);
            return decision.Rejection;
        }

        [TestMethod]
        public void AllConditionsMet_NoAmount_MovesWhatCanBeMoved()
        {
            ResourceTransferDecision decision = Judge(Input());
            Assert.IsNull(decision.Rejection);
            Assert.AreEqual(60, decision.Moved, 1e-9);
        }

        [TestMethod]
        public void Movable_IsTheSmallerOfSenderAmountAndReceiverRoom()
        {
            Assert.AreEqual(60, Judge(Input(from: Sender(amount: 60), to: Receiver(amount: 10))).Moved, 1e-9);
            Assert.AreEqual(25, Judge(Input(from: Sender(amount: 60), to: Receiver(amount: 75))).Moved, 1e-9);
        }

        [TestMethod]
        public void SenderEmpty_MovesZeroWithoutRejection()
        {
            ResourceTransferDecision decision = Judge(Input(from: Sender(amount: 0)));
            Assert.IsNull(decision.Rejection);
            Assert.AreEqual(0, decision.Moved);
        }

        [TestMethod]
        public void ReceiverFull_MovesZeroWithoutRejection()
        {
            ResourceTransferDecision decision = Judge(Input(to: Receiver(amount: 100)));
            Assert.IsNull(decision.Rejection);
            Assert.AreEqual(0, decision.Moved);
        }

        [TestMethod]
        public void ReceiverAboveItsMaximum_MovesZeroNotNegative()
        {
            Assert.AreEqual(0, Judge(Input(to: Receiver(amount: 100.5))).Moved);
        }

        [TestMethod]
        public void AmountSmallerThanMovable_MovesTheAmount()
        {
            Assert.AreEqual(10, Judge(Input(), 10).Moved, 1e-9);
        }

        [TestMethod]
        public void AmountLargerThanMovable_MovesWhatCanBeMoved()
        {
            Assert.AreEqual(60, Judge(Input(), 1000).Moved, 1e-9);
        }

        [TestMethod]
        public void AmountEqualToMovable_MovesIt()
        {
            Assert.AreEqual(60, Judge(Input(), 60).Moved, 1e-9);
        }

        [TestMethod]
        public void AmountOnARejectedTransfer_MovesNothing()
        {
            ResourceTransferDecision decision = Judge(Input(transferModeIsNone: true), 10);
            Assert.IsNotNull(decision.Rejection);
            Assert.AreEqual(0, decision.Moved);
        }

        [TestMethod]
        public void SenderWithMaximumZero_IsRejectedNamingThePartAndResource()
        {
            string reason = RejectionOf(Input(from: Sender(max: 0)));
            StringAssert.Contains(reason, "11");
            StringAssert.Contains(reason, "LiquidFuel");
        }

        [TestMethod]
        public void ReceiverWithMaximumZero_IsRejectedNamingThePartAndResource()
        {
            string reason = RejectionOf(Input(to: Receiver(max: 0)));
            StringAssert.Contains(reason, "22");
            StringAssert.Contains(reason, "LiquidFuel");
        }

        [TestMethod]
        public void HiddenResourceOnTheSender_IsRejectedNamingThePart()
        {
            StringAssert.Contains(RejectionOf(Input(from: Sender(visible: false))), "11");
        }

        [TestMethod]
        public void HiddenResourceOnTheReceiver_IsRejectedNamingThePart()
        {
            StringAssert.Contains(RejectionOf(Input(to: Receiver(visible: false))), "22");
        }

        [TestMethod]
        public void TransferModeNone_IsRejectedNamingTheResource()
        {
            string reason = RejectionOf(Input(transferModeIsNone: true));
            StringAssert.Contains(reason, "LiquidFuel");
            StringAssert.Contains(reason, "NONE");
        }

        [TestMethod]
        public void FuelTransferNotUnlocked_IsRejected()
        {
            StringAssert.Contains(RejectionOf(Input(fuelTransferUnlocked: false)), "unlocked");
        }

        [TestMethod]
        public void CrossfeedSettingOn_SenderCannotCrossfeedToReceiver_IsRejected()
        {
            string reason = RejectionOf(Input(obeyCrossfeed: true, senderCanCrossfeed: false));
            StringAssert.Contains(reason, "crossfeed");
            StringAssert.Contains(reason, "11");
        }

        [TestMethod]
        public void CrossfeedSettingOn_ReceiverCannotCrossfeedToSender_IsRejected()
        {
            string reason = RejectionOf(Input(obeyCrossfeed: true, receiverCanCrossfeed: false));
            StringAssert.Contains(reason, "crossfeed");
            StringAssert.Contains(reason, "22");
        }

        [TestMethod]
        public void CrossfeedSettingOn_BothDirectionsAllowed_Passes()
        {
            Assert.IsNull(Judge(Input(obeyCrossfeed: true)).Rejection);
        }

        [TestMethod]
        public void CrossfeedSettingOff_CrossfeedAnswersAreIgnored()
        {
            Assert.IsNull(Judge(Input(obeyCrossfeed: false, senderCanCrossfeed: false, receiverCanCrossfeed: false)).Rejection);
        }

        [TestMethod]
        public void SenderFlowMode_InOrNone_IsRejected()
        {
            foreach (ResourceFlowDirection flow in new[] { ResourceFlowDirection.In, ResourceFlowDirection.None })
                StringAssert.Contains(RejectionOf(Input(from: Sender(flow: flow))), "11");
        }

        [TestMethod]
        public void SenderFlowMode_OutOrBoth_Passes()
        {
            foreach (ResourceFlowDirection flow in new[] { ResourceFlowDirection.Out, ResourceFlowDirection.Both })
                Assert.IsNull(Judge(Input(from: Sender(flow: flow))).Rejection);
        }

        [TestMethod]
        public void ReceiverFlowMode_OutOrNone_IsRejected()
        {
            foreach (ResourceFlowDirection flow in new[] { ResourceFlowDirection.Out, ResourceFlowDirection.None })
                StringAssert.Contains(RejectionOf(Input(to: Receiver(flow: flow))), "22");
        }

        [TestMethod]
        public void ReceiverFlowMode_InOrBoth_Passes()
        {
            foreach (ResourceFlowDirection flow in new[] { ResourceFlowDirection.In, ResourceFlowDirection.Both })
                Assert.IsNull(Judge(Input(to: Receiver(flow: flow))).Rejection);
        }

        [TestMethod]
        public void SenderOutAndReceiverIn_Passes()
        {
            Assert.IsNull(Judge(Input(from: Sender(flow: ResourceFlowDirection.Out), to: Receiver(flow: ResourceFlowDirection.In))).Rejection);
        }

        [TestMethod]
        public void SeveralConditionsUnmet_RejectsWithTheFirstInTheCheckOrder()
        {
            ResourceTransferInput everythingWrong = Input(from: Sender(max: 0), transferModeIsNone: true, fuelTransferUnlocked: false,
                obeyCrossfeed: true, senderCanCrossfeed: false);
            StringAssert.Contains(RejectionOf(everythingWrong), "not shown");

            ResourceTransferInput noShownProblem = Input(transferModeIsNone: true, fuelTransferUnlocked: false);
            StringAssert.Contains(RejectionOf(noShownProblem), "NONE");
        }
    }
}
