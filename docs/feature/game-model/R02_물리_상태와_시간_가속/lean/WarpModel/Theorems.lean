import WarpModel.Warp
import WarpModel.Range

/-! 다른 증명이 가져다 쓰는 정리. 요구사항 ID 이름의 정리는 `WarpRequirements`에 있다. -/

namespace WarpModel

section
variable {Elements Motion Time : Type}

theorem Tracked.coast_elements (evaluate : Elements → Time → Motion) (times : List Time)
    (s : Tracked Elements Motion) : (s.coast evaluate times).elements = s.elements := by
  sorry

theorem Tracked.coast_motion (evaluate : Elements → Time → Motion) (times : List Time) (last : Time)
    (s : Tracked Elements Motion) :
    (s.coast evaluate (times ++ [last])).motion = evaluate s.elements last := by
  sorry

end

section
variable {α : Type} [NatCast α] [Add α] [Sub α] [Mul α] [Div α] [LT α] [DecidableEq α]

theorem WarpInput.allowedStep_blocked (f : WarpInput α) (requested : Nat) (h : f.Blocked) :
    f.allowedStep requested = 0 := by
  sorry

theorem WarpInput.allowedStep_clear (f : WarpInput α) (requested : Nat) (blocked : ¬ f.Blocked)
    (flying : f.landedOrSplashed = false) (descends : ¬ f.Descends requested)
    (clear : f.ClearPeriapsis) (transition : ¬ f.TransitionNear) :
    f.allowedStep requested = requested := by
  sorry

theorem WarpInput.allowedStep_low (f : WarpInput α) (requested : Nat) (blocked : ¬ f.Blocked)
    (flying : f.landedOrSplashed = false) (low : ¬ f.ClearPeriapsis)
    (transition : ¬ f.TransitionNear) :
    f.allowedStep requested ≤ requested ∧
      (f.allowedStep requested ≠ 0 → ¬ f.BelowLimit (f.allowedStep requested)) ∧
      ∀ i, f.allowedStep requested < i → i ≤ requested → f.Descends i ∨ f.BelowLimit i := by
  sorry

theorem WarpInput.allowedStep_near_transition (f : WarpInput α) (requested : Nat)
    (h : f.TransitionNear) : railsRates.getD (f.allowedStep requested) 0 ≤ 50 := by
  sorry

end

section
variable {α : Type} [NatCast α] [LT α]

theorem unpackDistance_lt_packDistance (situation : Situation) :
    unpackDistance situation < packDistance situation := by
  sorry

theorem unpackDistance_lt_unloadDistance (situation : Situation) :
    unpackDistance situation < unloadDistance situation := by
  sorry

theorem Neighbor.nextMode_rails (n : Neighbor α) (mode : Mode)
    (h : n.railsWarp = true ∨ n.Far ∨ n.BeyondUnload) :
    n.nextMode mode = .rails := by
  sorry

theorem Neighbor.nextMode_physics (n : Neighbor α) (mode : Mode) (rails : n.railsWarp = false)
    (far : ¬ n.Far) (loaded : ¬ n.BeyondUnload) (near : n.Near) (physics : n.physicsWarp = false) :
    n.nextMode mode = .physics := by
  sorry

theorem Neighbor.nextMode_same (n : Neighbor α) (mode : Mode) (rails : n.railsWarp = false)
    (far : ¬ n.Far) (loaded : ¬ n.BeyondUnload) (h : ¬ n.Near ∨ n.physicsWarp = true) :
    n.nextMode mode = mode := by
  sorry

theorem Neighbor.removed_after_nextMode (n : Neighbor α) (mode : Mode) (inFlightScene : Bool)
    (pressure : α) (far : n.Far)
    (asymm : ∀ a b : α, a < b → ¬ b < a) (dense : ((1 : Nat) : α) < pressure) :
    n.Removed (n.nextMode mode) false inFlightScene pressure := by
  sorry

theorem Neighbor.not_removed (n : Neighbor α) (mode : Mode) (landedOrSplashed inFlightScene : Bool)
    (pressure : α)
    (h : mode = .physics ∨ landedOrSplashed = true ∨ ¬ ((1 : Nat) : α) < pressure ∨
      (inFlightScene = true ∧
        n.distance < ((packDistance n.situation : Nat) : α))) :
    ¬ n.Removed mode landedOrSplashed inFlightScene pressure := by
  sorry

end

end WarpModel
