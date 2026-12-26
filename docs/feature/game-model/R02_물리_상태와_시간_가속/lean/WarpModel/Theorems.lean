import WarpModel.Warp
import WarpModel.Range
import WarpModel.Frame
import WarpModel.Control
import WarpModel.BodyTransition

/-! 다른 증명이 가져다 쓰는 정리. 요구사항 ID 이름의 정리는 `WarpRequirements`에 있다. -/

namespace WarpModel

section
variable {Elements Motion Time : Type}

theorem Tracked.coast_elements (evaluate : Elements → Time → Motion) (times : List Time)
    (s : Tracked Elements Motion) : (s.coast evaluate times).elements = s.elements := by
  unfold Tracked.coast
  induction times generalizing s with
  | nil => rfl
  | cons t rest ih => rw [List.foldl_cons, ih]

theorem Tracked.coast_motion (evaluate : Elements → Time → Motion) (times : List Time) (last : Time)
    (s : Tracked Elements Motion) :
    (s.coast evaluate (times ++ [last])).motion = evaluate s.elements last := by
  have kept := s.coast_elements evaluate times
  unfold Tracked.coast at *
  rw [List.foldl_append]
  simp [kept]

end

private theorem lowerWhile_spec (bad : Nat → Prop) [DecidablePred bad] (n : Nat) :
    lowerWhile bad n ≤ n ∧ (lowerWhile bad n ≠ 0 → ¬ bad (lowerWhile bad n)) ∧
      ∀ i, lowerWhile bad n < i → i ≤ n → bad i := by
  induction n with
  | zero =>
    simp [lowerWhile]
    omega
  | succ n ih =>
    unfold lowerWhile
    split
    · rename_i h
      refine ⟨by omega, ih.2.1, fun i above within => ?_⟩
      by_cases top : i = n + 1
      · exact top ▸ h
      · exact ih.2.2 i above (by omega)
    · rename_i h
      exact ⟨by omega, fun _ => h, fun i above within => by omega⟩

section
variable {α : Type} [NatCast α] [Add α] [Sub α] [Mul α] [Div α] [LT α] [DecidableEq α]

theorem WarpInput.allowedStep_blocked (f : WarpInput α) (requested : Nat) (h : f.Blocked) :
    f.allowedStep requested = 0 := by
  simp [WarpInput.allowedStep, h]

theorem WarpInput.allowedStep_clear (f : WarpInput α) (requested : Nat) (blocked : ¬ f.Blocked)
    (flying : f.landedOrSplashed = false) (descends : ¬ f.Descends requested)
    (clear : f.ClearPeriapsis) (transition : ¬ f.TransitionNear) :
    f.allowedStep requested = requested := by
  cases requested with
  | zero => simp [WarpInput.allowedStep]
  | succ n =>
    simp [WarpInput.allowedStep, WarpInput.capNearTransition, blocked, flying, clear, transition,
      lowerWhile, descends]

theorem WarpInput.allowedStep_low (f : WarpInput α) (requested : Nat) (blocked : ¬ f.Blocked)
    (flying : f.landedOrSplashed = false) (low : ¬ f.ClearPeriapsis)
    (transition : ¬ f.TransitionNear) :
    f.allowedStep requested ≤ requested ∧
      (f.allowedStep requested ≠ 0 → ¬ f.BelowLimit (f.allowedStep requested)) ∧
      ∀ i, f.allowedStep requested < i → i ≤ requested → f.Descends i ∨ f.BelowLimit i := by
  by_cases zero : requested = 0
  · subst zero
    simp [WarpInput.allowedStep]
    omega
  · simp only [WarpInput.allowedStep, WarpInput.capNearTransition, blocked, flying, low, transition,
      zero]
    simp only [or_self, ite_false, Bool.false_eq_true, and_false]
    have outside := @lowerWhile_spec f.Descends (fun _ => Classical.propDecidable _) requested
    have limited := @lowerWhile_spec f.BelowLimit (fun _ => Classical.propDecidable _)
      (@lowerWhile f.Descends (fun _ => Classical.propDecidable _) requested)
    refine ⟨Nat.le_trans limited.1 outside.1, limited.2.1, fun i above within => ?_⟩
    by_cases le : i ≤ @lowerWhile f.Descends (fun _ => Classical.propDecidable _) requested
    · exact .inr (limited.2.2 i above le)
    · exact .inl (outside.2.2 i (by omega) within)

theorem WarpInput.allowedStep_near_transition (f : WarpInput α) (requested : Nat)
    (h : f.TransitionNear) : railsRates.getD (f.allowedStep requested) 0 ≤ 50 := by
  have capped : f.allowedStep requested ≤ 3 := by
    have cap : ∀ i, f.capNearTransition i ≤ 3 := fun i => by
      simp only [WarpInput.capNearTransition, h, and_true]
      split <;> omega
    unfold WarpInput.allowedStep
    split
    · omega
    · split
      · exact cap _
      · exact cap _
  generalize f.allowedStep requested = step at capped
  match step, capped with
  | 0, _ => decide
  | 1, _ => decide
  | 2, _ => decide
  | 3, _ => decide

end

section
variable {α : Type} [NatCast α] [LT α]

theorem unpackDistance_lt_packDistance (situation : Situation) :
    unpackDistance situation < packDistance situation := by
  cases situation <;> decide

theorem unpackDistance_lt_unloadDistance (situation : Situation) :
    unpackDistance situation < unloadDistance situation := by
  cases situation <;> decide

theorem Neighbor.nextMode_rails (n : Neighbor α) (mode : Mode) (free : n.overrideOrbit = false)
    (h : n.railsWarp = true ∨ n.Far ∨ n.BeyondUnload) :
    n.nextMode mode = .rails := by
  simp [Neighbor.nextMode, free, h]

theorem Neighbor.nextMode_physics (n : Neighbor α) (mode : Mode) (free : n.overrideOrbit = false)
    (rails : n.railsWarp = false) (far : ¬ n.Far) (loaded : ¬ n.BeyondUnload) (near : n.Near)
    (physics : n.physicsWarp = false) :
    n.nextMode mode = .physics := by
  simp [Neighbor.nextMode, *]

theorem Neighbor.nextMode_same (n : Neighbor α) (mode : Mode) (free : n.overrideOrbit = false)
    (rails : n.railsWarp = false) (far : ¬ n.Far) (loaded : ¬ n.BeyondUnload)
    (h : ¬ n.Near ∨ n.physicsWarp = true) :
    n.nextMode mode = mode := by
  rcases h with h | h <;> simp [Neighbor.nextMode, *]

theorem Neighbor.nextMode_override (n : Neighbor α) (mode : Mode)
    (override : n.overrideOrbit = true) :
    (n.BeyondUnload → n.nextMode mode = .rails) ∧
      (¬ n.BeyondUnload → n.nextMode mode = mode) := by
  constructor <;> intro h <;> simp [Neighbor.nextMode, override, h]

theorem Neighbor.removed_after_nextMode (n : Neighbor α) (mode : Mode) (inFlightScene : Bool)
    (pressure : α) (free : n.overrideOrbit = false) (far : n.Far)
    (asymm : ∀ a b : α, a < b → ¬ b < a) (dense : ((1 : Nat) : α) < pressure) :
    n.Removed (n.nextMode mode) false inFlightScene pressure := by
  exact ⟨n.nextMode_rails mode free (.inr (.inl far)), free, rfl, dense,
    fun near => asymm _ _ far near.2⟩

theorem Neighbor.not_removed (n : Neighbor α) (mode : Mode) (landedOrSplashed inFlightScene : Bool)
    (pressure : α)
    (h : mode = .physics ∨ n.overrideOrbit = true ∨ landedOrSplashed = true ∨
      ¬ ((1 : Nat) : α) < pressure ∨
      (inFlightScene = true ∧
        n.distance < ((packDistance n.situation : Nat) : α))) :
    ¬ n.Removed mode landedOrSplashed inFlightScene pressure := by
  rintro ⟨rails, free, flying, dense, away⟩
  rcases h with h | h | h | h | h
  · simp [h] at rails
  · simp [h] at free
  · simp [h] at flying
  · exact h dense
  · exact away h

end

section
variable {Elements Motion α : Type} [Add α] [Mul α]

theorem FrameState.physicsFrames_mode (evaluate : Elements → α → Motion)
    (fit : Motion → α → Elements) (s : FrameState Elements Motion α)
    (frames : List (PhysicsFrame Motion α)) :
    (s.physicsFrames evaluate fit frames).mode = s.mode := by
  unfold FrameState.physicsFrames
  induction frames generalizing s with
  | nil => rfl
  | cons p rest ih => rw [List.foldl_cons, ih]; rfl

theorem FrameState.physicsFrames_concat (evaluate : Elements → α → Motion)
    (fit : Motion → α → Elements) (s : FrameState Elements Motion α)
    (frames : List (PhysicsFrame Motion α)) (p : PhysicsFrame Motion α) :
    s.physicsFrames evaluate fit (frames ++ [p]) =
      (s.physicsFrames evaluate fit frames).physicsFrame evaluate fit p := by
  simp [FrameState.physicsFrames]

end

theorem WarpControl.apply_accepted (high low : Bool) (control : WarpControl)
    (current requested : WarpSetting) (h : control.accepted high low = true) :
    control.apply high low current requested = requested := by
  simp [WarpControl.apply, h]

theorem WarpControl.apply_refused (high low : Bool) (control : WarpControl)
    (current requested : WarpSetting) (h : control.accepted high low = false) :
    control.apply high low current requested = current := by
  simp [WarpControl.apply, h]

section
variable {Elements Motion α : Type} [Add α] [Mul α]

theorem FrameState.clockedFrames_concat (evaluate : Elements → α → Motion)
    (fit : Motion → α → Elements) (s : FrameState Elements Motion α)
    (frames : List (PhysicsFrame Motion α × Option α)) (frame : PhysicsFrame Motion α × Option α) :
    s.clockedFrames evaluate fit (frames ++ [frame]) =
      (s.clockedFrames evaluate fit frames).clockedFrame evaluate fit frame := by
  simp [FrameState.clockedFrames]

theorem FrameState.clockedFrames_mode (evaluate : Elements → α → Motion)
    (fit : Motion → α → Elements) (s : FrameState Elements Motion α)
    (frames : List (PhysicsFrame Motion α × Option α)) :
    (s.clockedFrames evaluate fit frames).mode = s.mode := by
  induction frames generalizing s with
  | nil => rfl
  | cons frame rest ih => exact ih (s.clockedFrame evaluate fit frame)

/-- 시각을 고쳐 놓지 않으면 `physicsFrames`와 같다. -/
theorem FrameState.clockedFrames_uncorrected (evaluate : Elements → α → Motion)
    (fit : Motion → α → Elements) (s : FrameState Elements Motion α)
    (frames : List (PhysicsFrame Motion α)) :
    s.clockedFrames evaluate fit (frames.map fun p => (p, none)) =
      s.physicsFrames evaluate fit frames := by
  induction frames generalizing s with
  | nil => rfl
  | cons p rest ih => exact ih (s.physicsFrame evaluate fit p)

end

section
variable {Body Elements Position Velocity α : Type} [LE α]

theorem RailsOrbit.frame_stay (rules : OrbitRules Body Elements Position Velocity α)
    (s : RailsOrbit Body Elements Position Velocity) (f : RailsFrame α)
    (h : s.reached rules f = s.body ∨ f.Held) :
    s.frame rules f = ⟨s.body, s.elements, s.body, (rules.evaluate s.body s.elements f.time).1,
      some (rules.evaluate s.body s.elements f.time).2⟩ := by
  simp [RailsOrbit.frame, h]

theorem RailsOrbit.frame_change (rules : OrbitRules Body Elements Position Velocity α)
    (s : RailsOrbit Body Elements Position Velocity) (f : RailsFrame α)
    (other : s.reached rules f ≠ s.body) (free : ¬ f.Held) :
    s.frame rules f = ⟨s.reached rules f,
      s.elementsAround rules (s.reached rules f) f.boundary, s.body,
      (rules.evaluate s.body s.elements f.time).1, none⟩ := by
  simp [RailsOrbit.frame, other, free]

/-- 기준 천체를 바꾸지 못하는 동안은 몇 번을 지나도 기준 천체와 요소가 그대로다. -/
theorem RailsOrbit.frames_held (rules : OrbitRules Body Elements Position Velocity α)
    (s : RailsOrbit Body Elements Position Velocity) (frames : List (RailsFrame α))
    (held : ∀ f ∈ frames, f.Held) :
    (s.frames rules frames).body = s.body ∧ (s.frames rules frames).elements = s.elements := by
  induction frames generalizing s with
  | nil => exact ⟨rfl, rfl⟩
  | cons f rest ih =>
    have := ih (s.frame rules f) (fun g mem => held g (List.mem_cons_of_mem _ mem))
    rw [s.frame_stay rules f (.inr (held f List.mem_cons_self))] at this
    simpa [RailsOrbit.frames, s.frame_stay rules f (.inr (held f List.mem_cons_self))] using this

end

end WarpModel
