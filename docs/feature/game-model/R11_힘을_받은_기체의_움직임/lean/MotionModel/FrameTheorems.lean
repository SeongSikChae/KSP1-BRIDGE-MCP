module

public import CouplingModel.Real
public import MotionModel.Force
public import MotionModel.Frame

/-! 부품의 힘을 합친 가속도, 프레임마다의 움직임, 좌표계 전환, 공력에 쓰는 속도의 정리. -/

@[expose] public section

namespace MotionModel

open OrbitModel AeroModel PropulsionModel AttitudeModel CouplingModel

theorem totalMass_pos {parts : List (LoadedPart ℝ)} (hne : parts ≠ [])
    (hmass : ∀ p ∈ parts, 0 < p.mass) : 0 < totalMass parts := by
  rw [totalMass, total_eq]
  exact List.sum_pos _ (by simpa using hmass) (by simpa using hne)

private theorem weighted_sum (fall : V3 ℝ) (parts : List (LoadedPart ℝ))
    (hmass : ∀ p ∈ parts, 0 < p.mass) :
    sumVectors (parts.map fun p => p.mass • p.acceleration fall) =
      totalMass parts • fall + (outsideForce parts + jointForce parts) := by
  induction parts with
  | nil => simp [totalMass, outsideForce, jointForce, total_eq, sumVectors_nil, v3_zero, v3_add,
      v3_smul]
  | cons p rest ih =>
    have hp : p.mass ≠ 0 := (hmass p (by simp)).ne'
    have ih := ih fun q hq => hmass q (by simp [hq])
    rw [List.map_cons, sumVectors_cons, ih]
    simp only [totalMass, outsideForce, jointForce, total_eq, List.map_cons, sumVectors_cons,
      List.sum_cons, LoadedPart.acceleration, acceleration, v3_add, v3_smul, num_nat, V3.mk.injEq]
    refine ⟨?_, ?_, ?_⟩ <;> push_cast <;> field_simp <;> ring

/-- 이어진 부품끼리 주고받는 힘의 합이 0이면, 질량 중심은 모든 바깥 힘을 받는 한 물체처럼 움직인다. -/
theorem massCenterAcceleration_eq (fall : V3 ℝ) {parts : List (LoadedPart ℝ)} (hne : parts ≠ [])
    (hmass : ∀ p ∈ parts, 0 < p.mass) (hjoint : jointForce parts = zeroVector) :
    massCenterAcceleration fall parts =
      acceleration fall (totalMass parts) (outsideForce parts) := by
  have h := (totalMass_pos hne hmass).ne'
  rw [massCenterAcceleration, weighted_sum fall parts hmass, hjoint, v3_zero]
  simp only [acceleration, v3_add, v3_smul, num_nat, V3.mk.injEq]
  refine ⟨?_, ?_, ?_⟩ <;> push_cast <;> field_simp <;> ring

/-- `n`프레임 동안의 속도 변화는 프레임마다의 가속도 × 프레임 시간의 합이고, 위치 변화는 프레임마다의 새 속도 × 프레임
시간의 합이다. -/
theorem framePath_eq_sums (dt : ℕ → ℝ) (a : ℕ → State ℝ → V3 ℝ) (s : State ℝ) (n : ℕ) :
    (framePath dt a s n).v =
        s.v + sumVectors ((List.range n).map fun i => dt i • a i (framePath dt a s i)) ∧
      (framePath dt a s n).r =
        s.r + sumVectors ((List.range n).map fun i => dt i • (framePath dt a s (i + 1)).v) := by
  induction n with
  | zero => simp [framePath, sumVectors_nil, v3_zero, v3_add]
  | succ n ih =>
    simp only [List.range_succ, List.map_append, List.map_cons, List.map_nil, sumVectors_append,
      sumVectors_cons, sumVectors_nil, v3_zero]
    constructor
    · rw [framePath, frameStep]
      simp only [ih.1, v3_add, add_assoc, add_zero]
    · conv_lhs => rw [framePath, frameStep]
      conv_rhs => rw [framePath, frameStep]
      simp only [ih.2, v3_add, add_assoc, add_zero]

/-- 가속도와 프레임 시간이 바뀌지 않으면, 속도는 연속으로 움직인 것과 같고 위치는 지난 시간 × 프레임 시간 / 2 × 가속도만큼
앞선다. -/
theorem framePath_const (dt : ℝ) (a : V3 ℝ) (s : State ℝ) (n : ℕ) :
    (framePath (fun _ => dt) (fun _ _ => a) s n).v = (s.accelerate a (n * dt)).v ∧
      (framePath (fun _ => dt) (fun _ _ => a) s n).r =
        (s.accelerate a (n * dt)).r + (n * dt * dt / 2) • a := by
  have two : (Num.ofNat 2 : ℝ) = 2 := by norm_num [Num.ofNat]
  induction n with
  | zero => simp [framePath, State.accelerate, v3_add, v3_smul]
  | succ n ih =>
    simp only [framePath, frameStep, ih.1, ih.2, State.accelerate, two, v3_add, v3_smul,
      V3.mk.injEq]
    push_cast
    refine ⟨⟨?_, ?_, ?_⟩, ?_, ?_, ?_⟩ <;> ring

/-- 좌표계가 바뀌어도 기준 부품의 자리에 있는 것의 관성 속도는 그대로다. 질량 중심의 관성 속도는 기준 부품에서 질량 중심까지의
자리 차이와 각속도의 외적만큼 바뀐다. -/
theorem velocityAcrossFrames_inertial (omega place : V3 ℝ) (before after : Bool) (s : State ℝ) :
    inertialVelocity omega after ⟨s.r, velocityAcrossFrames omega place before after s.v⟩ =
      inertialVelocity omega before s +
        ((if after then 1 else 0) - (if before then 1 else 0) : ℝ) •
          omega.cross (s.r - place) := by
  cases before <;> cases after <;>
    simp [inertialVelocity, velocityAcrossFrames, v3_add, v3_sub, v3_smul, v3_cross] <;>
    refine ⟨?_, ?_, ?_⟩ <;> ring

/-- 중력을 다 받는 동안 궤도로 옮기는 프레임은 궤도의 다음 위치와 속도에 힘의 몫만 더한다. -/
theorem carriedStep_full (dt : ℝ) (onOrbit : State ℝ) (a : V3 ℝ) (s : State ℝ) :
    carriedStep 1 dt onOrbit a s =
      ⟨onOrbit.r + (dt * dt) • a, onOrbit.v + dt • a⟩ := by
  simp only [carriedStep, v3_add, v3_sub, v3_smul, State.mk.injEq, V3.mk.injEq]
  refine ⟨⟨?_, ?_, ?_⟩, ?_, ?_, ?_⟩ <;> ring

private theorem airflowVelocity_full (velocity : ℕ → V3 ℝ) {frame : ℕ} (h : 9 ≤ frame) :
    airflowVelocity velocity frame = (1 / 10 : ℝ) • sumVectors
      ((List.range 10).map fun ago => velocity (frame - ago)) := by
  unfold airflowVelocity
  rw [num_nat, num_nat]
  push_cast
  congr 2
  refine List.map_congr_left fun ago hago => ?_
  rw [ite_eq_left (by have := List.mem_range.1 hago; omega)]

/-- 최근 10프레임의 속도가 같으면 공력에 쓰는 속도도 그 속도다. -/
theorem airflowVelocity_const {velocity : ℕ → V3 ℝ} {frame : ℕ} (h : 9 ≤ frame) (v : V3 ℝ)
    (hv : ∀ ago < 10, velocity (frame - ago) = v) : airflowVelocity velocity frame = v := by
  rw [airflowVelocity_full velocity h,
    List.map_congr_left fun ago hago => hv ago (List.mem_range.1 hago)]
  simp [List.range, List.range.loop, sumVectors_cons, sumVectors_nil, v3_zero, v3_add, v3_smul]
  cases v
  simp only [V3.mk.injEq]
  refine ⟨?_, ?_, ?_⟩ <;> ring

/-- 최근 10프레임 동안 가속도가 같으면 공력에 쓰는 속도는 지금 속도보다 4.5프레임분의 속도 변화만큼 늦다. -/
theorem airflowVelocity_accelerating {velocity : ℕ → V3 ℝ} {frame : ℕ} (h : 9 ≤ frame) (dt : ℝ)
    (a : V3 ℝ)
    (hv : ∀ ago < 9, velocity (frame - ago) = velocity (frame - (ago + 1)) + dt • a) :
    airflowVelocity velocity frame = velocity frame - (9 / 2 * dt) • a := by
  have back : ∀ ago ≤ 9, velocity (frame - ago) = velocity frame - (ago * dt) • a := by
    intro ago hago
    induction ago with
    | zero => simp [v3_sub, v3_smul]
    | succ ago ih =>
      have step := hv ago (by omega)
      rw [ih (by omega)] at step
      have hx := congrArg V3.x step
      have hy := congrArg V3.y step
      have hz := congrArg V3.z step
      simp only [v3_add, v3_sub, v3_smul] at hx hy hz ⊢
      rw [show velocity (frame - (ago + 1)) = ⟨(velocity (frame - (ago + 1))).x,
        (velocity (frame - (ago + 1))).y, (velocity (frame - (ago + 1))).z⟩ from rfl]
      simp only [V3.mk.injEq]
      push_cast
      refine ⟨?_, ?_, ?_⟩ <;> linarith
  rw [airflowVelocity_full velocity h,
    List.map_congr_left fun ago hago => back ago (by have := List.mem_range.1 hago; omega)]
  simp only [List.range, List.range.loop, List.map_cons, List.map_nil, sumVectors_cons,
    sumVectors_nil, v3_zero, v3_add, v3_sub, v3_smul, V3.mk.injEq]
  push_cast
  refine ⟨?_, ?_, ?_⟩ <;> ring

/-! ## 궤도로 옮기지 않는 프레임 -/

/-- 한 프레임 동안 돈 만큼 어긋난 자리까지의 거리의 제곱. -/
theorem rotated_distance (w dt : ℝ) (r : V3 ℝ) :
    lengthSquared (rotateInto w (-dt) r - r) =
      2 * (1 - Real.cos (w * dt)) * (r.x * r.x + r.y * r.y) := by
  have angle : w * -dt = -(w * dt) := by ring
  have unit := Real.sin_sq_add_cos_sq (w * dt)
  simp only [lengthSquared, rotateInto, v3_sub, v3_dot]
  change (Real.cos (w * -dt) * r.x + Real.sin (w * -dt) * r.y - r.x) *
      (Real.cos (w * -dt) * r.x + Real.sin (w * -dt) * r.y - r.x) +
    (Real.cos (w * -dt) * r.y - Real.sin (w * -dt) * r.x - r.y) *
      (Real.cos (w * -dt) * r.y - Real.sin (w * -dt) * r.x - r.y) +
    (r.z - r.z) * (r.z - r.z) = _
  rw [angle, Real.cos_neg, Real.sin_neg]
  linear_combination (r.x * r.x + r.y * r.y) * unit

theorem decide_of_undrawn {c : OrbitCheck ℝ} {w dt : ℝ}
    (again : c.recomputed = recomputedState true false w dt c.now)
    (far : 1 / 10 ^ 10 ≤
      2 * (1 - Real.cos (w * dt)) * (c.now.r.x * c.now.r.x + c.now.r.y * c.now.r.y))
    (eligible : c.isEligible = true) (waiting : ℕ) : c.decide waiting = (false, 5) := by
  have wrong : c.isAccurate = false := by
    rw [← Bool.not_eq_true, OrbitCheck.isAccurate, Bool.and_eq_true, lt_iff, not_and_or]
    left
    rw [again, not_lt, num_decimal]
    change _ ≤ lengthSquared (rotateInto w (-dt) c.now.r - c.now.r)
    rw [rotated_distance]
    refine le_trans (le_of_eq ?_) far
    norm_num
  simp [OrbitCheck.decide, eligible, wrong]

/-- 어긋난 프레임과 그 뒤의 다섯 프레임에는 궤도로 옮기지 않는다. -/
theorem not_carried_after {check : ℕ → OrbitCheck ℝ} {n : ℕ}
    (wrong : ∀ waiting, (check n).decide waiting = (false, 5)) {later : ℕ} (h : later ≤ 5) :
    (carryDecisions check (n + later)).1 = false := by
  have waits : ∀ k ≤ 5, (carryDecisions check (n + k)).1 = false ∧
      5 - k ≤ (carryDecisions check (n + k)).2 := by
    intro k hk
    induction k with
    | zero => cases n <;> simp [carryDecisions, wrong]
    | succ k ih =>
      have before := (ih (by omega)).2
      rw [← Nat.add_assoc, carryDecisions, OrbitCheck.decide]
      split_ifs <;> simp <;> omega
  exact (waits later h).1

end MotionModel
