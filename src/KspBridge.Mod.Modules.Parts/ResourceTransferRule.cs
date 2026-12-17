using System;
using System.Globalization;

namespace KspBridge.Mod.Modules.Parts
{
    /// <summary>The direction a part's resource may flow in, as the game's PartResource.FlowMode.</summary>
    public enum ResourceFlowDirection
    {
        None,
        Out,
        In,
        Both,
    }

    /// <summary>One end of a transfer: a part's resource as the game holds it.</summary>
    public readonly struct TransferEnd
    {
        public TransferEnd(uint partId, double amount, double max, bool visible, ResourceFlowDirection flow)
        {
            PartId = partId;
            Amount = amount;
            Max = max;
            Visible = visible;
            Flow = flow;
        }

        public uint PartId { get; }
        public double Amount { get; }
        public double Max { get; }

        /// <summary>PartResource.isVisible.</summary>
        public bool Visible { get; }

        public ResourceFlowDirection Flow { get; }
    }

    /// <summary>What the game says that decides whether a resource can be transferred between two parts of the active vessel.</summary>
    public readonly struct ResourceTransferInput
    {
        public ResourceTransferInput(string resourceName, TransferEnd from, TransferEnd to, bool transferModeIsNone, bool fuelTransferUnlocked,
            bool obeyCrossfeed, bool senderCanCrossfeedToReceiver, bool receiverCanCrossfeedToSender)
        {
            ResourceName = resourceName;
            From = from;
            To = to;
            TransferModeIsNone = transferModeIsNone;
            FuelTransferUnlocked = fuelTransferUnlocked;
            ObeyCrossfeed = obeyCrossfeed;
            SenderCanCrossfeedToReceiver = senderCanCrossfeedToReceiver;
            ReceiverCanCrossfeedToSender = receiverCanCrossfeedToSender;
        }

        public string ResourceName { get; }
        public TransferEnd From { get; }
        public TransferEnd To { get; }

        /// <summary>The resource definition's transfer mode is NONE.</summary>
        public bool TransferModeIsNone { get; }

        /// <summary>The research and development facility level unlocks fuel transfer.</summary>
        public bool FuelTransferUnlocked { get; }

        /// <summary>The game setting ResourceTransferObeyCrossfeed.</summary>
        public bool ObeyCrossfeed { get; }

        /// <summary>Part.CanCrossfeed called on the sending part for the receiving part; looked at only when <see cref="ObeyCrossfeed"/> is on.</summary>
        public bool SenderCanCrossfeedToReceiver { get; }

        /// <summary>Part.CanCrossfeed called on the receiving part for the sending part; looked at only when <see cref="ObeyCrossfeed"/> is on.</summary>
        public bool ReceiverCanCrossfeedToSender { get; }
    }

    /// <summary>The amount to move, or why the resource cannot be transferred: exactly one of the two.</summary>
    public sealed class ResourceTransferDecision
    {
        private ResourceTransferDecision(double moved, string rejection)
        {
            Moved = moved;
            Rejection = rejection;
        }

        /// <summary>The amount to move; meaningful only when <see cref="Rejection"/> is null.</summary>
        public double Moved { get; }

        /// <summary>The unmet condition, naming the part and the resource, or null when the resource can be transferred.</summary>
        public string Rejection { get; }

        public static ResourceTransferDecision Move(double moved) => new ResourceTransferDecision(moved, null);

        public static ResourceTransferDecision Reject(string rejection) => new ResourceTransferDecision(0, rejection);
    }

    /// <summary>
    /// Whether a resource can be transferred between two parts of the active vessel and how much moves, by the game's transfer
    /// rules written without the game so they can be tested. The resource's flow lock (flowState), the vessel's control state
    /// and time warp play no part.
    /// </summary>
    public static class ResourceTransferRule
    {
        /// <summary>
        /// The first unmet condition (checked in this order: resource shown, transfer mode, facility level, crossfeed, flow
        /// direction), or the amount to move: the requested amount but at most the amount that can be moved, or
        /// the amount that can be moved when none is requested.
        /// </summary>
        public static ResourceTransferDecision Judge(ResourceTransferInput input, double? requested)
        {
            string unmet = FirstUnmetCondition(input);
            if (unmet != null)
                return ResourceTransferDecision.Reject(unmet);

            double movable = Movable(input.From, input.To);
            double moved = requested.HasValue ? Math.Min(requested.Value, movable) : movable;
            return ResourceTransferDecision.Move(moved);
        }

        /// <summary>The smaller of the sender's amount and the receiver's free room (maximum minus amount), never below 0.</summary>
        public static double Movable(TransferEnd from, TransferEnd to)
            => Math.Max(0, Math.Min(from.Amount, to.Max - to.Amount));

        private static string FirstUnmetCondition(ResourceTransferInput input)
        {
            string resource = input.ResourceName;
            if (input.From.Max == 0 || !input.From.Visible)
                return NotShown(input.From, resource);
            if (input.To.Max == 0 || !input.To.Visible)
                return NotShown(input.To, resource);

            if (input.TransferModeIsNone)
                return "the game does not transfer " + resource + " (its transfer mode is NONE)";

            if (!input.FuelTransferUnlocked)
                return "fuel transfer is not unlocked at this research and development facility level";

            if (input.ObeyCrossfeed && !input.SenderCanCrossfeedToReceiver)
                return "part " + Show(input.From.PartId) + " cannot crossfeed " + resource + " to part " + Show(input.To.PartId)
                    + " (the game's setting makes transfers obey crossfeed)";
            if (input.ObeyCrossfeed && !input.ReceiverCanCrossfeedToSender)
                return "part " + Show(input.To.PartId) + " cannot crossfeed " + resource + " to part " + Show(input.From.PartId)
                    + " (the game's setting makes transfers obey crossfeed)";

            if (input.From.Flow != ResourceFlowDirection.Out && input.From.Flow != ResourceFlowDirection.Both)
                return resource + " of part " + Show(input.From.PartId) + " cannot flow out (its flow mode is "
                    + input.From.Flow.ToString() + ")";
            if (input.To.Flow != ResourceFlowDirection.In && input.To.Flow != ResourceFlowDirection.Both)
                return resource + " of part " + Show(input.To.PartId) + " cannot flow in (its flow mode is "
                    + input.To.Flow.ToString() + ")";

            return null;
        }

        private static string NotShown(TransferEnd end, string resource)
            => resource + " of part " + Show(end.PartId) + " is not shown by the game's part window (its maximum is 0 or it is hidden)";

        private static string Show(uint partId) => partId.ToString(CultureInfo.InvariantCulture);
    }
}
