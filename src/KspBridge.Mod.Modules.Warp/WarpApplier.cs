using System;

namespace KspBridge.Mod.Modules.Warp
{
    /// <summary>
    /// Carries out a <see cref="WarpCommand"/> on the game. A rails rate index raised from 0 is not set at once but remembered here
    /// and set in a later render frame's LateUpdate (D01_08). The warp step and set_time_warp each own one for their game.
    /// </summary>
    internal sealed class WarpApplier
    {
        private readonly IWarpGame game;
        private readonly Action lateUpdate;

        /// <summary>The rails rate index decided in a physics frame and not set yet; set in the next LateUpdate (D01_08).</summary>
        private int? pending;

        public WarpApplier(IWarpGame game)
        {
            this.game = game;
            lateUpdate = OnLateUpdate;
        }

        public void Apply(WarpCommand command, WarpReading now)
        {
            if (!command.Change)
                return;
            if (command.SwitchMode)
            {
                if (now.Warping)
                    game.SetRate(0, instant: true);
                game.SetMode(command.Rails);
            }
            if (command.AtLateUpdate)
            {
                // D01_08: the rate is set in a later LateUpdate, not in this physics frame, so the game itself puts every vessel on
                // rails in the LateUpdate that sees it and no physics frame advances UT with a vessel still in the physics.
                if (!pending.HasValue)
                    game.AddLateUpdate(lateUpdate);
                pending = command.Index;
                return;
            }
            game.SetRate(command.Index, command.Instant);
        }

        /// <summary>Forgets the rate waiting for the LateUpdate, if there is one.</summary>
        public void Drop()
        {
            if (!pending.HasValue)
                return;
            pending = null;
            game.RemoveLateUpdate(lateUpdate);
        }

        /// <summary>The game's LateUpdate before OrbitPhysicsManager (D01_08).</summary>
        private void OnLateUpdate()
        {
            if (!pending.HasValue)
            {
                game.RemoveLateUpdate(lateUpdate);
                return;
            }
            // While the game overrides the orbits (a contract or mission makes a vessel) it puts no vessel on rails, so a rate set now
            // would run vessels in the physics at a rails rate. Ask again in the next render frame.
            if (game.OverrideOrbit)
                return;
            int index = pending.Value;
            pending = null;
            game.RemoveLateUpdate(lateUpdate);
            game.SetRate(index, instant: true);
        }
    }
}
