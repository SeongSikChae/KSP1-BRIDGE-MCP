module

public import WheelModel.Real

/-! 완충의 세기와 정지 눌림의 정리. -/

@[expose] public section

namespace WheelModel

open OrbitModel AeroModel PropulsionModel

/-! ## 자르기와 반올림 -/

theorem clampBetween_mono (low high : ℝ) : Monotone (clampBetween low high) := by
  intro x y h
  rw [clampBetween_eq, clampBetween_eq]
  exact max_le_max le_rfl (min_le_min le_rfl h)

theorem low_le_clampBetween (low high x : ℝ) : low ≤ clampBetween low high x := by
  rw [clampBetween_eq]; exact le_max_left _ _

theorem clampBetween_le {low high : ℝ} (h : low ≤ high) (x : ℝ) : clampBetween low high x ≤ high := by
  rw [clampBetween_eq]; exact max_le h (min_le_left _ _)

theorem clampUnit_nonneg (x : ℝ) : 0 ≤ clampUnit x := by rw [clampUnit_eq]; exact le_max_left _ _

theorem clampUnit_le_one (x : ℝ) : clampUnit x ≤ 1 := by
  rw [clampUnit_eq]; exact max_le zero_le_one (min_le_left _ _)

theorem roundTo_mono {scale : ℝ} (h : 0 < scale) : Monotone (roundTo scale) := by
  intro x y hxy
  exact div_le_div_of_nonneg_right (round_mono (mul_le_mul_of_nonneg_right hxy h.le)) h.le

theorem round_nonneg {x : ℝ} (h : 0 ≤ x) : 0 ≤ roundHalfEven x := by
  have h0 : roundHalfEven 0 = 0 := by unfold roundHalfEven; norm_num
  rw [← h0]; exact round_mono h

/-! ## 용수철과 감쇠 -/

theorem strengthLimit_eq (mass : ℝ) :
    strengthLimit mass = 5000 + 5000 * clampUnit (shareBetween 50 200 mass) := by
  unfold strengthLimit blend
  rw [num_nat 5000, num_nat 10000, num_nat 50, num_nat 200]
  norm_num

theorem strengthLimit_bounds (mass : ℝ) :
    5000 ≤ strengthLimit mass ∧ strengthLimit mass ≤ 10000 := by
  rw [strengthLimit_eq]
  have h0 := clampUnit_nonneg (shareBetween 50 200 mass)
  have h1 := clampUnit_le_one (shareBetween 50 200 mass)
  constructor <;> linarith

theorem limitedSpring_eq (p : SuspensionPart ℝ) (s : SuspensionSite ℝ)
    (springTweak autoBoost depth : ℝ) : p.limitedSpring s springTweak autoBoost depth =
      max (1 / 100) (min (strengthLimit s.mass) (p.rawSpring s springTweak autoBoost depth)) := by
  unfold SuspensionPart.limitedSpring
  rw [clampBetween_eq, num_decimal]
  norm_num

theorem spring_eq (p : SuspensionPart ℝ) (s : SuspensionSite ℝ) (springTweak autoBoost depth : ℝ) :
    p.spring s springTweak autoBoost depth = max (1 / 10) (roundHalfEven
      (p.limitedSpring s springTweak autoBoost depth * if p.isHighGee s then 3 else 1)) := by
  unfold SuspensionPart.spring
  simp only []
  rw [greatest_eq, num_decimal, num_nat 3, round_eq]
  split_ifs <;> norm_num

/-- 용수철과 감쇠는 0보다 크다. 용수철은 상한(5000~10000) × 고중력 배수(3이나 1)를 반올림한 값을, 감쇠는 √상한 × 감쇠 배수 ×
고중력 배수(1.2나 1)를 반올림한 값과 0.1 가운데 큰 것을 넘지 않는다. -/
theorem strength_bounds (p : SuspensionPart ℝ) (s : SuspensionSite ℝ)
    (springTweak damperTweak autoBoost depth : ℝ) (hd : 0 ≤ damperTweak) :
    (5000 ≤ strengthLimit s.mass ∧ strengthLimit s.mass ≤ 10000) ∧
    (0 < p.spring s springTweak autoBoost depth ∧ p.spring s springTweak autoBoost depth ≤
      roundHalfEven (strengthLimit s.mass * if p.isHighGee s then 3 else 1)) ∧
    0 < p.damper s springTweak damperTweak autoBoost depth ∧
      p.damper s springTweak damperTweak autoBoost depth ≤ max (1 / 10) (roundHalfEven
        (√(strengthLimit s.mass) * damperTweak * if p.isHighGee s then 6 / 5 else 1)) := by
  have hl := strengthLimit_bounds s.mass
  refine ⟨hl, ⟨?_, ?_⟩, ?_, ?_⟩
  · rw [spring_eq]; exact lt_max_of_lt_left (by norm_num)
  · rw [spring_eq]
    have hf : (1 : ℝ) ≤ if p.isHighGee s then 3 else 1 := by split_ifs <;> norm_num
    have hs : p.limitedSpring s springTweak autoBoost depth ≤ strengthLimit s.mass := by
      rw [limitedSpring_eq]; exact max_le (by linarith) (min_le_left _ _)
    apply max_le
    · have h5 : (5000 : ℝ) ≤ strengthLimit s.mass * if p.isHighGee s then 3 else 1 := by nlinarith
      have hr := (abs_le.1 (abs_round_sub (strengthLimit s.mass * if p.isHighGee s then 3 else 1))).1
      linarith
    · exact round_mono (mul_le_mul_of_nonneg_right hs (by linarith))
  · unfold SuspensionPart.damper
    simp only []
    rw [greatest_eq, num_decimal]
    exact lt_max_of_lt_left (by norm_num)
  · unfold SuspensionPart.damper
    simp only []
    rw [greatest_eq, num_decimal, num_decimal 12, round_eq, num_decimal 1 2]
    refine max_le_max (by norm_num) (round_mono ?_)
    have hr : ∀ x : ℝ, Num.sqrt (clampBetween (((1 : ℕ) : ℝ) / ((10 ^ 2 : ℕ) : ℝ))
        (strengthLimit s.mass) x) ≤ √(strengthLimit s.mass) := fun x =>
      Real.sqrt_le_sqrt (clampBetween_le (by norm_num; linarith) x)
    split_ifs
    · have h12 : ((12 : ℕ) : ℝ) / ((10 ^ 1 : ℕ) : ℝ) = 6 / 5 := by norm_num
      rw [h12]
      exact mul_le_mul_of_nonneg_right (mul_le_mul_of_nonneg_right (hr _) hd) (by norm_num)
    · rw [mul_one]
      exact mul_le_mul_of_nonneg_right (hr _) hd

/-! ## 눌릴수록 세지는 용수철 -/

theorem boostCurve_nonneg (base power : ℝ) : 0 ≤ boostCurve base power := by
  unfold boostCurve roundTo
  simp only []
  rw [num_nat 10, round_eq]
  refine div_nonneg (round_nonneg (mul_nonneg ?_ (by norm_num))) (by norm_num)
  split_ifs
  · exact le_trans (by rw [num_decimal]; norm_num) (low_le_clampBetween _ _ _)
  · rw [num_nat 10000000]; norm_num

section Literals

attribute [local instance] wholeLiteral decimalLiteral

private theorem boostCurve_steps (base power : ℝ) : ∃ y : ℝ,
    y = Num.pow (clampBetween 0 2 base) (clampBetween 0.01 1 power) ∧
    boostCurve base power = roundTo 10
      (if OrderedNum.lt y 2 then clampBetween 0.01 10000000 (y / (2 - y)) else 10000000) :=
  ⟨_, rfl, rfl⟩

end Literals

theorem boostCurve_mono (power : ℝ) : Monotone fun base => boostCurve base power := by
  intro a b h
  show boostCurve a power ≤ boostCurve b power
  obtain ⟨y, hy, ey⟩ := boostCurve_steps a power
  obtain ⟨z, hz, ez⟩ := boostCurve_steps b power
  have hyz : y ≤ z := by
    rw [hy, hz]
    refine Real.rpow_le_rpow ?_ (clampBetween_mono _ _ h) ?_
    · refine le_trans (le_of_eq ?_) (low_le_clampBetween _ _ _); rw [num_nat 0]; norm_num
    · refine le_trans ?_ (low_le_clampBetween _ _ _); rw [num_decimal]; norm_num
  rw [ey, ez]
  refine roundTo_mono (by rw [num_nat 10]; norm_num) ?_
  have two : (@OfNat.ofNat ℝ 2 (wholeLiteral 2)) = 2 := by rw [num_nat 2]
  have low : (@OfScientific.ofScientific ℝ decimalLiteral 1 true 2) ≤
      @OfNat.ofNat ℝ 10000000 (wholeLiteral 10000000) := by
    rw [num_decimal, num_nat 10000000]; norm_num
  simp only [lt_eq, decide_eq_true_eq]
  rw [two]
  split_ifs with hy2 hz2 hz2
  · refine clampBetween_mono _ _ ?_
    show y / (2 - y) ≤ z / (2 - z)
    rw [div_le_div_iff₀ (by linarith) (by linarith)]
    nlinarith
  · exact clampBetween_le low _
  · exact absurd (lt_of_le_of_lt hyz hz2) hy2
  · exact le_rfl

theorem compression_mono {p : SuspensionPart ℝ} (ht : 0 < p.travel) : Monotone p.compression :=
  fun _ _ h => div_le_div_of_nonneg_right (sub_le_sub_right h _) ht.le

theorem boost_mono {p : SuspensionPart ℝ} (ht : 0 < p.travel) (s : SuspensionSite ℝ)
    (autoBoost : ℝ) : Monotone (p.boost s autoBoost) := by
  intro x y h
  unfold SuspensionPart.boost
  exact boostCurve_mono _ (add_le_add_right (clampBetween_mono _ _
    (mul_le_mul_of_nonneg_right (compression_mono ht h) (boostCurve_nonneg _ _))) _)

theorem sprungLoad_mono {p : SuspensionPart ℝ} (ht : 0 < p.travel) {s : SuspensionSite ℝ}
    (hm : 0 ≤ s.mass) : Monotone (p.sprungLoad s) := by
  intro x y h
  unfold SuspensionPart.sprungLoad
  split_ifs
  · exact le_rfl
  · exact mul_le_mul_of_nonneg_left (compression_mono ht h) hm

theorem spring_mono {p : SuspensionPart ℝ} (ht : 0 < p.travel) (hr : 0 ≤ p.springRatio)
    {s : SuspensionSite ℝ} (hm : 0 ≤ s.mass) {springTweak : ℝ} (hs : 0 ≤ springTweak)
    (autoBoost : ℝ) : Monotone (p.spring s springTweak autoBoost) := by
  intro x y h
  rw [spring_eq, spring_eq]
  refine max_le_max le_rfl (round_mono (mul_le_mul_of_nonneg_right ?_ ?_))
  · rw [limitedSpring_eq, limitedSpring_eq]
    by_cases hx : p.rawSpring s springTweak autoBoost x ≤ 1 / 100
    · exact max_le (le_max_left _ _) (le_max_of_le_left ((min_le_right _ _).trans hx))
    · refine max_le_max le_rfl (min_le_min le_rfl ?_)
      have hc : 0 ≤ springTweak * p.springRatio := mul_nonneg hs hr
      have hb := boostCurve_nonneg
      have hbx : 0 ≤ p.boost s autoBoost x := hb _ _
      have hl := sprungLoad_mono ht hm h
      have hbm := boost_mono ht s autoBoost h
      have hpos : 0 < p.rawSpring s springTweak autoBoost x := by
        have := not_le.1 hx; linarith
      have hlx : 0 ≤ p.sprungLoad s x := by
        by_contra hneg
        have : springTweak * p.springRatio * p.sprungLoad s x * p.boost s autoBoost x ≤ 0 :=
          mul_nonpos_of_nonpos_of_nonneg
            (mul_nonpos_of_nonneg_of_nonpos hc (not_le.1 hneg).le) hbx
        exact absurd hpos (not_lt.2 this)
      exact mul_le_mul (mul_le_mul_of_nonneg_left hl hc) hbm hbx
        (mul_nonneg hc (hlx.trans hl))
  · split_ifs <;> norm_num

/-! ## 정지 눌림 -/

theorem force_eq (s : Strut ℝ) (depth speed : ℝ) : s.force depth speed =
    s.ownWeight + s.spring * (depth - s.reference) + s.damper * speed := rfl

theorem isResting_iff {s : Strut ℝ} {load depth : ℝ} :
    s.IsResting load depth ↔ s.ownWeight + s.spring * (depth - s.reference) = load := by
  unfold Strut.IsResting
  rw [force_eq, mul_zero, add_zero]

/-- 세기가 정해진 완충의 정지 눌림은 `restingDepth`다. -/
theorem restingDepth_isResting {s : Strut ℝ} (hk : 0 < s.spring) (load : ℝ) :
    s.IsResting load (s.restingDepth load) := by
  rw [isResting_iff]
  unfold Strut.restingDepth
  field_simp
  ring

/-- 세기가 정해진 완충에서 무게를 받치는 눌림은 하나뿐이다. -/
theorem resting_unique {s : Strut ℝ} (hk : 0 < s.spring) {load a b : ℝ}
    (ha : s.IsResting load a) (hb : s.IsResting load b) : a = b := by
  rw [isResting_iff] at ha hb
  have : s.spring * (a - b) = 0 := by linarith
  rcases mul_eq_zero.1 this with h | h <;> linarith

private theorem stiffening_unique {stiffness reference : ℝ → ℝ} (hk : Monotone stiffness)
    (hr : Antitone reference) {excess a b : ℝ} (h0 : ∀ x, 0 < stiffness x) (he : 0 ≤ excess)
    (ha : stiffness a * (a - reference a) = excess) (hb : stiffness b * (b - reference b) = excess) :
    a = b := by
  have key : ∀ x y, x < y → stiffness x * (x - reference x) = excess →
      stiffness y * (y - reference y) = excess → False := by
    intro x y h hx hy
    have hxr : 0 ≤ x - reference x := by
      by_contra hneg
      have := mul_neg_of_pos_of_neg (h0 x) (not_le.1 hneg)
      linarith
    have h1 := hk h.le
    have h2 := hr h.le
    have h3 : x - reference x < y - reference y := by linarith
    have := mul_lt_mul' h1 h3 hxr (h0 y)
    linarith
  rcases lt_trichotomy a b with h | h | h
  · exact (key a b h ha hb).elim
  · exact h
  · exact (key b a h hb ha).elim

/-- 게임이 눌림에 따라 용수철을 다시 정해도, 받치는 무게가 다리 강체의 무게 이상이고 세기 배수와 더한 지수가 고정되고 넘긴 값이
구한 값과 같으면 무게를 받치는 눌림은 하나뿐이다. -/
theorem automatic_resting_unique {p : SuspensionPart ℝ} (ht : 0 < p.travel) (hr : 0 ≤ p.springRatio)
    {s : SuspensionSite ℝ} (hm : 0 ≤ s.mass) {springTweak : ℝ} (hs : 0 ≤ springTweak)
    (damperTweak autoBoost : ℝ) {ownWeight load : ℝ} (hw : 0 ≤ ownWeight)
    (hwl : ownWeight ≤ load) {a b : ℝ}
    (ha : (p.strutAt s springTweak damperTweak autoBoost ownWeight a).IsResting load a)
    (hb : (p.strutAt s springTweak damperTweak autoBoost ownWeight b).IsResting load b) :
    a = b := by
  rw [isResting_iff] at ha hb
  let strut := fun x => p.strutAt s springTweak damperTweak autoBoost ownWeight x
  have hk : Monotone fun x => (strut x).spring := by
    intro x y h
    show greatest (greatest (ownWeight / p.travel) _) (p.spring s springTweak autoBoost x) ≤
      greatest (greatest (ownWeight / p.travel) _) (p.spring s springTweak autoBoost y)
    rw [greatest_eq _ (p.spring s springTweak autoBoost x),
      greatest_eq _ (p.spring s springTweak autoBoost y)]
    exact max_le_max le_rfl (spring_mono ht hr hm hs autoBoost h)
  have h0 : ∀ x, 0 < (strut x).spring := by
    intro x
    show 0 < greatest _ (p.spring s springTweak autoBoost x)
    rw [greatest_eq, spring_eq]
    exact lt_max_of_lt_right (lt_max_of_lt_left (by norm_num))
  refine stiffening_unique (stiffness := fun x => (strut x).spring)
    (reference := fun x => (strut x).reference) hk ?_ h0 (sub_nonneg.2 hwl) ?_ ?_
  · intro x y h
    show settledTarget _ _ _ * p.travel ≤ settledTarget _ _ _ * p.travel
    refine mul_le_mul_of_nonneg_right (clampBetween_mono _ _ ?_) ht.le
    exact div_le_div_of_nonneg_right (div_le_div_of_nonneg_left hw (h0 x) (hk h)) ht.le
  · show (strut a).spring * _ = _
    have : (strut a).ownWeight = ownWeight := rfl
    change ownWeight + (strut a).spring * (a - (strut a).reference) = load at ha
    linarith
  · show (strut b).spring * _ = _
    change ownWeight + (strut b).spring * (b - (strut b).reference) = load at hb
    linarith

private theorem passOver_near {threshold : ℝ} (h : 0 ≤ threshold) (passed next : ℝ) :
    |passOver threshold passed next - next| ≤ threshold := by
  unfold passOver
  rw [lt_eq]
  by_cases hc : threshold < Num.abs (next - passed)
  · simp [hc, h]
  · simp only [hc, decide_false, Bool.false_eq_true, ite_false]
    rw [abs_sub_comm]; exact not_lt.1 hc

section Literals

attribute [local instance] wholeLiteral decimalLiteral

private theorem frame_passedSpring (h : SuspensionState ℝ) (p : SuspensionPart ℝ)
    (s : SuspensionSite ℝ) (depth : ℝ) : (h.frame p s depth).passedSpring = passOver 3 h.passedSpring
      (p.spring s (h.frame p s depth).springTweak (h.frame p s depth).autoBoost depth) := rfl

end Literals

/-- 넘긴 용수철은 구한 용수철에서 3 kN/m 넘게 벗어나지 않는다. -/
theorem passedSpring_near (h : SuspensionState ℝ) (p : SuspensionPart ℝ) (s : SuspensionSite ℝ)
    (depth : ℝ) : |(h.frame p s depth).passedSpring -
      p.spring s (h.frame p s depth).springTweak (h.frame p s depth).autoBoost depth| ≤ 3 := by
  rw [frame_passedSpring, num_nat 3, Nat.cast_ofNat]
  exact passOver_near (by norm_num) _ _

private theorem clampBetween_gap {low high x y : ℝ} (h : x ≤ y) :
    clampBetween low high y - clampBetween low high x ≤ y - x := by
  rw [clampBetween_eq, clampBetween_eq]
  rcases max_cases low (min high y) with ⟨h1, _⟩ | ⟨h1, _⟩ <;>
  rcases max_cases low (min high x) with ⟨h2, _⟩ | ⟨h2, _⟩ <;>
  rcases min_cases high y with ⟨h3, _⟩ | ⟨h3, _⟩ <;>
  rcases min_cases high x with ⟨h4, _⟩ | ⟨h4, _⟩ <;> rw [h1, h2] <;> linarith

private theorem settledStrut_spring (k d w travel : ℝ) :
    (settledStrut k d w travel).spring = max (max (w / travel) (1 / 10)) k := by
  unfold settledStrut
  simp only []
  rw [greatest_eq, greatest_eq, num_decimal]
  norm_num

private theorem settledStrut_reference (k d w travel : ℝ) : (settledStrut k d w travel).reference =
    clampBetween (1 / 10) 1 (w / (settledStrut k d w travel).spring / travel) * travel := by
  show settledTarget (settledStrut k d w travel).spring w travel * travel = _
  unfold settledTarget
  have tenth : @OfScientific.ofScientific ℝ decimalLiteral 1 true 1 = 1 / 10 := by
    rw [num_decimal]; norm_num
  rw [tenth, num_nat 1, Nat.cast_one]

private theorem settledStrut_spring_pos (k d w travel : ℝ) :
    0 < (settledStrut k d w travel).spring := by
  rw [settledStrut_spring]
  exact lt_max_of_lt_left (lt_max_of_lt_right (by norm_num))

private theorem settled_spread {w travel load a b k₁ k₂ d₁ d₂ : ℝ} (ht : 0 < travel) (hw : 0 ≤ w)
    (hwl : w ≤ load) (hab : a < b) (hk : k₁ - 6 ≤ k₂)
    (ha : (settledStrut k₁ d₁ w travel).IsResting load a)
    (hb : (settledStrut k₂ d₂ w travel).IsResting load b) :
    b - a ≤ 6 * load /
      ((settledStrut k₁ d₁ w travel).spring * (settledStrut k₂ d₂ w travel).spring) := by
  rw [isResting_iff] at ha hb
  have e₁ : (settledStrut k₁ d₁ w travel).ownWeight = w := rfl
  have e₂ : (settledStrut k₂ d₂ w travel).ownWeight = w := rfl
  rw [e₁] at ha
  rw [e₂] at hb
  have r₁ := settledStrut_reference k₁ d₁ w travel
  have r₂ := settledStrut_reference k₂ d₂ w travel
  have s₁ := settledStrut_spring k₁ d₁ w travel
  have s₂ := settledStrut_spring k₂ d₂ w travel
  have p₁ := settledStrut_spring_pos k₁ d₁ w travel
  have p₂ := settledStrut_spring_pos k₂ d₂ w travel
  set S₁ := (settledStrut k₁ d₁ w travel).spring
  set S₂ := (settledStrut k₂ d₂ w travel).spring
  set R₁ := (settledStrut k₁ d₁ w travel).reference
  set R₂ := (settledStrut k₂ d₂ w travel).reference
  have h6 : S₁ - 6 ≤ S₂ := by
    rw [s₁, s₂, sub_le_iff_le_add]
    refine max_le ((le_max_left _ k₂).trans (by linarith)) ?_
    have := le_max_right (max (w / travel) (1 / 10)) k₂
    linarith
  have xa : a = R₁ + (load - w) / S₁ := by field_simp; linarith
  have xb : b = R₂ + (load - w) / S₂ := by field_simp; linarith
  rcases le_or_gt S₁ S₂ with hle | hlt
  · exfalso
    have hr : R₂ ≤ R₁ := by
      rw [r₁, r₂]
      refine mul_le_mul_of_nonneg_right (clampBetween_mono _ _ ?_) ht.le
      exact div_le_div_of_nonneg_right (div_le_div_of_nonneg_left hw p₁ hle) ht.le
    have he : (load - w) / S₂ ≤ (load - w) / S₁ :=
      div_le_div_of_nonneg_left (by linarith) p₁ hle
    linarith
  · have hx : w / S₁ / travel ≤ w / S₂ / travel :=
      div_le_div_of_nonneg_right (div_le_div_of_nonneg_left hw p₂ hlt.le) ht.le
    have hr : R₂ - R₁ ≤ w / S₂ - w / S₁ := by
      rw [r₁, r₂, ← sub_mul]
      refine (mul_le_mul_of_nonneg_right (clampBetween_gap hx) ht.le).trans (le_of_eq ?_)
      field_simp
    have hsum : b - a ≤ load * (S₁ - S₂) / (S₁ * S₂) := by
      have : load * (S₁ - S₂) / (S₁ * S₂) =
          (w / S₂ - w / S₁) + ((load - w) / S₂ - (load - w) / S₁) := by field_simp; ring
      rw [this]; linarith
    refine hsum.trans (div_le_div_of_nonneg_right ?_ (mul_pos p₁ p₂).le)
    nlinarith

/-- 넘긴 값은 문턱 안에서 구한 값과 다를 수 있어 게임이 용수철을 다시 정하는 완충의 정지 눌림은 하나가 아니다. 받치는 무게가 다리
강체의 무게 이상이면, 앞 프레임의 값이 무엇이든 세기 배수와 더한 지수가 같은 두 정지 눌림의 차이는 이 값을 넘지 않는다. -/
theorem passed_resting_spread {p : SuspensionPart ℝ} (ht : 0 < p.travel) (hr : 0 ≤ p.springRatio)
    {s : SuspensionSite ℝ} (hm : 0 ≤ s.mass) {ownWeight load : ℝ} (hw : 0 ≤ ownWeight)
    (hwl : ownWeight ≤ load) (h₁ h₂ : SuspensionState ℝ) {a b : ℝ}
    (htweak : (h₁.frame p s a).springTweak = (h₂.frame p s b).springTweak)
    (hboost : (h₁.frame p s a).autoBoost = (h₂.frame p s b).autoBoost)
    (hs : 0 ≤ (h₁.frame p s a).springTweak)
    (ha : ((h₁.frame p s a).strut p ownWeight).IsResting load a)
    (hb : ((h₂.frame p s b).strut p ownWeight).IsResting load b) :
    |a - b| ≤ 6 * load / (((h₁.frame p s a).strut p ownWeight).spring *
      ((h₂.frame p s b).strut p ownWeight).spring) := by
  have n₁ := abs_le.1 (passedSpring_near h₁ p s a)
  have n₂ := abs_le.1 (passedSpring_near h₂ p s b)
  rw [← htweak, ← hboost] at n₂
  have mono := spring_mono ht hr hm hs (h₁.frame p s a).autoBoost
  rcases lt_trichotomy a b with h | h | h
  · rw [abs_sub_comm, abs_of_pos (sub_pos.2 h)]
    exact settled_spread ht hw hwl h (by have := mono h.le; linarith) ha hb
  · rw [h, sub_self, abs_zero]
    exact div_nonneg (by linarith)
      (mul_pos (settledStrut_spring_pos _ _ _ _) (settledStrut_spring_pos _ _ _ _)).le
  · rw [abs_of_pos (sub_pos.2 h), mul_comm (Strut.spring _)]
    exact settled_spread ht hw hwl h (by have := mono h.le; linarith) hb ha

/-! ## 총질량이 다른 두 기체 -/

theorem uncappedSpring_eq (p : SuspensionPart ℝ) (s : SuspensionSite ℝ)
    (springTweak autoBoost depth : ℝ) : p.uncappedSpring s springTweak autoBoost depth =
      (if p.isHighGee s then 3 else 1) * p.rawSpring s springTweak autoBoost depth := by
  unfold SuspensionPart.uncappedSpring
  simp only []
  rw [num_nat 3]
  split_ifs <;> norm_num [mul_comm]

private theorem mass_gap_of_le {p : SuspensionPart ℝ} (ht : 0 < p.travel) (hr : 0 ≤ p.springRatio)
    {s₁ s₂ : SuspensionSite ℝ} (hg : s₁.surfaceGee = s₂.surfaceGee)
    (hv : s₁.gravityMultiplier = s₂.gravityMultiplier) {t₁ t₂ autoBoost μ η : ℝ}
    (hμ : 1 ≤ μ) (hη : 1 ≤ η) {u₁ u₂ : Strut ℝ} {l₁ l₂ a b : ℝ}
    (hw₁ : 0 < t₁ * p.sprungLoad s₁ a) (hw₂ : 0 < t₂ * p.sprungLoad s₂ b)
    (hE₁ : u₁.ownWeight < l₁) (hE₂ : u₂.ownWeight < l₂)
    (hk₁ : 0 < u₁.spring) (hk₂ : 0 < u₂.spring)
    (hu : u₁.spring ≤ η * p.uncappedSpring s₁ t₁ autoBoost a)
    (hl : p.uncappedSpring s₂ t₂ autoBoost b ≤ η * u₂.spring)
    (hload : u₂.loadPerShare p s₂ t₂ l₂ b ≤ μ * u₁.loadPerShare p s₁ t₁ l₁ a)
    (hr₁ : u₁.reference = p.travel / 10) (hr₂ : u₂.reference = p.travel / 10)
    (ha : u₁.IsResting l₁ a) (hb : u₂.IsResting l₂ b) (hab : a ≤ b) :
    b - p.travel / 10 ≤ μ * η ^ 2 * (a - p.travel / 10) := by
  rw [isResting_iff, hr₁] at ha
  rw [isResting_iff, hr₂] at hb
  have hhigh : p.isHighGee s₂ = p.isHighGee s₁ := by unfold SuspensionPart.isHighGee; rw [hg]
  have hboost : p.boost s₂ autoBoost b = p.boost s₁ autoBoost b := by
    unfold SuspensionPart.boost; rw [hg, hv]
  rw [uncappedSpring_eq] at hu hl
  rw [hhigh] at hl
  have hf : (0 : ℝ) < if p.isHighGee s₁ then 3 else 1 := by split_ifs <;> norm_num
  set factor : ℝ := if p.isHighGee s₁ then 3 else 1
  unfold SuspensionPart.rawSpring at hu hl
  rw [hboost] at hl
  unfold Strut.loadPerShare at hload
  have hB := boost_mono ht s₁ autoBoost hab
  have hB₀ : 0 ≤ p.boost s₁ autoBoost a := boostCurve_nonneg _ _
  set B₁ := p.boost s₁ autoBoost a
  set B₂ := p.boost s₁ autoBoost b
  set w₁ := t₁ * p.sprungLoad s₁ a with hw₁'
  set w₂ := t₂ * p.sprungLoad s₂ b with hw₂'
  have hE1 : l₁ - u₁.ownWeight = u₁.spring * (a - p.travel / 10) := by linarith
  have hE2 : l₂ - u₂.ownWeight = u₂.spring * (b - p.travel / 10) := by linarith
  have e₁ : 0 < l₁ - u₁.ownWeight := sub_pos.2 hE₁
  have e₂ : 0 < l₂ - u₂.ownWeight := sub_pos.2 hE₂
  set E₁ := l₁ - u₁.ownWeight
  set E₂ := l₂ - u₂.ownWeight
  have hcross : E₂ * w₁ ≤ μ * (E₁ * w₂) := by
    rw [mul_div_assoc', div_le_div_iff₀ hw₂ hw₁] at hload
    linarith
  have c0 : 0 ≤ factor * p.springRatio := mul_nonneg hf.le hr
  have μ0 : 0 ≤ μ := by linarith
  have η0 : 0 ≤ η := by linarith
  have main : E₂ * u₁.spring ≤ μ * η ^ 2 * (E₁ * u₂.spring) := by
    calc E₂ * u₁.spring ≤ E₂ * (η * (factor * (t₁ * p.springRatio * p.sprungLoad s₁ a * B₁))) :=
          mul_le_mul_of_nonneg_left hu e₂.le
      _ = η * (factor * p.springRatio) * B₁ * (E₂ * w₁) := by rw [hw₁']; ring
      _ ≤ η * (factor * p.springRatio) * B₁ * (μ * (E₁ * w₂)) :=
          mul_le_mul_of_nonneg_left hcross (mul_nonneg (mul_nonneg η0 c0) hB₀)
      _ = (η * (factor * p.springRatio) * (μ * (E₁ * w₂))) * B₁ := by ring
      _ ≤ (η * (factor * p.springRatio) * (μ * (E₁ * w₂))) * B₂ :=
          mul_le_mul_of_nonneg_left hB (mul_nonneg (mul_nonneg η0 c0)
            (mul_nonneg μ0 (mul_pos e₁ hw₂).le))
      _ = μ * η * E₁ * (factor * (t₂ * p.springRatio * p.sprungLoad s₂ b * B₂)) := by
          rw [hw₂']; ring
      _ ≤ μ * η * E₁ * (η * u₂.spring) :=
          mul_le_mul_of_nonneg_left hl (mul_nonneg (mul_nonneg μ0 η0) e₁.le)
      _ = μ * η ^ 2 * (E₁ * u₂.spring) := by ring
  rw [hE1, hE2] at main
  have : (u₁.spring * u₂.spring) * (b - p.travel / 10) ≤
      (u₁.spring * u₂.spring) * (μ * η ^ 2 * (a - p.travel / 10)) := by linarith
  exact le_of_mul_le_mul_left this (mul_pos hk₁ hk₂)

/-- 같은 부품으로 같은 천체에 선, 중력 배수와 더한 지수가 같은 두 기체에서, 저마다 받치는 무게가 다리 강체의 무게보다 크고 몫당
하중이 서로 `μ`배 안이고 물리 엔진이 쓰는 용수철이 상한·반올림·문턱을 거치기 전의 값(고중력 배수는 곱한 것)과 `η`배 안이며 힘의
기준점이 아래 끝에 있으면, 정지 눌림의 차이는 총질량이 달라도 이 값을 넘지 않는다. 두 배율이 1이면 정지 눌림이 같다. -/
theorem resting_near_for_any_mass {p : SuspensionPart ℝ} (ht : 0 < p.travel)
    (hr : 0 ≤ p.springRatio) {s₁ s₂ : SuspensionSite ℝ} (hg : s₁.surfaceGee = s₂.surfaceGee)
    (hv : s₁.gravityMultiplier = s₂.gravityMultiplier)
    {springTweak₁ springTweak₂ autoBoost μ η : ℝ} (hμ : 1 ≤ μ) (hη : 1 ≤ η)
    {strut₁ strut₂ : Strut ℝ} {load₁ load₂ a b : ℝ}
    (hw₁ : 0 < springTweak₁ * p.sprungLoad s₁ a) (hw₂ : 0 < springTweak₂ * p.sprungLoad s₂ b)
    (hE₁ : strut₁.ownWeight < load₁) (hE₂ : strut₂.ownWeight < load₂)
    (hk₁ : 0 < strut₁.spring) (hk₂ : 0 < strut₂.spring)
    (hu₁ : strut₁.spring ≤ η * p.uncappedSpring s₁ springTweak₁ autoBoost a)
    (hd₁ : p.uncappedSpring s₁ springTweak₁ autoBoost a ≤ η * strut₁.spring)
    (hu₂ : strut₂.spring ≤ η * p.uncappedSpring s₂ springTweak₂ autoBoost b)
    (hd₂ : p.uncappedSpring s₂ springTweak₂ autoBoost b ≤ η * strut₂.spring)
    (hl₁ : strut₁.loadPerShare p s₁ springTweak₁ load₁ a ≤
      μ * strut₂.loadPerShare p s₂ springTweak₂ load₂ b)
    (hl₂ : strut₂.loadPerShare p s₂ springTweak₂ load₂ b ≤
      μ * strut₁.loadPerShare p s₁ springTweak₁ load₁ a)
    (hr₁ : strut₁.reference = p.travel / 10) (hr₂ : strut₂.reference = p.travel / 10)
    (ha : strut₁.IsResting load₁ a) (hb : strut₂.IsResting load₂ b) :
    |a - b| ≤ (μ * η ^ 2 - 1) * (min a b - p.travel / 10) := by
  rcases le_total a b with h | h
  · have := mass_gap_of_le ht hr hg hv hμ hη hw₁ hw₂ hE₁ hE₂ hk₁ hk₂ hu₁ hd₂ hl₂ hr₁ hr₂ ha hb h
    rw [min_eq_left h, abs_sub_comm, abs_of_nonneg (sub_nonneg.2 h)]
    linarith
  · have := mass_gap_of_le ht hr hg.symm hv.symm hμ hη hw₂ hw₁ hE₂ hE₁ hk₂ hk₁ hu₂ hd₁ hl₁ hr₂ hr₁
      hb ha h
    rw [min_eq_right h, abs_of_nonneg (sub_nonneg.2 h)]
    linarith

end WheelModel
