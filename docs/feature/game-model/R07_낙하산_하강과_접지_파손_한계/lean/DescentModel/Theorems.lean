module

public import Mathlib.Tactic
public import Mathlib.MeasureTheory.Measure.Lebesgue.Basic
public import Mathlib.Probability.Independence.Basic
public import AeroModel.Theorems
public import DescentModel.Descent
public import DescentModel.Breakage
public import DescentModel.Building
public import DescentModel.Deployable
public import DescentModel.Terrain

/-! 다른 증명이 가져다 쓰는 정리. 요구사항 ID 이름의 정리는 `DescentRequirements`에 있다. -/

@[expose] public section

namespace DescentModel

open OrbitModel AeroModel

/-! ## `ℝ`에서 본 연산 -/

private theorem num_zero : @OfNat.ofNat ℝ 0 (wholeLiteral 0) = (0 : ℝ) := Nat.cast_zero
private theorem num_one : @OfNat.ofNat ℝ 1 (wholeLiteral 1) = (1 : ℝ) := Nat.cast_one
private theorem num_hundred : @OfNat.ofNat ℝ 100 (wholeLiteral 100) = (100 : ℝ) := by
  show ((100 : ℕ) : ℝ) = _; norm_num
private theorem num_decimal (digits places : ℕ) :
    @OfScientific.ofScientific ℝ decimalLiteral digits true places =
      (digits : ℝ) / ((10 ^ places : ℕ) : ℝ) := rfl
private theorem lt_eq (a b : ℝ) : OrderedNum.lt a b = decide (a < b) := by
  rw [Bool.eq_iff_iff]; simp [OrderedNum.lt]
private theorem least_eq (a b : ℝ) : least a b = min a b := by
  unfold least
  rw [lt_eq]
  by_cases h : b < a
  · simp [h, h.le]
  · simp [h, not_lt.1 h]
private theorem greatest_eq (a b : ℝ) : greatest a b = max a b := by
  unfold greatest
  rw [lt_eq]
  by_cases h : a < b
  · simp [h, h.le]
  · simp [h, not_lt.1 h]
private theorem clampUnit_eq (x : ℝ) : clampUnit x = max 0 (min 1 x) := by
  unfold clampUnit; rw [greatest_eq, least_eq, num_zero, num_one]
private theorem clampUnit_bounds (x : ℝ) : 0 ≤ clampUnit x ∧ clampUnit x ≤ 1 := by
  rw [clampUnit_eq]; exact ⟨le_max_left _ _, max_le zero_le_one (min_le_left _ _)⟩
private theorem isSame_eq (a b : ℝ) : isSame a b = decide (a = b) := by
  rw [Bool.eq_iff_iff]
  simp only [isSame, lt_eq, Bool.and_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, not_lt,
    decide_eq_true_eq]
  exact ⟨fun h => le_antisymm h.2 h.1, fun h => ⟨h.ge, h.le⟩⟩

@[simp] private theorem add_x (a b : V3 ℝ) : (a + b).x = a.x + b.x := rfl
@[simp] private theorem add_y (a b : V3 ℝ) : (a + b).y = a.y + b.y := rfl
@[simp] private theorem add_z (a b : V3 ℝ) : (a + b).z = a.z + b.z := rfl
@[simp] private theorem sub_x (a b : V3 ℝ) : (a - b).x = a.x - b.x := rfl
@[simp] private theorem sub_y (a b : V3 ℝ) : (a - b).y = a.y - b.y := rfl
@[simp] private theorem sub_z (a b : V3 ℝ) : (a - b).z = a.z - b.z := rfl
@[simp] private theorem smul_x (c : ℝ) (b : V3 ℝ) : (c • b).x = c * b.x := rfl
@[simp] private theorem smul_y (c : ℝ) (b : V3 ℝ) : (c • b).y = c * b.y := rfl
@[simp] private theorem smul_z (c : ℝ) (b : V3 ℝ) : (c • b).z = c * b.z := rfl
@[simp] private theorem zero_x : (zeroVector : V3 ℝ).x = 0 := num_zero
@[simp] private theorem zero_y : (zeroVector : V3 ℝ).y = 0 := num_zero
@[simp] private theorem zero_z : (zeroVector : V3 ℝ).z = 0 := num_zero

private theorem dot_eq (a b : V3 ℝ) : a.dot b = a.x * b.x + a.y * b.y + a.z * b.z := rfl

private theorem vec_ext {a b : V3 ℝ} (hx : a.x = b.x) (hy : a.y = b.y) (hz : a.z = b.z) :
    a = b := by
  cases a; cases b; simp_all

private theorem dot_self_nonneg (v : V3 ℝ) : 0 ≤ v.dot v := by
  rw [dot_eq]; nlinarith [mul_self_nonneg v.x, mul_self_nonneg v.y, mul_self_nonneg v.z]

private theorem norm_sq (v : V3 ℝ) : v.norm * v.norm = v.dot v :=
  Real.mul_self_sqrt (dot_self_nonneg v)

private theorem norm_nonneg (v : V3 ℝ) : 0 ≤ v.norm := Real.sqrt_nonneg _

private theorem norm_smul {c : ℝ} (hc : 0 ≤ c) (v : V3 ℝ) : (c • v).norm = c * v.norm := by
  show Real.sqrt _ = c * Real.sqrt _
  have e : (c • v).dot (c • v) = c * c * v.dot v := by
    simp only [dot_eq, smul_x, smul_y, smul_z]; ring
  rw [e, Real.sqrt_mul (mul_self_nonneg c), Real.sqrt_mul_self hc]

private theorem unit_scaled {speed : ℝ} (hs : 0 < speed) {direction : V3 ℝ}
    (hd : direction.norm = 1) : unit (speed • direction) = direction := by
  have hn : (speed • direction).norm = speed := by rw [norm_smul hs.le, hd, mul_one]
  unfold unit
  simp only [hn, lt_eq, num_zero, num_one, hs, decide_true, ite_true]
  apply vec_ext <;> simp <;> field_simp

private theorem unit_self {direction : V3 ℝ} (hd : direction.norm = 1) :
    unit direction = direction := by
  have h := unit_scaled one_pos hd
  have e : (1 : ℝ) • direction = direction := by apply vec_ext <;> simp
  rwa [e] at h

private theorem unit_scaled_back (v : V3 ℝ) : v.norm • unit v = v := by
  unfold unit
  rw [lt_eq, num_zero, num_one]
  by_cases h : 0 < v.norm
  · simp only [h, decide_true, ite_true]
    apply vec_ext <;> simp <;> field_simp
  · have h0 : v.norm = 0 := le_antisymm (not_lt.1 h) (norm_nonneg v)
    have hs := norm_sq v
    rw [h0, dot_eq] at hs
    have hx : v.x = 0 := by nlinarith [mul_self_nonneg v.x, mul_self_nonneg v.y, mul_self_nonneg v.z]
    have hy : v.y = 0 := by nlinarith [mul_self_nonneg v.x, mul_self_nonneg v.y, mul_self_nonneg v.z]
    have hz : v.z = 0 := by nlinarith [mul_self_nonneg v.x, mul_self_nonneg v.y, mul_self_nonneg v.z]
    rw [h0]
    apply vec_ext <;> simp [hx, hy, hz]

private theorem unit_dot_le (v n : V3 ℝ) (hn : n.norm = 1) : |(unit v).dot n| ≤ 1 := by
  have hu : (unit v).dot (unit v) ≤ 1 := by
    by_cases h : 0 < v.norm
    · have e : unit v = (1 / v.norm) • v := by
        unfold unit; rw [lt_eq, num_zero, num_one]; simp [h]
      have hs := norm_sq v
      have : (unit v).dot (unit v) = 1 := by
        rw [e]
        have : ((1 / v.norm) • v).dot ((1 / v.norm) • v) = (1 / v.norm) * (1 / v.norm) * v.dot v := by
          simp only [dot_eq, smul_x, smul_y, smul_z]; ring
        rw [this, ← hs]; field_simp
      exact this.le
    · have e : unit v = zeroVector := by
        unfold unit; rw [lt_eq, num_zero]; simp [h]
      rw [e, dot_eq]; simp
  have hm : n.dot n = 1 := by rw [← norm_sq, hn, one_mul]
  rw [dot_eq] at hu hm ⊢
  rw [abs_le]
  generalize unit v = u at *
  constructor <;>
    nlinarith [mul_self_nonneg (u.x + n.x), mul_self_nonneg (u.y + n.y),
      mul_self_nonneg (u.z + n.z), mul_self_nonneg (u.x - n.x), mul_self_nonneg (u.y - n.y),
      mul_self_nonneg (u.z - n.z)]

/-! ## 낙하산의 상태 -/

/-- 해발 고도나 아래 지면까지의 거리가 펼침 고도 안이다. -/
def ChuteSettings.IsLow (s : ChuteSettings ℝ) (i : ChuteSurroundings ℝ) : Prop :=
  i.altitude < s.deployAltitude ∨ ∃ distance, i.groundDistance = some distance ∧
    distance ≤ s.deployAltitude

theorem isLow_iff (s : ChuteSettings ℝ) (i : ChuteSurroundings ℝ) :
    s.isLow i = true ↔ s.IsLow i := by
  unfold ChuteSettings.isLow ChuteSettings.IsLow
  cases i.groundDistance <;> simp [lt_eq]

private theorem opens_eq (s : ChuteSettings ℝ) (i : ChuteSurroundings ℝ) (c : Chute ℝ)
    (hv : 0 ≤ i.speed) : s.opens i c = true ↔
      (s.minPressure < i.staticPressure / (101325 / 1000) ∨ s.IsLow i) ∧ 1 < i.speed ∧
        (s.heat.safety i.air i.sinceUnpackedOrSplit c.temperature).rank ≤ s.allowedRisk := by
  unfold ChuteSettings.opens
  rw [Bool.and_eq_true, Bool.and_eq_true, Bool.or_eq_true, isLow_iff, lt_eq, lt_eq, num_one,
    decide_eq_true_eq, decide_eq_true_eq, decide_eq_true_eq, and_assoc]
  have e : @OfScientific.ofScientific ℝ decimalLiteral 101325 true 3 = 101325 / 1000 := by
    rw [num_decimal]; norm_num
  have sq : 1 < i.speed * i.speed ↔ 1 < i.speed := by constructor <;> intro h <;> nlinarith
  rw [e, sq]

theorem semi_deploys_iff (s : ChuteSettings ℝ) (i : ChuteSurroundings ℝ) (c : Chute ℝ)
    (hc : c.phase = .armed) (hv : 0 ≤ i.speed) :
    (s.frame i c).phase = .semiDeployed ↔ i.isOnRails = false ∧
      (s.minPressure < i.staticPressure / (101325 / 1000) ∨ s.IsLow i) ∧ 1 < i.speed ∧
        (s.heat.safety i.air i.sinceUnpackedOrSplit c.temperature).rank ≤ s.allowedRisk := by
  rw [← opens_eq s i c hv]
  unfold ChuteSettings.frame
  rw [hc]
  cases i.isOnRails <;> cases s.opens i c <;> simp [hc]

private theorem unfold_phase (s : ChuteSettings ℝ) (i : ChuteSurroundings ℝ) (c : Chute ℝ) :
    (s.unfold i c).phase = c.phase ∨
      (c.phase = .semiDeployed ∧ (s.unfold i c).phase = .deployed) := by
  unfold ChuteSettings.unfold
  dsimp only
  split_ifs with h
  · exact .inr ⟨h.1, rfl⟩
  · exact .inl rfl

theorem semi_deploys_after_armed (s : ChuteSettings ℝ) (i : ChuteSurroundings ℝ) (c : Chute ℝ)
    (h : (s.frame i c).phase = .semiDeployed) : c.phase = .armed ∨ c.phase = .semiDeployed := by
  cases hc : c.phase with
  | armed => exact .inl rfl
  | semiDeployed => exact .inr rfl
  | stowed => simp [ChuteSettings.frame, hc] at h
  | cut => simp [ChuteSettings.frame, hc] at h
  | deployed =>
    exfalso
    unfold ChuteSettings.frame at h
    rw [hc] at h
    have hu := unfold_phase s i c
    simp only [hc, reduceCtorEq, false_and, or_false] at hu
    simp only at h
    split_ifs at h <;> simp_all

theorem deploys_after_semi (s : ChuteSettings ℝ) (i : ChuteSurroundings ℝ) (c : Chute ℝ)
    (h : (s.frame i c).phase = .deployed) : c.phase = .semiDeployed ∨ c.phase = .deployed := by
  cases hc : c.phase with
  | semiDeployed => exact .inl rfl
  | deployed => exact .inr rfl
  | stowed => simp [ChuteSettings.frame, hc] at h
  | cut => simp [ChuteSettings.frame, hc] at h
  | armed =>
    exfalso
    unfold ChuteSettings.frame at h
    rw [hc] at h
    simp only at h
    split_ifs at h
    simp [hc] at h

theorem deploys_iff (s : ChuteSettings ℝ) (i : ChuteSurroundings ℝ) (c : Chute ℝ)
    (hc : c.phase = .semiDeployed) (hl : 0 < s.semiLength) :
    (s.frame i c).phase = .deployed ↔ i.isOnRails = false ∧
      s.semiLength ≤ (c.elapsed + i.dt) * s.semiSpeed ∧ s.IsLow i ∧ s.cuts i c = false := by
  obtain ⟨phase, elapsed, temperature⟩ := c
  dsimp only at hc
  subst hc
  have done : s.isDone ⟨.semiDeployed, elapsed + i.dt, temperature⟩ = true ↔
      s.semiLength ≤ (elapsed + i.dt) * s.semiSpeed := by
    unfold ChuteSettings.isDone ChuteSettings.progress
    dsimp only
    rw [lt_eq, num_one, clampUnit_eq, Bool.not_eq_true', decide_eq_false_iff_not, not_lt,
      ← one_le_div hl]
    constructor
    · intro h
      rcases le_max_iff.1 h with h | h
      · linarith
      · exact (le_min_iff.1 h).2
    · intro h; exact le_max_of_le_right (le_min le_rfl h)
  rw [← done, ← isLow_iff]
  unfold ChuteSettings.frame
  dsimp only
  cases i.isOnRails <;> cases s.cuts i ⟨.semiDeployed, elapsed, temperature⟩ <;> simp only [Bool.false_eq_true, ite_true,
    ite_false, true_and, false_and, and_true, and_false, reduceCtorEq, iff_false]
  · unfold ChuteSettings.unfold
    dsimp only
    split_ifs with h
    · exact iff_of_true rfl h.2
    · exact iff_of_false (by simp) fun both => h ⟨rfl, both⟩
  all_goals cases i.isGrounded <;> simp

theorem no_air_stays_armed (s : ChuteSettings ℝ) (i : ChuteSurroundings ℝ) (c : Chute ℝ)
    (hc : c.phase = .armed) (ha : i.air.density ≤ 0) (hr : s.allowedRisk ≤ 2) :
    s.frame i c = c := by
  have h : s.opens i c = false := by
    unfold ChuteSettings.opens
    have : (s.heat.safety i.air i.sinceUnpackedOrSplit c.temperature) = .unrated := by
      unfold CanopyHeat.safety
      rw [lt_eq, num_zero]
      simp [not_lt.2 ha]
    rw [this]
    have : ¬ (Safety.unrated.rank ≤ s.allowedRisk) := by
      show ¬ (3 ≤ s.allowedRisk); omega
    simp [this]
  unfold ChuteSettings.frame
  rw [hc]
  simp [h]

theorem weights_partition (s : ChuteSettings ℝ) (c : Chute ℝ) :
    0 ≤ (s.weights c).packed ∧ 0 ≤ (s.weights c).semiDeployed ∧ 0 ≤ (s.weights c).deployed ∧
      (s.weights c).packed + (s.weights c).semiDeployed + (s.weights c).deployed = 1 := by
  have hp : 0 ≤ s.progress c ∧ s.progress c ≤ 1 := by
    unfold ChuteSettings.progress
    cases c.phase <;> simp only [num_zero] <;> first | exact clampUnit_bounds _ | norm_num
  have e : (0 : ℝ) ≤ @OfScientific.ofScientific ℝ decimalLiteral 25 true 1 := by
    rw [num_decimal]; positivity
  have h0 : 0 ≤ s.progress c ^ (@OfScientific.ofScientific ℝ decimalLiteral 25 true 1) :=
    Real.rpow_nonneg hp.1 _
  have h1 := Real.rpow_le_one hp.1 hp.2 e
  unfold ChuteSettings.weights
  have hpow : Num.pow (s.progress c) (@OfScientific.ofScientific ℝ decimalLiteral 25 true 1) =
    s.progress c ^ (@OfScientific.ofScientific ℝ decimalLiteral 25 true 1) := rfl
  cases c.phase <;> simp only [num_zero, num_one, hpow] <;> refine ⟨?_, ?_, ?_, ?_⟩ <;> linarith

/-! ## 안전 판정 -/

theorem safe_shock (h : CanopyHeat ℝ) (air : Airflow ℝ) (since temperature : ℝ)
    (hs : h.safety air since temperature = .safe) :
    h.shockTemperature air ≤ 95 / 100 * h.maxTemperature := by
  unfold CanopyHeat.safety at hs
  simp only [lt_eq] at hs
  split_ifs at hs with h1 h2 h3
  have e : @OfScientific.ofScientific ℝ decimalLiteral 095 true 2 = 95 / 100 := by
    rw [num_decimal]; norm_num
  simp only [Bool.not_eq_true', decide_eq_false_iff_not, not_lt] at h3
  rw [mul_comm]
  exact h3.trans_eq (by congr 1)

theorem not_dangerous (h : CanopyHeat ℝ) (air : Airflow ℝ) (since temperature : ℝ)
    (ht : 1 ≤ since) (hs : h.shockTemperature air ≤ h.maxTemperature)
    (hc : temperature ≤ h.maxTemperature) : h.safety air since temperature ≠ .dangerous := by
  have opened : h.openedTemperature air temperature ≤ h.maxTemperature := by
    unfold CanopyHeat.openedTemperature
    obtain ⟨h0, h1⟩ := clampUnit_bounds
      (h.convection air * h.heatingRate * @OfScientific.ofScientific ℝ decimalLiteral 035 true 2)
    nlinarith
  unfold CanopyHeat.safety
  simp only [lt_eq, num_one, not_lt.2 ht, not_lt.2 opened, decide_false, Bool.not_false, ite_true]
  split_ifs <;> simp_all

/-! ## 하강 속도 -/

private theorem dynamicPressure_eq (density speed : ℝ) :
    dynamicPressure density speed = 5 / 10000 * density * (speed * speed) := by
  unfold dynamicPressure
  rw [num_decimal]; norm_num

private theorem sumVectors_smul (q : ℝ) (forces : List (V3 ℝ)) :
    sumVectors (forces.map fun f => q • f) = q • sumVectors forces := by
  unfold sumVectors
  induction forces with
  | nil => apply vec_ext <;> simp
  | cons f rest ih =>
    simp only [List.map_cons, List.foldr_cons]
    rw [ih]
    apply vec_ext <;> simp <;> ring

theorem drag_scales (c : Craft ℝ) (air : Air ℝ) (speed : ℝ) (hd : c.down.norm = 1)
    (hs : 0 < speed) :
    c.drag air speed = 5 / 10000 * air.density * (speed * speed) * c.dragPerPressure air := by
  have hu := unit_scaled hs hd
  have hu' := unit_self hd
  have hn : (speed • c.down).norm = speed := by rw [norm_smul hs.le, hd, mul_one]
  have one : dynamicPressure (Num.ofNat 2000 : ℝ) c.down.norm = 1 := by
    rw [dynamicPressure_eq, hd]
    show 5 / 10000 * ((2000 : ℕ) : ℝ) * (1 * 1) = 1
    norm_num
  have chute (m : MountedChute ℝ) : m.faceDrag air (speed • c.down) =
      dynamicPressure air.density speed •
        m.faceDrag { air with density := Num.ofNat 2000 } c.down := by
    have area : m.exposedDragArea air.mach (speed • c.down) =
        m.exposedDragArea air.mach c.down := by
      unfold MountedChute.exposedDragArea; rw [hu, hu']
    unfold MountedChute.faceDrag
    simp only [area, hu, hu', hn, one]
    apply vec_ext <;> simp <;> ring
  have force : c.airForce air (speed • c.down) = dynamicPressure air.density speed •
      c.airForce { air with density := Num.ofNat 2000 } c.down := by
    unfold Craft.airForce
    rw [force_scales_with_pressure air c.parts c.down speed hd hs]
    simp only [chute]
    rw [show (c.chutes.map fun m => dynamicPressure air.density speed •
        m.faceDrag { air with density := Num.ofNat 2000 } c.down) =
        (c.chutes.map fun m => m.faceDrag { air with density := Num.ofNat 2000 } c.down).map
          fun f => dynamicPressure air.density speed • f by rw [List.map_map]; rfl,
      sumVectors_smul]
    unfold forcePerPressure
    apply vec_ext <;> simp <;> ring
  unfold Craft.drag Craft.dragPerPressure dragOf
  rw [force, hu, hu', dynamicPressure_eq]
  simp only [dot_eq, smul_x, smul_y, smul_z]
  ring

private theorem speedCarrying_pos {density weight perPressure : ℝ} (hd : 0 < density)
    (hw : 0 < weight) (hp : 0 < perPressure) : 0 < speedCarrying density weight perPressure :=
  Real.sqrt_pos.2 (by positivity)

private theorem speedCarrying_sq {density weight perPressure : ℝ} (hd : 0 < density)
    (hw : 0 < weight) (hp : 0 < perPressure) :
    5 / 10000 * density * (speedCarrying density weight perPressure *
      speedCarrying density weight perPressure) * perPressure = weight := by
  unfold speedCarrying
  rw [Real.mul_self_sqrt (by positivity)]
  field_simp

theorem descent_speed (c : Craft ℝ) (air : Air ℝ) (weight speed : ℝ) (hd : c.down.norm = 1)
    (ha : 0 < air.density) (hw : 0 < weight) (hp : 0 < c.dragPerPressure air) :
    IsDescentSpeed (c.drag air) weight speed ↔
      speed = speedCarrying air.density weight (c.dragPerPressure air) := by
  have pos := speedCarrying_pos ha hw hp
  have sq := speedCarrying_sq ha hw hp
  generalize speedCarrying air.density weight (c.dragPerPressure air) = v at *
  constructor
  · rintro ⟨hs, h⟩
    rw [drag_scales c air speed hd hs, ← sq] at h
    have hk : 0 < 5 / 10000 * air.density * c.dragPerPressure air := by positivity
    have : speed * speed = v * v := by
      apply mul_left_cancel₀ hk.ne'; linarith
    nlinarith
  · rintro rfl
    exact ⟨pos, by rw [drag_scales c air speed hd pos, sq]⟩

theorem descent_settles (c : Craft ℝ) (air : Air ℝ) (gravity speed : ℝ) (hd : c.down.norm = 1)
    (ha : 0 < air.density) (hm : 0 < c.mass) (hg : 0 < gravity) (hp : 0 < c.dragPerPressure air)
    (hs : 0 < speed) :
    (speedCarrying air.density (c.mass * gravity) (c.dragPerPressure air) < speed →
      c.sinking gravity (c.drag air speed) < 0) ∧
    (speed < speedCarrying air.density (c.mass * gravity) (c.dragPerPressure air) →
      0 < c.sinking gravity (c.drag air speed)) := by
  have hw : 0 < c.mass * gravity := mul_pos hm hg
  have pos := speedCarrying_pos ha hw hp
  have sq := speedCarrying_sq ha hw hp
  generalize speedCarrying air.density (c.mass * gravity) (c.dragPerPressure air) = v at *
  have hk : 0 < 5 / 10000 * air.density * c.dragPerPressure air := by positivity
  unfold Craft.sinking
  rw [drag_scales c air speed hd hs]
  constructor
  · intro h
    have : v * v < speed * speed := by nlinarith
    rw [sub_neg, lt_div_iff₀ hm]
    nlinarith [mul_lt_mul_of_pos_left this hk]
  · intro h
    have : speed * speed < v * v := by nlinarith
    rw [sub_pos, div_lt_iff₀ hm]
    nlinarith [mul_lt_mul_of_pos_left this hk]

/-! ## 충돌, 압력, 가속도 -/

theorem impact_breaks_iff (i : Impact ℝ) (tolerance : ℝ) : i.breaks tolerance = true ↔
    ¬(i.speed ≤ tolerance ∨ ∃ mass, i.otherMass = some mass ∧ i.speed * mass ≤ tolerance) := by
  unfold Impact.breaks
  cases i.otherMass <;> simp [lt_eq]

theorem struck_breaks_iff (p : StruckPart ℝ) (i : Impact ℝ) (tolerance : ℝ)
    (h : p.judged = some tolerance) : p.breaks true i = true ↔
      ¬(i.speed ≤ tolerance ∨ ∃ mass, i.otherMass = some mass ∧ i.speed * mass ≤ tolerance) := by
  rw [← impact_breaks_iff]
  simp [StruckPart.breaks, h]

theorem within_limit (l : LoadLimit ℝ) (dt load : ℝ) (h : l.isOn = false ∨ load ≤ l.limit) :
    l.chance dt load = 0 ∧ ∀ draw, l.breaks dt load draw = false := by
  have : l.isExceeded load = false := by
    unfold LoadLimit.isExceeded
    rw [lt_eq]
    rcases h with h | h
    · simp [h]
    · simp [not_lt.2 h]
  simp [LoadLimit.chance, LoadLimit.breaks, this, num_zero]

private theorem threshold_eq (l : LoadLimit ℝ) (dt load : ℝ) :
    l.threshold dt load = 8 / 10 * dt * (load / l.limit) := by
  unfold LoadLimit.threshold; rw [num_decimal]; norm_num

private theorem exceeded_iff (l : LoadLimit ℝ) (load : ℝ) :
    l.isExceeded load = true ↔ l.isOn = true ∧ l.limit < load := by
  unfold LoadLimit.isExceeded; rw [lt_eq]; simp

private theorem threshold_nonneg (l : LoadLimit ℝ) (hl : 0 < l.limit) {dt load : ℝ} (hd : 0 ≤ dt)
    (h : l.isExceeded load = true) : 0 ≤ l.threshold dt load := by
  have := ((exceeded_iff l load).1 h).2
  rw [threshold_eq]
  have : 0 < load := hl.trans this
  positivity

theorem chance_bounds (l : LoadLimit ℝ) (hl : 0 < l.limit) {dt load : ℝ} (hd : 0 ≤ dt) :
    0 ≤ l.chance dt load ∧ l.chance dt load ≤ 1 := by
  unfold LoadLimit.chance
  cases h : l.isExceeded load
  · simp [num_zero]
  · simp only [ite_true, least_eq, num_one]
    exact ⟨le_min zero_le_one (threshold_nonneg l hl hd h), min_le_left _ _⟩

private theorem survival_nil (l : LoadLimit ℝ) : l.survival [] = 1 := num_one

private theorem survival_cons (l : LoadLimit ℝ) (f : ℝ × ℝ) (frames : List (ℝ × ℝ)) :
    l.survival (f :: frames) = (1 - l.chance f.1 f.2) * l.survival frames := by
  unfold LoadLimit.survival
  rw [List.foldr_cons, num_one]

private theorem survival_nonneg (l : LoadLimit ℝ) (hl : 0 < l.limit) (frames : List (ℝ × ℝ))
    (hd : ∀ f ∈ frames, 0 ≤ f.1) : 0 ≤ l.survival frames := by
  induction frames with
  | nil => rw [survival_nil]; norm_num
  | cons f rest ih =>
    rw [survival_cons]
    exact mul_nonneg (sub_nonneg.2 (chance_bounds l hl (hd f List.mem_cons_self)).2)
      (ih fun g hg => hd g (List.mem_cons_of_mem _ hg))

private theorem survival_append (l : LoadLimit ℝ) (frames : List (ℝ × ℝ)) (f : ℝ × ℝ) :
    l.survival (frames ++ [f]) = l.survival frames * (1 - l.chance f.1 f.2) := by
  induction frames with
  | nil => simp [survival_cons, survival_nil]
  | cons g rest ih => rw [List.cons_append, survival_cons, ih, survival_cons]; ring

theorem survival_falls (l : LoadLimit ℝ) (frames : List (ℝ × ℝ)) (f : ℝ × ℝ) (hl : 0 < l.limit)
    (hd : 0 < f.1) (hf : l.isOn = true ∧ l.limit < f.2) (h : 0 < l.survival frames) :
    l.survival (frames ++ [f]) < l.survival frames := by
  have he := (exceeded_iff l f.2).2 hf
  have : 0 < l.chance f.1 f.2 := by
    unfold LoadLimit.chance
    simp only [he, ite_true, least_eq, num_one]
    refine lt_min one_pos ?_
    rw [threshold_eq]
    have := hl.trans hf.2
    positivity
  rw [survival_append]
  nlinarith

theorem survival_bound (l : LoadLimit ℝ) (floor : ℝ) (frames : List (ℝ × ℝ)) (hl : 0 < l.limit)
    (on : l.isOn = true) (hf : l.limit < floor) (h : ∀ f ∈ frames, 0 ≤ f.1 ∧ floor ≤ f.2) :
    l.survival frames ≤ Real.exp (-(8 / 10 * (frames.map (·.1)).sum * (floor / l.limit))) := by
  induction frames with
  | nil => rw [survival_nil]; simp
  | cons f rest ih =>
    have hr := ih fun g hg => h g (List.mem_cons_of_mem _ hg)
    obtain ⟨h0, h1⟩ := h f List.mem_cons_self
    have he := (exceeded_iff l f.2).2 ⟨on, hf.trans_le h1⟩
    have one : 1 - l.chance f.1 f.2 ≤ Real.exp (-(8 / 10 * f.1 * (floor / l.limit))) := by
      have hx := Real.add_one_le_exp (-(8 / 10 * f.1 * (floor / l.limit)))
      have hp := Real.exp_pos (-(8 / 10 * f.1 * (floor / l.limit)))
      unfold LoadLimit.chance
      simp only [he, ite_true, least_eq, num_one]
      have : 8 / 10 * f.1 * (floor / l.limit) ≤ l.threshold f.1 f.2 := by
        rw [threshold_eq]; gcongr
      rcases min_cases 1 (l.threshold f.1 f.2) with ⟨e, _⟩ | ⟨e, _⟩ <;> rw [e] <;> linarith
    rw [survival_cons, List.map_cons, List.sum_cons]
    calc _ ≤ Real.exp (-(8 / 10 * f.1 * (floor / l.limit))) *
          Real.exp (-(8 / 10 * (rest.map (·.1)).sum * (floor / l.limit))) :=
        mul_le_mul one hr (survival_nonneg l hl rest fun g hg => (h g (List.mem_cons_of_mem _ hg)).1)
          (Real.exp_pos _).le
      _ = _ := by rw [← Real.exp_add]; congr 1; ring

theorem survival_product (l : LoadLimit ℝ) (frames : List (ℝ × ℝ)) :
    l.survival frames = (frames.map fun f => 1 - l.chance f.1 f.2).prod := by
  induction frames with
  | nil => rw [survival_nil]; rfl
  | cons f rest ih => rw [survival_cons, List.map_cons, List.prod_cons, ih]

open MeasureTheory ProbabilityTheory in
/-- 뽑은 수가 0과 1 사이에서 고르고 서로 독립이면, `survival`은 정말로 부서지지 않을 확률이다. -/
theorem survival_is_probability {Ω : Type} [MeasurableSpace Ω] (chanceOf : Measure Ω)
    (l : LoadLimit ℝ) (frames : List (ℝ × ℝ)) (draw : Fin frames.length → Ω → ℝ)
    (hl : 0 < l.limit) (hd : ∀ f ∈ frames, 0 ≤ f.1) (hm : ∀ k, Measurable (draw k))
    (independent : iIndepFun draw chanceOf)
    (uniform : ∀ k, chanceOf.map (draw k) = (volume : Measure ℝ).restrict (Set.Icc 0 1)) :
    chanceOf {ω | ∀ k, l.breaks (frames.get k).1 (frames.get k).2 (draw k ω) = false} =
      ENNReal.ofReal (l.survival frames) := by
  have one (k : Fin frames.length) :
      MeasurableSet {x | l.breaks (frames.get k).1 (frames.get k).2 x = false} ∧
      chanceOf (draw k ⁻¹' {x | l.breaks (frames.get k).1 (frames.get k).2 x = false}) =
        ENNReal.ofReal (1 - l.chance (frames.get k).1 (frames.get k).2) := by
    have h0 := hd _ (List.get_mem frames k)
    generalize frames.get k = f at h0
    cases he : l.isExceeded f.2
    · have all : {x | l.breaks f.1 f.2 x = false} = Set.univ := by
        ext x; simp [LoadLimit.breaks, he]
      rw [all, ← Measure.map_apply (hm k) MeasurableSet.univ, uniform k]
      simp [LoadLimit.chance, he, num_zero]
    · have above : {x | l.breaks f.1 f.2 x = false} = Set.Ioi (l.threshold f.1 f.2) := by
        ext x; simp [LoadLimit.breaks, he, lt_eq]
      have ht := threshold_nonneg l hl h0 he
      refine ⟨above ▸ measurableSet_Ioi, ?_⟩
      rw [above, ← Measure.map_apply (hm k) measurableSet_Ioi, uniform k,
        Measure.restrict_apply measurableSet_Ioi]
      have both : Set.Ioi (l.threshold f.1 f.2) ∩ Set.Icc 0 1 =
          Set.Ioc (l.threshold f.1 f.2) 1 := by
        ext x
        simp only [Set.mem_inter_iff, Set.mem_Ioi, Set.mem_Icc, Set.mem_Ioc]
        exact ⟨fun h => ⟨h.1, h.2.2⟩, fun h => ⟨h.1, ht.trans h.1.le, h.2⟩⟩
      rw [both, Real.volume_Ioc]
      unfold LoadLimit.chance
      simp only [he, ite_true, least_eq, num_one]
      rcases le_total 1 (l.threshold f.1 f.2) with h | h
      · rw [min_eq_left h, ENNReal.ofReal_of_nonpos (by linarith)]; simp
      · rw [min_eq_right h]
  have cover : {ω | ∀ k, l.breaks (frames.get k).1 (frames.get k).2 (draw k ω) = false} =
      ⋂ k ∈ Finset.univ, draw k ⁻¹' {x | l.breaks (frames.get k).1 (frames.get k).2 x = false} := by
    ext ω; simp
  rw [cover, independent.measure_inter_preimage_eq_mul Finset.univ fun k _ => (one k).1,
    Finset.prod_congr rfl fun k _ => (one k).2, ← ENNReal.ofReal_prod_of_nonneg,
    survival_product]
  · congr 1
    exact Fin.prod_univ_fun_getElem frames fun f => 1 - l.chance f.1 f.2
  · intro k _
    exact sub_nonneg.2 (chance_bounds l hl (hd _ (List.get_mem frames k))).2

/-! ## 건물 -/

/-- 피해가 0 이상이고, 서 있는 건물의 피해는 무너지는 피해를 넘지 않는다. -/
def Building.IsSound (b : Building ℝ) : Prop :=
  0 < b.limit ∧ 0 < b.decayTime ∧ 0 ≤ b.damage ∧ (b.isIntact = true → b.damage ≤ b.collapseDamage)

private theorem collapse_eq (b : Building ℝ) : b.collapseDamage = b.limit * (75 / 100) := by
  unfold Building.collapseDamage; rw [num_decimal]; norm_num

theorem fresh_is_sound (b : Building ℝ) (hl : 0 < b.limit) (ht : 0 < b.decayTime)
    (h : b.damage = 0) : b.IsSound := by
  refine ⟨hl, ht, h.ge, fun _ => ?_⟩
  rw [h, collapse_eq]; positivity

theorem after_decayTime (b : Building ℝ) (frames : List (BuildingFrame ℝ)) :
    (b.after frames).decayTime = b.decayTime := by
  unfold Building.after
  induction frames generalizing b with
  | nil => rfl
  | cons f rest ih =>
    rw [List.foldl_cons, ih]
    unfold Building.frame
    have start : (b.rest f.dt).decayTime = b.decayTime := rfl
    generalize b.rest f.dt = c at start
    induction f.impacts generalizing c with
    | nil => exact start
    | cons i more ih2 =>
      rw [List.foldl_cons]
      refine ih2 _ ?_
      unfold Building.strike Building.hurt
      split_ifs <;> exact start

private theorem rest_damage (b : Building ℝ) (dt : ℝ) (h : 0 ≤ b.damage) :
    0 < b.limit → 0 < b.decayTime → 0 ≤ dt →
    (b.rest dt).damage = max 0 (b.damage - b.collapseDamage / b.decayTime * dt) := by
  intro hl ht hd
  unfold Building.rest
  simp only [lt_eq, num_zero, greatest_eq]
  by_cases h0 : 0 < b.damage
  · simp [h0]
  · have : b.damage = 0 := le_antisymm (not_lt.1 h0) h
    have hc : 0 ≤ b.collapseDamage / b.decayTime * dt := by rw [collapse_eq]; positivity
    simp only [this, lt_irrefl, decide_false, Bool.false_eq_true, ite_false]
    rw [max_eq_left]; linarith

private theorem rest_sound (b : Building ℝ) (dt : ℝ) (hd : 0 ≤ dt) (h : b.IsSound) :
    (b.rest dt).IsSound := by
  obtain ⟨hl, ht, h0, hc⟩ := h
  refine ⟨hl, ht, ?_, fun hi => ?_⟩
  · rw [rest_damage b dt h0 hl ht hd]; exact le_max_left _ _
  · rw [rest_damage b dt h0 hl ht hd]
    have hp : 0 ≤ b.collapseDamage := by rw [collapse_eq]; positivity
    refine max_le hp ?_
    have : 0 ≤ b.collapseDamage / b.decayTime * dt := by positivity
    have := hc hi
    show _ ≤ b.collapseDamage
    linarith

private theorem strike_sound (b : Building ℝ) (p : Protection ℝ) (i : BuildingImpact ℝ)
    (h : b.IsSound) : (b.strike p i).IsSound := by
  unfold Building.strike Building.hurt
  split_ifs with h1 h2
  · exact h
  · exact h
  · obtain ⟨hl, ht, h0, hc⟩ := h
    simp only [lt_eq, num_hundred, Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not,
      not_or, not_not] at h2
    refine ⟨hl, ht, ?_, fun hi => ?_⟩
    · dsimp only; rw [lt_eq]; linarith [h2.2]
    · simp only [lt_eq, Bool.and_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, not_lt] at hi
      exact hi.2

theorem building_stays_sound (b : Building ℝ) (frames : List (BuildingFrame ℝ)) (h : b.IsSound)
    (hd : ∀ f ∈ frames, 0 ≤ f.dt) : (b.after frames).IsSound := by
  unfold Building.after
  induction frames generalizing b with
  | nil => exact h
  | cons f rest ih =>
    rw [List.foldl_cons]
    refine ih _ ?_ fun g hg => hd g (List.mem_cons_of_mem _ hg)
    unfold Building.frame
    have start := rest_sound b f.dt (hd f List.mem_cons_self) h
    generalize b.rest f.dt = c at start
    induction f.impacts generalizing c with
    | nil => exact start
    | cons i more ih2 => rw [List.foldl_cons]; exact ih2 _ (strike_sound c _ i start)

private theorem quiet_damage (b : Building ℝ) (frames : List (BuildingFrame ℝ)) (h : b.IsSound)
    (hd : ∀ f ∈ frames, 0 ≤ f.dt ∧ f.impacts = []) :
    (b.after frames).damage =
      max 0 (b.damage - b.collapseDamage / b.decayTime * (frames.map (·.dt)).sum) := by
  unfold Building.after
  induction frames generalizing b with
  | nil => simp [h.2.2.1]
  | cons f rest ih =>
    obtain ⟨h0, h1⟩ := hd f List.mem_cons_self
    have e : b.frame f = b.rest f.dt := by unfold Building.frame; rw [h1]; rfl
    rw [List.foldl_cons, e, ih _ (rest_sound b f.dt h0 h)
      fun g hg => hd g (List.mem_cons_of_mem _ hg), rest_damage b f.dt h.2.2.1 h.1 h.2.1 h0]
    have same : (b.rest f.dt).collapseDamage / (b.rest f.dt).decayTime =
      b.collapseDamage / b.decayTime := rfl
    rw [same, List.map_cons, List.sum_cons]
    have hk : 0 ≤ b.collapseDamage / b.decayTime := by
      rw [collapse_eq]; have := h.1; have := h.2.1; positivity
    have hs : 0 ≤ (rest.map (·.dt)).sum :=
      List.sum_nonneg (by simpa using fun g hg => (hd g (List.mem_cons_of_mem _ hg)).1)
    have := mul_nonneg hk hs
    rcases le_total 0 (b.damage - b.collapseDamage / b.decayTime * f.dt) with hp | hp
    · rw [max_eq_right hp]; congr 1; ring
    · rw [max_eq_left hp, max_eq_left (by linarith), max_eq_left (by linarith)]

theorem damage_fades (b : Building ℝ) (frames : List (BuildingFrame ℝ)) (h : b.IsSound)
    (hi : b.isIntact = true) (hd : ∀ f ∈ frames, 0 ≤ f.dt ∧ f.impacts = [])
    (ht : b.decayTime ≤ (frames.map (·.dt)).sum) : (b.after frames).damage = 0 := by
  rw [quiet_damage b frames h hd]
  apply max_eq_left
  have hc := h.2.2.2 hi
  have hk : 0 ≤ b.collapseDamage / b.decayTime := by
    rw [collapse_eq]; have := h.1; have := h.2.1; positivity
  have : b.collapseDamage / b.decayTime * b.decayTime = b.collapseDamage :=
    div_mul_cancel₀ _ h.2.1.ne'
  nlinarith [mul_le_mul_of_nonneg_left ht hk]

private theorem strike_small (b : Building ℝ) (p : Protection ℝ) (i : BuildingImpact ℝ)
    (h : i.damage (decide (0 < b.damage)) ≤ 100) : b.strike p i = b := by
  unfold Building.strike Building.hurt
  simp only [lt_eq, num_zero, num_hundred, not_lt.2 h, decide_false, Bool.not_false, Bool.or_true,
    ite_true, ite_self]

theorem small_impacts (b : Building ℝ) (frames : List (BuildingFrame ℝ)) (h : b.IsSound)
    (hd : ∀ f ∈ frames, 0 ≤ f.dt)
    (small : ∀ f ∈ frames, ∀ i ∈ f.impacts, i.damage false ≤ 100 ∧
      (0 < b.damage → i.damage true ≤ 100)) :
    (b.after frames).damage ≤ b.damage ∧ (b.after frames).isIntact = b.isIntact := by
  unfold Building.after
  induction frames generalizing b with
  | nil => exact ⟨le_rfl, rfl⟩
  | cons f rest ih =>
    have h0 := hd f List.mem_cons_self
    have lower : (b.rest f.dt).damage ≤ b.damage := by
      rw [rest_damage b f.dt h.2.2.1 h.1 h.2.1 h0]
      refine max_le h.2.2.1 (sub_le_self _ ?_)
      rw [collapse_eq]; have := h.1; have := h.2.1; positivity
    have still : b.frame f = b.rest f.dt := by
      unfold Building.frame
      have hits := small f List.mem_cons_self
      generalize f.impacts = impacts at hits
      induction impacts with
      | nil => rfl
      | cons i more ih2 =>
        rw [List.foldl_cons, strike_small]
        · exact ih2 fun j hj => hits j (List.mem_cons_of_mem _ hj)
        · by_cases hp : 0 < (b.rest f.dt).damage
          · simp only [hp, decide_true]; exact (hits i List.mem_cons_self).2 (hp.trans_le lower)
          · simp only [hp, decide_false]; exact (hits i List.mem_cons_self).1
    rw [List.foldl_cons, still]
    have next := ih (b.rest f.dt) (rest_sound b f.dt h0 h)
      (fun g hg => hd g (List.mem_cons_of_mem _ hg))
      fun g hg i hi => ⟨(small g (List.mem_cons_of_mem _ hg) i hi).1,
        fun hp => (small g (List.mem_cons_of_mem _ hg) i hi).2 (hp.trans_le lower)⟩
    exact ⟨next.1.trans lower, next.2⟩

/-! ## 펼치는 부품 -/

theorem calm_wind (p : DeployablePart ℝ) (s : DeployableSurroundings ℝ)
    (hf : ∀ facing, p.facing = some facing → facing.norm = 1) (he : p.leastExposure ≤ 1)
    (h0 : 0 ≤ s.dynamicPressure) (h : s.dynamicPressure ≤ p.windResistance) :
    p.breaksFromWind s = false := by
  unfold DeployablePart.breaksFromWind
  cases hp : p.facing with
  | none => simp
  | some facing =>
    have small : p.exposure s.velocity facing * s.dynamicPressure ≤ p.windResistance := by
      unfold DeployablePart.exposure
      rw [greatest_eq]
      have : max p.leastExposure (Num.abs ((unit s.velocity).dot facing)) ≤ 1 :=
        max_le he (unit_dot_le _ _ (hf _ hp))
      nlinarith
    simp [lt_eq, not_lt.2 small]

theorem calm_frame (p : DeployablePart ℝ) (s : DeployableSurroundings ℝ) (e : Extension)
    (hw : p.breaksFromWind s = false)
    (hg : ∀ limit, p.geeResistance = some limit → s.geeForce ≤ limit) : p.frame s e = e := by
  have : p.breaksFromGee s = false := by
    unfold DeployablePart.breaksFromGee
    cases h : p.geeResistance with
    | none => simp
    | some limit => simp [lt_eq, not_lt.2 (hg _ h)]
  simp [DeployablePart.frame, hw, this]

/-! ## 지면을 지나친 부품 -/

private theorem reflect_norm (v normal : V3 ℝ) (hn : normal.norm = 1) :
    (reflect v normal).dot (reflect v normal) = v.dot v := by
  have h : normal.dot normal = 1 := by rw [← norm_sq, hn, one_mul]
  have two : @OfNat.ofNat ℝ 2 (wholeLiteral 2) = (2 : ℝ) := by show ((2 : ℕ) : ℝ) = _; norm_num
  unfold reflect
  rw [two]
  simp only [dot_eq, sub_x, sub_y, sub_z, smul_x, smul_y, smul_z] at h ⊢
  linear_combination 4 * (v.x * normal.x + v.y * normal.y + v.z * normal.z) ^ 2 * h

theorem terrain_explodes_iff (p : MovedPart ℝ) (c : Crossing ℝ) (hc : c.body = none)
    (ht : 0 ≤ p.tolerance) : p.explodes c = true ↔ p.tolerance < p.velocity.norm := by
  unfold MovedPart.explodes
  rw [hc]
  simp only [lt_eq, decide_eq_true_eq, ← norm_sq]
  have := norm_nonneg p.velocity
  constructor <;> intro h <;> nlinarith

theorem crossing_result (p : MovedPart ℝ) (c : Crossing ℝ) (hn : c.normal.norm = 1)
    (hm : 10000001 / 1000000000 < (p.previous - p.position).dot (p.previous - p.position)) :
    (p.explodes c = true ∧ p.cross (some c) = .exploded) ∨
    (p.explodes c = false ∧ ∃ position velocity, p.cross (some c) = .returned position velocity ∧
      position = c.point + (1 / 4 : ℝ) • c.up ∧
      (velocity + p.frameVelocity).norm = 1 / 5 * p.surfaceVelocity.norm) := by
  have e : @OfScientific.ofScientific ℝ decimalLiteral 0010000001 true 9 =
      10000001 / 1000000000 := by rw [num_decimal]; norm_num
  have quarter : @OfScientific.ofScientific ℝ decimalLiteral 025 true 2 = 1 / 4 := by
    rw [num_decimal]; norm_num
  have fifth : @OfScientific.ofScientific ℝ decimalLiteral 02 true 1 = 1 / 5 := by
    rw [num_decimal]; norm_num
  have moved : (!OrderedNum.lt (@OfScientific.ofScientific ℝ decimalLiteral 0010000001 true 9)
      ((p.previous - p.position).dot (p.previous - p.position))) = false := by
    rw [lt_eq, e]; simp [hm]
  unfold MovedPart.cross
  simp only [moved, Bool.false_eq_true, ite_false]
  cases hx : p.explodes c
  · refine .inr ⟨rfl, _, _, rfl, by rw [quarter], ?_⟩
    rw [fifth]
    generalize p.surfaceVelocity = v
    have back : ((v.norm * (1 / 5)) • reflect (unit v) c.normal - p.frameVelocity) +
        p.frameVelocity = (1 / 5 * v.norm) • reflect (unit v) c.normal := by
      apply vec_ext <;> simp only [add_x, add_y, add_z, sub_x, sub_y, sub_z, smul_x, smul_y, smul_z] <;>
        ring
    rw [back, norm_smul (by have := norm_nonneg v; positivity)]
    by_cases h0 : 0 < v.norm
    · have one : (reflect (unit v) c.normal).norm = 1 := by
        have hu : (unit v).dot (unit v) = 1 := by
          have hb := unit_scaled_back v
          have hs := norm_sq v
          have : v.dot v = v.norm * v.norm * (unit v).dot (unit v) := by
            conv_lhs => rw [← hb]
            simp only [dot_eq, smul_x, smul_y, smul_z]; ring
          rw [this] at hs
          have hp : 0 < v.norm * v.norm := mul_pos h0 h0
          nlinarith
        show Real.sqrt _ = 1
        rw [reflect_norm _ _ hn, hu, Real.sqrt_one]
      rw [one, mul_one]
    · rw [le_antisymm (not_lt.1 h0) (norm_nonneg v)]; ring
  · exact .inl ⟨rfl, rfl⟩

end DescentModel
