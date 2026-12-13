using Microsoft.VisualStudio.TestTools.UnitTesting;
using System.Linq;

namespace KspBridge.Mod.Modules.Editor.Tests
{
    [TestClass]
    public sealed class CrewCarryTests
    {
        private static CrewPartSeats Part(uint id, string name, params string[] seats) => new CrewPartSeats(id, name, seats);

        private static CrewPartShape Shape(uint id, string name, int seatCount) => new CrewPartShape(id, name, seatCount);

        private static string[] SeatsOf(CrewLayout layout, uint id) => layout.Find(id).Seats.ToArray();

        [TestMethod]
        public void Carry_KeepsSeatsOfPartsInBothShips()
        {
            CrewLayout before = new CrewLayout(new[]
            {
                Part(100001, "mk1-3pod", null, null, "Jeb"),
                Part(100002, "crewCabin", "Bill", null, "Bob", null),
            });
            CrewLayout result = CrewSeating.Carry(before, new[] { Shape(100002, "crewCabin", 4), Shape(100001, "mk1-3pod", 3) });

            CollectionAssert.AreEqual(new[] { null, null, "Jeb" }, SeatsOf(result, 100001));
            CollectionAssert.AreEqual(new[] { "Bill", null, "Bob", null }, SeatsOf(result, 100002));
            Assert.AreEqual("mk1-3pod", result.Find(100001).PartName);
            CollectionAssert.AreEqual(new uint[] { 100002, 100001 }, result.Parts.Select(p => p.Id).ToArray());
            CollectionAssert.AreEqual(new[] { null, null, "Jeb" }, SeatsOf(before, 100001));
            CollectionAssert.AreEqual(new[] { "Bill", null, "Bob", null }, SeatsOf(before, 100002));
        }

        [TestMethod]
        public void Carry_RestoringOriginalShipGivesBackTheBeforeLayout()
        {
            CrewLayout before = new CrewLayout(new[]
            {
                Part(100001, "mk1-3pod", "A", null, "B"),
                Part(100003, "crewCabin", null, "C", null, null),
            });
            // The rollback reloads the original ship: its crewable parts are exactly the ones the layout was read from.
            CrewLayout result = CrewSeating.Carry(before, before.Parts.Select(p => Shape(p.Id, p.PartName, p.Seats.Count)));
            Assert.IsTrue(result.SameAs(before));
        }

        [TestMethod]
        public void Carry_NewPartsAreEmpty()
        {
            CrewLayout before = new CrewLayout(new[]
            {
                Part(100001, "mk1-3pod", "A", "B", "C"),
                Part(100002, "crewCabin", "D", null, null, null),
            });
            CrewLayout result = CrewSeating.Carry(before, new[]
            {
                Shape(100001, "mk1-3pod", 3),
                Shape(100007, "crewCabin", 4),
                Shape(100002, "mk1-3pod", 3),
            });

            CollectionAssert.AreEqual(new[] { "A", "B", "C" }, SeatsOf(result, 100001));
            CollectionAssert.AreEqual(new string[4], SeatsOf(result, 100007));
            // Same id, other part: a new part, not the one that was there.
            CollectionAssert.AreEqual(new string[3], SeatsOf(result, 100002));
            Assert.AreEqual("mk1-3pod", result.Find(100002).PartName);

            // A part that is gone from the loaded ship leaves no seats behind.
            CrewLayout withoutCabin = CrewSeating.Carry(before, new[] { Shape(100001, "mk1-3pod", 3) });
            Assert.IsNull(withoutCabin.Find(100002));
            Assert.AreEqual(1, withoutCabin.Parts.Count);

            // Nothing before: every part of the loaded ship is empty.
            CrewLayout fromNothing = CrewSeating.Carry(new CrewLayout(new CrewPartSeats[0]), new[] { Shape(100001, "mk1-3pod", 3) });
            CollectionAssert.AreEqual(new string[3], SeatsOf(fromNothing, 100001));
        }

        [TestMethod]
        public void Apply_EmptyOriginal_DoesNotRestore()
        {
            Assert.IsFalse(CrewSeating.ShouldRestore(originalEmpty: true));
            Assert.IsTrue(CrewSeating.ShouldRestore(originalEmpty: false));
        }
    }
}
