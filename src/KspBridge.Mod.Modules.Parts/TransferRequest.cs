using KspBridge.Mod.Core;
using System;
using System.Collections.Generic;
using System.Globalization;

namespace KspBridge.Mod.Modules.Parts
{
    /// <summary>The request of transfer_resource: the two parts, the resource and, optionally, the amount to move.</summary>
    public sealed class TransferRequest
    {
        private TransferRequest(uint fromId, uint toId, string resource, double? amount)
        {
            FromId = fromId;
            ToId = toId;
            Resource = resource;
            Amount = amount;
        }

        public uint FromId { get; }
        public uint ToId { get; }
        public string Resource { get; }

        /// <summary>The amount asked for (above 0), or null when the request gives none.</summary>
        public double? Amount { get; }

        /// <summary>
        /// Reads from_id and to_id (whole numbers from 0 to 4294967295), resource (a string) and amount (a number above 0, may be
        /// left out) from the parsed request. A missing required field, one of the wrong type or an amount that is not above 0 is
        /// bad_request and names the field.
        /// </summary>
        public static TransferRequest Read(Dictionary<string, object> args)
        {
            uint fromId = ReadPartId(args, "from_id");
            uint toId = ReadPartId(args, "to_id");
            string resource = args.Str("resource", required: true);

            double? amount = args.Num("amount");
            if (amount.HasValue && !(amount.Value > 0))
                throw BridgeException.BadRequest("'amount' must be a number above 0, got " + Show(amount.Value));
            return new TransferRequest(fromId, toId, resource, amount);
        }

        private static uint ReadPartId(Dictionary<string, object> args, string field)
        {
            double id = args.Num(field, required: true).Value;
            if (double.IsNaN(id) || id != Math.Floor(id) || id < 0 || id > uint.MaxValue)
                throw BridgeException.BadRequest("'" + field + "' must be a part id (a whole number from 0 to 4294967295), got " + Show(id));
            return (uint)id;
        }

        private static string Show(double value) => value.ToString("R", CultureInfo.InvariantCulture);
    }
}
