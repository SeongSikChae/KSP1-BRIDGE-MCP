using KspBridge.Mod.Core;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Collections.Generic;
using System.Linq;

namespace KspBridge.Mod.Modules.Editor.Tests
{
    [TestClass]
    public sealed class CrewSeatingTests
    {
        private static CrewLayout Layout(params (uint id, string[] seats)[] parts)
            => new CrewLayout(parts.Select(p => new CrewPartSeats(p.id, "part" + p.id, p.seats)));

        private static string[] Seats(CrewLayout layout, uint id) => layout.Find(id).Seats.ToArray();

        private static void AssertSeats(CrewLayout layout, uint id, params string[] expected)
            => CollectionAssert.AreEqual(expected, Seats(layout, id));

        [TestMethod]
        public void Assign_WithSeat_SeatsCrewAndLeavesInputUnchanged()
        {
            CrewLayout input = Layout((1, new string[3]), (2, new string[4]));
            CrewLayout result = CrewSeating.Assign(input, 1, "Jeb", 1);
            AssertSeats(result, 1, null, "Jeb", null);
            AssertSeats(result, 2, null, null, null, null);
            AssertSeats(input, 1, null, null, null);
            Assert.AreEqual("part1", result.Find(1).PartName);
        }

        [TestMethod]
        public void Assign_NoSeat_TakesSmallestEmptySeat()
        {
            AssertSeats(CrewSeating.Assign(Layout((1, new[] { null, null, "A" })), 1, "Jeb", null), 1, "Jeb", null, "A");
            AssertSeats(CrewSeating.Assign(Layout((1, new[] { "A", null, "B" })), 1, "Jeb", null), 1, "A", "Jeb", "B");
            AssertSeats(CrewSeating.Assign(Layout((1, new[] { null, "A", null })), 1, "Jeb", null), 1, "Jeb", "A", null);
        }

        [TestMethod]
        public void Remove_SeatedCrew_EmptiesItsSeat()
        {
            CrewLayout input = Layout((1, new[] { "A", "B", null }), (2, new[] { "C" }));
            CrewLayout result = CrewSeating.Remove(input, "B");
            AssertSeats(result, 1, "A", null, null);
            AssertSeats(result, 2, "C");
            AssertSeats(input, 1, "A", "B", null);
        }

        [TestMethod]
        public void CheckCandidate_RefusesUnknownNonCrewAndNotAvailable()
        {
            CrewSeating.CheckCandidate("A", true, "Crew", "Available");
            CrewSeating.CheckCandidate("A", true, "Tourist", "Available");
            Assert.ThrowsExactly<BridgeException>(() => CrewSeating.CheckCandidate("A", false, null, null));
            foreach (string type in new[] { "Applicant", "Unowned" })
                Assert.ThrowsExactly<BridgeException>(() => CrewSeating.CheckCandidate("A", true, type, "Available"));
            foreach (string status in new[] { "Assigned", "Dead", "Missing" })
                Assert.ThrowsExactly<BridgeException>(() => CrewSeating.CheckCandidate("A", true, "Crew", status));
        }

        [TestMethod]
        public void Assign_UnknownPart_BadRequest()
        {
            CrewLayout input = Layout((1, new string[3]));
            Assert.AreEqual("bad_request", Assert.ThrowsExactly<BridgeException>(() => CrewSeating.Assign(input, 99, "Jeb", 0)).Code);
            Assert.ThrowsExactly<BridgeException>(() => CrewSeating.Assign(input, 99, "Jeb", null));
            Assert.ThrowsExactly<BridgeException>(() => CrewSeating.Assign(Layout(), 99, "Jeb", 0));
            AssertSeats(input, 1, null, null, null);
        }

        [TestMethod]
        public void Assign_SeatOutOfRange_BadRequest()
        {
            CrewLayout input = Layout((1, new string[3]));
            Assert.ThrowsExactly<BridgeException>(() => CrewSeating.Assign(input, 1, "Jeb", -1));
            Assert.ThrowsExactly<BridgeException>(() => CrewSeating.Assign(input, 1, "Jeb", 3));
            AssertSeats(input, 1, null, null, null);
        }

        [TestMethod]
        public void Assign_OccupiedSeatOrNoEmptySeat_BadRequest()
        {
            CrewLayout input = Layout((1, new[] { "A", "B", "C" }), (2, new[] { null, "D" }));
            Assert.ThrowsExactly<BridgeException>(() => CrewSeating.Assign(input, 2, "Jeb", 1));
            Assert.ThrowsExactly<BridgeException>(() => CrewSeating.Assign(input, 1, "Jeb", null));
            AssertSeats(input, 2, null, "D");
        }

        [TestMethod]
        public void Assign_AlreadySeatedElsewhere_RefusalTellsToRemoveFirst()
        {
            CrewLayout input = Layout((1, new[] { "A", null, "B" }), (2, new[] { null, "D" }));
            BridgeException otherPart = Assert.ThrowsExactly<BridgeException>(() => CrewSeating.Assign(input, 2, "A", 0));
            BridgeException otherSeat = Assert.ThrowsExactly<BridgeException>(() => CrewSeating.Assign(input, 1, "A", 1));
            BridgeException noSeat = Assert.ThrowsExactly<BridgeException>(() => CrewSeating.Assign(input, 1, "D", null));
            BridgeException taken = Assert.ThrowsExactly<BridgeException>(() => CrewSeating.Assign(input, 1, "A", 2));
            foreach (BridgeException refusal in new[] { otherPart, otherSeat, noSeat, taken })
            {
                Assert.AreEqual("bad_request", refusal.Code);
                StringAssert.Contains(refusal.Message, "editor_remove_crew");
            }
        }

        [TestMethod]
        public void Remove_NotSeated_BadRequest()
        {
            CrewLayout input = Layout((1, new[] { "A", null }));
            Assert.AreEqual("bad_request", Assert.ThrowsExactly<BridgeException>(() => CrewSeating.Remove(input, "Jeb")).Code);
            Assert.ThrowsExactly<BridgeException>(() => CrewSeating.Remove(input, "a"));
            Assert.ThrowsExactly<BridgeException>(() => CrewSeating.Remove(Layout(), "Jeb"));
            AssertSeats(input, 1, "A", null);
        }

        [TestMethod]
        public void Assign_SameSeatAgain_ReturnsSameLayout()
        {
            CrewLayout input = Layout((1, new[] { "A", "B", null }));
            CrewLayout result = CrewSeating.Assign(input, 1, "B", 1);
            Assert.IsTrue(result.SameAs(input));
            AssertSeats(result, 1, "A", "B", null);
            Assert.ThrowsExactly<BridgeException>(() => CrewSeating.Assign(input, 1, "B", null));
        }

        [TestMethod]
        public void SameAs_ComparesPartsAndSeats()
        {
            CrewLayout a = Layout((1, new[] { "A", null }));
            Assert.IsTrue(a.SameAs(Layout((1, new[] { "A", null }))));
            Assert.IsFalse(a.SameAs(Layout((1, new[] { null, "A" }))));
            Assert.IsFalse(a.SameAs(Layout((1, new[] { "A", null }), (2, new string[1]))));
        }
    }
}
