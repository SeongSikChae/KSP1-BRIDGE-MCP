module

public import Mathlib.Tactic
public import Mathlib.Topology.Order.IntermediateValue
public import WaterModel.Limits

/-! 다른 증명이 가져다 쓰는 정리. 요구사항 ID 이름의 정리는 `WaterRequirements`에 있다. -/

@[expose] public section

namespace WaterModel

open OrbitModel AeroModel PropulsionModel DescentModel

/-! ## `ℝ`에서 본 연산 -/

private theorem num_zero : @OfNat.ofNat ℝ 0 (wholeLiteral 0) = (0 : ℝ) := Nat.cast_zero
private theorem num_one : @OfNat.ofNat ℝ 1 (wholeLiteral 1) = (1 : ℝ) := Nat.cast_one
private theorem num_ofNat (n : ℕ) [n.AtLeastTwo] :
    @OfNat.ofNat ℝ n (wholeLiteral n) = (OfNat.ofNat n : ℝ) := rfl
private theorem num_decimal (digits places : ℕ) :
    @OfScientific.ofScientific ℝ decimalLiteral digits true places =
      (digits : ℝ) / ((10 ^ places : ℕ) : ℝ) := rfl
private theorem lt_eq (a b : ℝ) : OrderedNum.lt a b = decide (a < b) := by
  rw [Bool.eq_iff_iff]; simp [OrderedNum.lt]
private theorem greatest_eq (a b : ℝ) : greatest a b = max a b := by
  unfold greatest
  rw [lt_eq]
  by_cases h : a < b
  · simp [h, h.le]
  · simp [h, not_lt.1 h]
private theorem least_eq (a b : ℝ) : least a b = min a b := by
  unfold least
  rw [lt_eq]
  by_cases h : b < a
  · simp [h, h.le]
  · simp [h, not_lt.1 h]
private theorem total_cons (value : ℝ) (rest : List ℝ) :
    total (value :: rest) = value + total rest := rfl
private theorem total_nil : total ([] : List ℝ) = 0 := num_zero

/-! ## 값의 범위 -/

/-- 상자의 크기가 0보다 크고, 면의 넓이와 부력 배수가 음수가 아니다. -/
structure BuoyantPart.IsPhysical (p : BuoyantPart ℝ) : Prop where
  width : 0 < p.box.size.x
  height : 0 < p.box.size.y
  length : 0 < p.box.size.z
  areas : ∀ side, 0 ≤ (p.box.faces side).area
  buoyancy : 0 ≤ p.buoyancy

/-- 위쪽이 `up`인 자세에서 기준점이 상자의 가장 얕은 곳보다 깊다. 기준점이 윗면에 있는 부품이 곧추서면 어긋나며, 그때 부력은
부품이 다 잠기는 깊이에서 뛴다. -/
def BuoyantPart.HasDeepReference (p : BuoyantPart ℝ) (up : V3 ℝ) : Prop :=
  (p.depths ⟨up, 0⟩).shallowest < (p.depths ⟨up, 0⟩).reference

/-! ## 잠긴 비율 -/

private noncomputable def curved (usesSine : Bool) (x : ℝ) : ℝ :=
  if usesSine then Real.sin (x * Real.pi - Real.pi / 2) * (1 / 2) + 1 / 2 else x

private theorem curved_bounds (usesSine : Bool) {x : ℝ} (low : 0 ≤ x) (high : x ≤ 1) :
    0 ≤ curved usesSine x ∧ curved usesSine x ≤ 1 := by
  unfold curved
  split
  · have h1 := Real.neg_one_le_sin (x * Real.pi - Real.pi / 2)
    have h2 := Real.sin_le_one (x * Real.pi - Real.pi / 2)
    constructor <;> linarith
  · exact ⟨low, high⟩

private theorem curved_mono (usesSine : Bool) {x y : ℝ} (low : 0 ≤ x) (h : x ≤ y) (high : y ≤ 1) :
    curved usesSine x ≤ curved usesSine y := by
  unfold curved
  split
  · have positive := Real.pi_pos
    have := Real.sin_le_sin_of_le_of_le_pi_div_two
      (x := x * Real.pi - Real.pi / 2) (y := y * Real.pi - Real.pi / 2)
      (by nlinarith) (by nlinarith) (by nlinarith)
    linarith
  · exact h

private theorem curved_continuous (usesSine : Bool) : Continuous (curved usesSine) := by
  unfold curved
  cases usesSine
  · exact continuous_id
  · simp only [ite_true]; fun_prop

private theorem curved_zero (usesSine : Bool) : curved usesSine 0 = 0 := by
  unfold curved
  split
  · rw [zero_mul, zero_sub, Real.sin_neg, Real.sin_pi_div_two]; norm_num
  · rfl

private theorem curved_one (usesSine : Bool) : curved usesSine 1 = 1 := by
  unfold curved
  split
  · rw [show 1 * Real.pi - Real.pi / 2 = Real.pi / 2 by ring, Real.sin_pi_div_two]; norm_num
  · rfl

/-- 사인으로 바꾸기 전의 비율. 상자의 중심의 깊이 `d`, 중심에서 가장 깊은 곳까지 `r`, 중심에서 기준점까지 얕아지는 깊이
`e`로 적는다. -/
private noncomputable def plainShare (r e d : ℝ) : ℝ :=
  if d + r ≤ 0 then 0
  else if r ≤ d then 1
  else if e < d then 1 / 2 + (d - e) / (r - e) / 2
  else (d + r) / (r + e) / 2

private theorem plainShare_bounds (r e d : ℝ) : 0 ≤ plainShare r e d ∧ plainShare r e d ≤ 1 := by
  unfold plainShare
  split_ifs with dry full deep
  · norm_num
  · norm_num
  · have h1 : 0 ≤ (d - e) / (r - e) := div_nonneg (by linarith) (by linarith)
    have h2 : (d - e) / (r - e) ≤ 1 := by rw [div_le_one (by linarith)]; linarith
    constructor <;> linarith
  · have h1 : 0 ≤ (d + r) / (r + e) := div_nonneg (by linarith) (by linarith)
    have h2 : (d + r) / (r + e) ≤ 1 := by rw [div_le_one (by linarith)]; linarith
    constructor <;> linarith

private theorem plainShare_mono (r e : ℝ) : Monotone (plainShare r e) := by
  intro a b h
  by_cases dry : a + r ≤ 0
  · rw [plainShare, ite_eq_left dry]; exact (plainShare_bounds r e b).1
  by_cases full : r ≤ b
  · have whole : plainShare r e b = 1 := by
      rw [plainShare, ite_eq_right (by linarith), ite_eq_left full]
    rw [whole]; exact (plainShare_bounds r e a).2
  have shallow : ¬r ≤ a := fun deep => full (deep.trans h)
  have wet : ¬b + r ≤ 0 := fun high => dry (by linarith)
  unfold plainShare
  rw [ite_eq_right dry, ite_eq_right wet, ite_eq_right shallow, ite_eq_right full]
  rw [not_le] at dry full
  by_cases first : e < a
  · rw [ite_eq_left first, ite_eq_left (first.trans_le h)]
    have := div_le_div_of_nonneg_right (sub_le_sub_right h e) (by linarith : 0 ≤ r - e)
    linarith
  rw [ite_eq_right first]
  rw [not_lt] at first
  have size : 0 < r + e := by linarith
  by_cases second : e < b
  · rw [ite_eq_left second]
    have below : (a + r) / (r + e) ≤ 1 := by rw [div_le_one size]; linarith
    have above : 0 ≤ (b - e) / (r - e) := div_nonneg (by linarith) (by linarith)
    linarith
  · rw [ite_eq_right second]
    have := div_le_div_of_nonneg_right (add_le_add_left h r) size.le
    linarith

private theorem submergedShare_eq (usesSine : Bool) (r e d : ℝ) :
    (⟨d + r, d - r, d - e⟩ : Depths ℝ).submergedShare usesSine =
      curved usesSine (plainShare r e d) := by
  have half : @OfScientific.ofScientific ℝ decimalLiteral 5 true 1 = (1 / 2 : ℝ) := by
    rw [num_decimal]; norm_num
  have two : @OfNat.ofNat ℝ 2 (wholeLiteral 2) = (2 : ℝ) := num_ofNat 2
  have sine (x : ℝ) : Num.sin (x * Num.pi - Num.pi / 2) * (1 / 2) + 1 / 2 = curved true x := rfl
  have plain (x : ℝ) : curved false x = x := rfl
  unfold Depths.submergedShare plainShare
  simp only [lt_eq, num_zero, num_one, half, two, Bool.not_eq_true', decide_eq_false_iff_not,
    decide_eq_true_eq, not_lt, sub_nonneg, sub_pos]
  by_cases dry : d + r ≤ 0
  · rw [ite_eq_left dry, ite_eq_left dry, curved_zero]
  rw [ite_eq_right dry, ite_eq_right dry]
  by_cases full : r ≤ d
  · rw [ite_eq_left full, ite_eq_left full, curved_one]
  rw [ite_eq_right full, ite_eq_right full, show d - e - (d - r) = r - e by ring,
    show d + r - (d - e) = r + e by ring]
  have shares : (if e < d then 1 / 2 + (d - e) / (r - e) * (1 / 2)
      else (d + r) / (r + e) * (1 / 2)) =
      if e < d then 1 / 2 + (d - e) / (r - e) / 2 else (d + r) / (r + e) / 2 := by
    split <;> ring
  rw [shares]
  cases usesSine
  · rw [ite_eq_right Bool.false_ne_true, plain]
  · rw [ite_eq_left rfl, sine]

/-! ## 상자의 깊이 -/

/-- 상자의 중심에서 기준점까지 얕아지는 깊이. -/
private noncomputable def BuoyantPart.rise (p : BuoyantPart ℝ) (up : V3 ℝ) : ℝ :=
  (p.reference.x - p.box.center.x) * (p.axes.toPart up).x +
    (p.reference.y - p.box.center.y) * (p.axes.toPart up).y +
    (p.reference.z - p.box.center.z) * (p.axes.toPart up).z

private theorem depthOf_place (p : BuoyantPart ℝ) (s : Pose ℝ) (point : V3 ℝ) :
    s.depthOf (p.place point) = -(s.altitude + p.offset.dot s.up + point.dot (p.axes.toPart s.up)) := by
  change -(s.altitude +
      ((p.offset.x + (point.x * p.axes.right.x + point.y * p.axes.up.x +
          point.z * p.axes.forward.x)) * s.up.x +
        (p.offset.y + (point.x * p.axes.right.y + point.y * p.axes.up.y +
          point.z * p.axes.forward.y)) * s.up.y +
        (p.offset.z + (point.x * p.axes.right.z + point.y * p.axes.up.z +
          point.z * p.axes.forward.z)) * s.up.z)) =
    -(s.altitude + (p.offset.x * s.up.x + p.offset.y * s.up.y + p.offset.z * s.up.z) +
      (point.x * (s.up.x * p.axes.right.x + s.up.y * p.axes.right.y + s.up.z * p.axes.right.z) +
        point.y * (s.up.x * p.axes.up.x + s.up.y * p.axes.up.y + s.up.z * p.axes.up.z) +
        point.z * (s.up.x * p.axes.forward.x + s.up.y * p.axes.forward.y +
          s.up.z * p.axes.forward.z)))
  ring

/-- 고도가 0일 때 상자의 중심의 깊이. -/
private noncomputable def BuoyantPart.base (p : BuoyantPart ℝ) (up : V3 ℝ) : ℝ :=
  -(p.offset.dot up + p.box.center.dot (p.axes.toPart up))

private theorem depths_eq (p : BuoyantPart ℝ) (s : Pose ℝ) :
    p.depths s = ⟨p.base s.up - s.altitude + p.reach s.up, p.base s.up - s.altitude - p.reach s.up,
      p.base s.up - s.altitude - p.rise s.up⟩ := by
  have center : s.depthOf (p.place p.box.center) = p.base s.up - s.altitude := by
    rw [depthOf_place]; unfold BuoyantPart.base; ring
  have reference : s.depthOf (p.place p.reference) =
      p.base s.up - s.altitude - p.rise s.up := by
    rw [depthOf_place]
    unfold BuoyantPart.base BuoyantPart.rise
    change -(_ + _ + (p.reference.x * _ + p.reference.y * _ + p.reference.z * _)) =
      -(_ + (p.box.center.x * _ + p.box.center.y * _ + p.box.center.z * _)) - _ - _
    ring
  unfold BuoyantPart.depths
  simp only [center, reference]

private theorem reach_nonneg {p : BuoyantPart ℝ} (physical : p.IsPhysical) (up : V3 ℝ) :
    0 ≤ p.reach up := by
  have half : @OfScientific.ofScientific ℝ decimalLiteral 5 true 1 = (1 / 2 : ℝ) := by
    rw [num_decimal]; norm_num
  have width := physical.width
  have height := physical.height
  have length := physical.length
  unfold BuoyantPart.reach
  rw [half]
  change 0 ≤ 1 / 2 * (p.box.size.x * |_| + p.box.size.y * |_| + p.box.size.z * |_|)
  positivity

private theorem rise_lt_reach {p : BuoyantPart ℝ} {up : V3 ℝ} (deep : p.HasDeepReference up) :
    p.rise up < p.reach up := by
  unfold BuoyantPart.HasDeepReference at deep
  rw [depths_eq] at deep
  dsimp only at deep
  linarith

private theorem share_eq (p : BuoyantPart ℝ) (s : Pose ℝ) :
    p.share s = if p.isShielded then 0 else
      curved p.usesSine (plainShare (p.reach s.up) (p.rise s.up) (p.base s.up - s.altitude)) := by
  unfold BuoyantPart.share
  rw [depths_eq, submergedShare_eq, num_zero]

/-- 잠긴 비율은 0과 1 사이다. -/
theorem share_bounds (p : BuoyantPart ℝ) (s : Pose ℝ) : 0 ≤ p.share s ∧ p.share s ≤ 1 := by
  rw [share_eq]
  split
  · exact ⟨le_rfl, zero_le_one⟩
  · have bounds := plainShare_bounds (p.reach s.up) (p.rise s.up) (p.base s.up - s.altitude)
    exact curved_bounds _ bounds.1 bounds.2

/-- 같은 자세로 더 가라앉으면 잠긴 비율은 줄지 않는다. -/
theorem share_le_of_sink (p : BuoyantPart ℝ) (up : V3 ℝ) {low high : ℝ} (sink : low ≤ high) :
    p.share ⟨up, high⟩ ≤ p.share ⟨up, low⟩ := by
  rw [share_eq, share_eq]
  split
  · exact le_rfl
  · exact curved_mono _ (plainShare_bounds _ _ _).1
      (plainShare_mono _ _ (by dsimp only; linarith)) (plainShare_bounds _ _ _).2

/-! ## 뜨는 조건 -/

private noncomputable def clip (x : ℝ) : ℝ := max 0 (min 1 x)

private theorem clip_bounds (x : ℝ) : 0 ≤ clip x ∧ clip x ≤ 1 :=
  ⟨le_max_left _ _, max_le zero_le_one (min_le_left _ _)⟩
private theorem clip_of_nonpos {x : ℝ} (h : x ≤ 0) : clip x = 0 :=
  max_eq_left ((min_le_right _ _).trans h)
private theorem clip_of_one_le {x : ℝ} (h : 1 ≤ x) : clip x = 1 := by
  unfold clip; rw [min_eq_left h]; exact max_eq_right zero_le_one
private theorem clip_of_mem {x : ℝ} (low : 0 ≤ x) (high : x ≤ 1) : clip x = x := by
  unfold clip; rw [min_eq_right high, max_eq_right low]
private theorem clip_continuous : Continuous clip := by unfold clip; fun_prop

/-- 물에 닿은 부품에서 `plainShare`와 같은, 이어진 함수. 물 밖에서는 부력의 얕은 깊이 배수가 0이라 값이 달라도 된다. -/
private noncomputable def evenShare (r e d : ℝ) : ℝ :=
  (if r + e ≤ 0 then 1 else clip ((d + r) / (r + e))) / 2 + clip ((d - e) / (r - e)) / 2

private theorem evenShare_bounds (r e d : ℝ) : 0 ≤ evenShare r e d ∧ evenShare r e d ≤ 1 := by
  have first := clip_bounds ((d + r) / (r + e))
  have second := clip_bounds ((d - e) / (r - e))
  unfold evenShare
  split <;> constructor <;> linarith [first.1, first.2, second.1, second.2]

private theorem evenShare_continuous (r e : ℝ) : Continuous (evenShare r e) := by
  have := clip_continuous
  unfold evenShare
  split <;> fun_prop

private theorem evenShare_full {r e d : ℝ} (deep : e < r) (full : r ≤ d) : evenShare r e d = 1 := by
  have second : clip ((d - e) / (r - e)) = 1 :=
    clip_of_one_le (by rw [le_div_iff₀ (by linarith)]; linarith)
  unfold evenShare
  rw [second]
  split
  · norm_num
  · rw [clip_of_one_le (by rw [le_div_iff₀ (by linarith)]; linarith)]; norm_num

private theorem plainShare_eq {r e d : ℝ} (deep : e < r) (wet : 0 < d + r) :
    plainShare r e d = evenShare r e d := by
  unfold plainShare
  rw [ite_eq_right (not_le.2 wet)]
  by_cases full : r ≤ d
  · rw [ite_eq_left full, evenShare_full deep full]
  rw [ite_eq_right full]
  rw [not_le] at full
  have size : 0 < r - e := by linarith
  unfold evenShare
  by_cases below : e < d
  · have second : clip ((d - e) / (r - e)) = (d - e) / (r - e) :=
      clip_of_mem (div_nonneg (by linarith) size.le) (by rw [div_le_one size]; linarith)
    rw [ite_eq_left below, second]
    by_cases under : r + e ≤ 0
    · rw [ite_eq_left under]
    · rw [not_le] at under
      rw [ite_eq_right (not_le.2 under),
        clip_of_one_le (by rw [le_div_iff₀ under]; linarith)]
  · rw [ite_eq_right below]
    rw [not_lt] at below
    have span : 0 < r + e := by linarith
    have first : clip ((d + r) / (r + e)) = (d + r) / (r + e) :=
      clip_of_mem (div_nonneg wet.le span.le) (by rw [div_le_one span]; linarith)
    have second : clip ((d - e) / (r - e)) = 0 :=
      clip_of_nonpos (div_nonpos_of_nonpos_of_nonneg (by linarith) size.le)
    rw [ite_eq_right (not_le.2 span), first, second]
    ring

private theorem shallowScale_eq (deepest : ℝ) : shallowScale deepest = min 1 (deepest * 5) := by
  have fifth : @OfScientific.ofScientific ℝ decimalLiteral 2 true 1 = (1 / 5 : ℝ) := by
    rw [num_decimal]; norm_num
  unfold shallowScale
  simp only [lt_eq, fifth, num_one, decide_eq_true_eq]
  split
  · rw [min_eq_right (by linarith)]; ring
  · rw [min_eq_left (by linarith)]

private theorem supportedMass_eq {p : BuoyantPart ℝ} (density : ℝ) {up : V3 ℝ}
    (deep : p.HasDeepReference up) (altitude : ℝ) :
    p.supportedMass density ⟨up, altitude⟩ = p.fullMass density *
      (curved p.usesSine (evenShare (p.reach up) (p.rise up) (p.base up - altitude)) *
        clip ((p.base up - altitude + p.reach up) * 5)) := by
  unfold BuoyantPart.supportedMass
  rw [shallowScale_eq, depths_eq, share_eq]
  by_cases shielded : p.isShielded = true
  · unfold BuoyantPart.fullMass
    rw [ite_eq_left shielded, num_zero, zero_mul, zero_mul]
  rw [ite_eq_right shielded]
  dsimp only
  by_cases wet : 0 < p.base up - altitude + p.reach up
  · rw [plainShare_eq (rise_lt_reach deep) wet, clip,
      max_eq_right (le_min zero_le_one (by linarith))]
  · rw [not_lt] at wet
    rw [clip_of_nonpos (by linarith), plainShare, ite_eq_left wet, curved_zero, zero_mul, mul_zero, mul_zero,
      mul_zero]

private theorem fullMass_nonneg {p : BuoyantPart ℝ} (physical : p.IsPhysical) {density : ℝ}
    (positive : 0 ≤ density) : 0 ≤ p.fullMass density := by
  have width := physical.width
  have height := physical.height
  have length := physical.length
  have volume : 0 ≤ p.box.displacement := by
    unfold FloatBox.displacement
    have right := physical.areas .right
    have up := physical.areas .up
    have forward := physical.areas .forward
    have two : @OfNat.ofNat ℝ 2 (wholeLiteral 2) = (2 : ℝ) := num_ofNat 2
    have three : @OfNat.ofNat ℝ 3 (wholeLiteral 3) = (3 : ℝ) := num_ofNat 3
    simp only [least_eq, two, three]
    split <;> positivity
  have factor : @OfScientific.ofScientific ℝ decimalLiteral 12 true 1 = (6 / 5 : ℝ) := by
    rw [num_decimal]; norm_num
  unfold BuoyantPart.fullMass
  rw [factor, num_zero]
  have := physical.buoyancy
  split <;> positivity

private theorem supportedMass_le {p : BuoyantPart ℝ} (physical : p.IsPhysical) {density : ℝ}
    (positive : 0 ≤ density) {up : V3 ℝ} (deep : p.HasDeepReference up) (altitude : ℝ) :
    p.supportedMass density ⟨up, altitude⟩ ≤ p.fullMass density := by
  rw [supportedMass_eq density deep]
  have even := evenShare_bounds (p.reach up) (p.rise up) (p.base up - altitude)
  have share := curved_bounds p.usesSine even.1 even.2
  have scale := clip_bounds ((p.base up - altitude + p.reach up) * 5)
  exact mul_le_of_le_one_right (fullMass_nonneg physical positive)
    ((mul_le_of_le_one_left scale.1 share.2).trans scale.2)

private theorem supportedMass_continuous {p : BuoyantPart ℝ} (density : ℝ) {up : V3 ℝ}
    (deep : p.HasDeepReference up) :
    Continuous fun altitude => p.supportedMass density ⟨up, altitude⟩ := by
  have h1 := curved_continuous p.usesSine
  have h2 := evenShare_continuous (p.reach up) (p.rise up)
  have h3 := clip_continuous
  simp only [supportedMass_eq density deep]
  fun_prop

private theorem supportedMass_dry {p : BuoyantPart ℝ} (density : ℝ) {up : V3 ℝ}
    (deep : p.HasDeepReference up) {altitude : ℝ} (high : p.base up + p.reach up ≤ altitude) :
    p.supportedMass density ⟨up, altitude⟩ = 0 := by
  rw [supportedMass_eq density deep, clip_of_nonpos (by linarith), mul_zero, mul_zero]

private theorem supportedMass_deep {p : BuoyantPart ℝ} (physical : p.IsPhysical) (density : ℝ)
    {up : V3 ℝ} (deep : p.HasDeepReference up) {altitude : ℝ}
    (low : altitude ≤ p.base up - p.reach up - 1) :
    p.supportedMass density ⟨up, altitude⟩ = p.fullMass density := by
  have size := reach_nonneg physical up
  rw [supportedMass_eq density deep, evenShare_full (rise_lt_reach deep) (by linarith), curved_one,
    clip_of_one_le (by linarith), mul_one, mul_one]

section Vessel

variable {density : ℝ} {up : V3 ℝ}

private theorem total_le (positive : 0 ≤ density) (altitude : ℝ) : ∀ parts : List (BuoyantPart ℝ),
    (∀ p ∈ parts, p.IsPhysical ∧ p.HasDeepReference up) →
    total (parts.map fun p => p.supportedMass density ⟨up, altitude⟩) ≤
      total (parts.map fun p => p.fullMass density)
  | [], _ => le_rfl
  | p :: rest, sound => by
    have head := sound p List.mem_cons_self
    have tail := total_le positive altitude rest fun q member =>
      sound q (List.mem_cons_of_mem _ member)
    simp only [List.map_cons, total_cons]
    exact add_le_add (supportedMass_le head.1 positive head.2 altitude) tail

private theorem total_continuous : ∀ parts : List (BuoyantPart ℝ),
    (∀ p ∈ parts, p.HasDeepReference up) →
    Continuous fun altitude => total (parts.map fun p => p.supportedMass density ⟨up, altitude⟩)
  | [], _ => by simpa only [List.map_nil, total_nil] using continuous_const
  | p :: rest, deep => by
    simp only [List.map_cons, total_cons]
    exact (supportedMass_continuous density (deep p List.mem_cons_self)).add
      (total_continuous rest fun q member => deep q (List.mem_cons_of_mem _ member))

private theorem total_dry : ∀ parts : List (BuoyantPart ℝ),
    (∀ p ∈ parts, p.HasDeepReference up) → ∀ᶠ altitude in Filter.atTop,
      total (parts.map fun p => p.supportedMass density ⟨up, altitude⟩) = 0
  | [], _ => by simp [total_nil]
  | p :: rest, deep => by
    filter_upwards [Filter.eventually_ge_atTop (p.base up + p.reach up),
      total_dry rest fun q member => deep q (List.mem_cons_of_mem _ member)] with altitude high tail
    rw [List.map_cons, total_cons, tail,
      supportedMass_dry density (deep p List.mem_cons_self) high, add_zero]

private theorem total_deep : ∀ parts : List (BuoyantPart ℝ),
    (∀ p ∈ parts, p.IsPhysical ∧ p.HasDeepReference up) → ∀ᶠ altitude in Filter.atBot,
      total (parts.map fun p => p.supportedMass density ⟨up, altitude⟩) =
        total (parts.map fun p => p.fullMass density)
  | [], _ => by simp
  | p :: rest, sound => by
    have head := sound p List.mem_cons_self
    filter_upwards [Filter.eventually_le_atBot (p.base up - p.reach up - 1),
      total_deep rest fun q member => sound q (List.mem_cons_of_mem _ member)] with altitude low tail
    rw [List.map_cons, total_cons, tail, supportedMass_deep head.1 density head.2 low]
    rfl

end Vessel

/-- 자세가 정해진 기체에 부력이 무게와 같은 높이가 있는 것은, 무게가 다 잠겼을 때의 부력 이하인 것과 같다. -/
theorem exists_balanced_iff (v : FloatingVessel ℝ) {density gravity : ℝ} (up : V3 ℝ)
    (sound : ∀ p ∈ v.parts, p.IsPhysical ∧ p.HasDeepReference up) (water : 0 < density)
    (weighs : 0 < gravity) (mass : 0 < v.mass) :
    (∃ altitude, v.netForce gravity density ⟨up, altitude⟩ = 0) ↔
      gravity * v.mass ≤ gravity * v.fullMass density := by
  have balanced : ∀ altitude, v.netForce gravity density ⟨up, altitude⟩ = 0 ↔
      v.supportedMass density ⟨up, altitude⟩ = v.mass := fun altitude => by
    unfold FloatingVessel.netForce
    rw [mul_eq_zero, sub_eq_zero]
    exact or_iff_right weighs.ne'
  simp only [balanced, mul_le_mul_iff_right₀ weighs]
  constructor
  · rintro ⟨altitude, equal⟩
    rw [← equal]
    exact total_le water.le altitude v.parts sound
  · intro enough
    have deepReference := fun p member => (sound p member).2
    obtain ⟨high, dry⟩ := (total_dry (density := density) v.parts deepReference).exists
    obtain ⟨low, deep⟩ := (total_deep (density := density) v.parts sound).exists
    exact mem_range_of_exists_le_of_exists_ge (total_continuous v.parts deepReference)
      ⟨high, dry.le.trans mass.le⟩ ⟨low, enough.trans deep.ge⟩

/-! ## 착수 파손 -/

private theorem abs_dot_le {v up : V3 ℝ} (unit : up.dot up = 1) : |v.dot up| ≤ v.norm := by
  refine Real.abs_le_sqrt ?_
  have lagrange : (v.dot up) ^ 2 = v.dot v * up.dot up - ((v.x * up.y - v.y * up.x) ^ 2 +
      (v.y * up.z - v.z * up.y) ^ 2 + (v.z * up.x - v.x * up.z) ^ 2) := by
    change (v.x * up.x + v.y * up.y + v.z * up.z) ^ 2 = (v.x * v.x + v.y * v.y + v.z * v.z) *
      (up.x * up.x + up.y * up.y + up.z * up.z) - _
    ring
  rw [lagrange, unit, mul_one]
  have := sq_nonneg (v.x * up.y - v.y * up.x)
  have := sq_nonneg (v.y * up.z - v.z * up.y)
  have := sq_nonneg (v.z * up.x - v.x * up.z)
  linarith

private theorem breaksOnEntry_iff (tolerance : ℝ) (up velocity : V3 ℝ) :
    breaksOnEntry tolerance up velocity = true ↔
      tolerance * (6 / 5) < max (1 / 10 * velocity.norm) (-(velocity.dot up)) := by
  have factor : @OfScientific.ofScientific ℝ decimalLiteral 12 true 1 = (6 / 5 : ℝ) := by
    rw [num_decimal]; norm_num
  have tenth : @OfScientific.ofScientific ℝ decimalLiteral 1 true 1 = (1 / 10 : ℝ) := by
    rw [num_decimal]; norm_num
  unfold breaksOnEntry
  rw [lt_eq, decide_eq_true_eq, greatest_eq, factor, tenth]

/-- 속력이 충돌 한계의 1.2배 이하이면 어느 방향으로 착수해도 부서지지 않는다. -/
theorem not_breaksOnEntry (tolerance : ℝ) (up velocity : V3 ℝ) (unit : up.dot up = 1)
    (slow : velocity.norm ≤ tolerance * 1.2) : breaksOnEntry tolerance up velocity = false := by
  rw [← Bool.not_eq_true, breaksOnEntry_iff, not_lt]
  have size : 0 ≤ velocity.norm := Real.sqrt_nonneg _
  have along := (abs_le.1 (abs_dot_le (v := velocity) unit)).1
  norm_num at slow
  exact max_le (by linarith) (by linarith)

/-- 속력이 충돌 한계의 12배를 넘으면 어느 방향으로 착수해도 부서진다. -/
theorem breaksOnEntry_of_fast (tolerance : ℝ) (up velocity : V3 ℝ)
    (fast : tolerance * 12 < velocity.norm) : breaksOnEntry tolerance up velocity = true := by
  rw [breaksOnEntry_iff]
  exact lt_max_of_lt_left (by linarith)

/-! ## 압력 한계 -/

/-- 난이도에서 압력 한계를 켰으면, 잠긴 부품의 압력이 한계를 넘는 것은 `limitDepth`보다 깊은 것과 같다. -/
theorem isExceeded_iff_deeper (seaPressure limit : ℝ) {gravity density : ℝ} (weighs : 0 < gravity)
    (water : 0 < density) (depth : ℝ) :
    (⟨true, limit⟩ : LoadLimit ℝ).isExceeded
        (partPressure (submergedPressure seaPressure gravity density depth) 0 false) = true ↔
      limitDepth seaPressure gravity density limit < depth := by
  unfold LoadLimit.isExceeded partPressure submergedPressure limitDepth
  simp only [Bool.true_and, Bool.false_eq_true, ite_false, lt_eq, decide_eq_true_eq]
  rw [div_lt_iff₀ (mul_pos weighs water)]
  constructor <;> intro h <;> linarith

end WaterModel
