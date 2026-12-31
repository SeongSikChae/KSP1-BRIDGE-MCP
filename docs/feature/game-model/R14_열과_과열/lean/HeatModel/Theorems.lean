module

public import Mathlib.Tactic
public import DescentModel.Theorems
public import PropulsionModel.Real
public import HeatModel.Update
public import HeatModel.Overheat
public import HeatModel.Ablation
public import HeatModel.Radiator
public import HeatModel.Engine

/-! 다른 증명이 가져다 쓰는 정리. 요구사항 ID 이름의 정리는 `HeatRequirements`에 있다. -/

@[expose] public section

namespace HeatModel

open OrbitModel AeroModel DescentModel ResourceModel

/-! ## `ℝ`에서 본 연산 -/

private theorem num_zero : @OfNat.ofNat ℝ 0 (wholeLiteral 0) = (0 : ℝ) := Nat.cast_zero
private theorem num_one : @OfNat.ofNat ℝ 1 (wholeLiteral 1) = (1 : ℝ) := Nat.cast_one
private theorem num_whole (n : ℕ) [n.AtLeastTwo] :
    @OfNat.ofNat ℝ n (wholeLiteral n) = (OfNat.ofNat n : ℝ) := rfl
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
private theorem clampUnit_bounds (x : ℝ) : 0 ≤ clampUnit x ∧ clampUnit x ≤ 1 := by
  unfold clampUnit
  rw [greatest_eq, least_eq, num_zero, num_one]
  exact ⟨le_max_left _ _, max_le zero_le_one (min_le_left _ _)⟩
private theorem total_eq (values : List ℝ) : PropulsionModel.total values = values.sum := by
  induction values with
  | nil => exact num_zero
  | cons x rest ih => simp only [PropulsionModel.total, List.foldr_cons, List.sum_cons] at ih ⊢
                      rw [ih]

/-! ## 값의 범위 -/

/-- 부품 설정의 값이 뜻이 있는 범위에 있다. -/
structure HeatPart.IsSound (p : HeatPart ℝ) : Prop where
  conductivity : 0 ≤ p.conductivity
  convectivity : 0 < p.convectivity
  emissivity : 0 < p.emissivity
  skinInnerFactor : 0 ≤ p.skinInnerFactor
  skinSkinFactor : 0 ≤ p.skinSkinFactor

structure Capacities.IsSound (c : Capacities ℝ) : Prop where
  inner : 0 < c.inner
  skin : 0 < c.skin

theorem capacities_sound (p : HeatPart ℝ) (area contents : ℝ) :
    (p.capacities area contents).IsSound := by
  have tenth : (0 : ℝ) < @OfScientific.ofScientific ℝ decimalLiteral 1 true 1 := by
    rw [num_decimal]; norm_num
  constructor
  · simp only [HeatPart.capacities, greatest_eq]; exact lt_of_lt_of_le tenth (le_max_right _ _)
  · simp only [HeatPart.capacities, greatest_eq]; exact lt_of_lt_of_le tenth (le_max_left _ _)

/-! ## 대류 -/

private theorem blend_eq (a b share : ℝ) :
    DescentModel.blend a b share = (1 - clampUnit share) * a + clampUnit share * b := by
  unfold DescentModel.blend; rw [num_one]

private theorem blend_pos {a b : ℝ} (ha : 0 < a) (hb : 0 < b) (share : ℝ) :
    0 < DescentModel.blend a b share := by
  rw [blend_eq]
  obtain ⟨h0, h1⟩ := clampUnit_bounds share
  rcases h1.lt_or_eq with h | h
  · nlinarith [mul_nonneg h0 hb.le, mul_pos (sub_pos.2 h) ha]
  · rw [h]; linarith

theorem densityFactor_pos {density : ℝ} (h : 0 < density) : 0 < densityFactor density := by
  unfold densityFactor
  split_ifs
  · exact h
  · exact Real.rpow_pos_of_pos h _

theorem convectiveCoefficient_pos (s : Stream ℝ) (rules : HeatRules ℝ) (hd : 0 < s.density)
    (hv : 0 < s.speed) (hr : 0 < rules.convectionFactor) : 0 < s.convectiveCoefficient rules := by
  have dense := densityFactor_pos hd
  have cubed : 0 < Num.pow s.speed (@OfNat.ofNat ℝ 3 (wholeLiteral 3)) :=
    Real.rpow_pos_of_pos hv _
  unfold Stream.convectiveCoefficient
  refine mul_pos ?_ hr
  split_ifs
  · simp only [num_whole, num_decimal]
    norm_num
    positivity
  · apply blend_pos
    · simp only [num_whole, num_decimal]
      norm_num
      positivity
    · refine mul_pos (mul_pos ?_ dense) cubed
      simp only [num_whole, num_decimal]
      norm_num

/-- 공기 속을 움직이는 노출된 표면과 공기 사이에는 온도 차이에 따라 열이 옮겨 간다. -/
theorem convection_coefficient_pos (p : HeatPart ℝ) (hp : p.IsSound) (s : Stream ℝ)
    (rules : HeatRules ℝ) (cover : ShockCover ℝ) (skinCapacity convective share dragCoefficient : ℝ)
    (hd : 0 < s.density) (hv : 0 < s.speed) (hr : 0 < rules.convectionFactor)
    (hc : 0 < cover.coefficient) (hs : 0 < skinCapacity) (ha : 0 < convective) (hf : 0 < share) :
    0 < (p.convection s rules cover skinCapacity convective share dragCoefficient).coefficient := by
  have air := convectiveCoefficient_pos s rules hd hv hr
  have flow : 0 < (s.airflow rules).convectiveCoefficient := by
    unfold Stream.airflow
    rw [lt_eq, num_zero]
    simpa [hd] using air
  simp only [HeatPart.convection, least_eq]
  refine lt_min (mul_pos (mul_pos (mul_pos (mul_pos (mul_pos flow ha) ?_) hp.convectivity) hc)
    (blend_pos ?_ ?_ _)) (mul_pos hs hf)
  · rw [num_decimal]; norm_num
  · rw [num_one]; exact one_pos
  · rw [num_whole]; norm_num

/-- 기류에 노출된 부품은 공기 속에 있고, 노출된 비율이 0보다 크고 1을 넘지 않는다. -/
theorem exposedShare_bounds {isShielded : Bool} {density radiating convective share : ℝ}
    (h : exposedShare isShielded density radiating convective = some share) :
    0 < density ∧ 0 < convective ∧ 0 < share ∧ share ≤ 1 := by
  have surface : 0 < surfaceArea radiating := by
    unfold surfaceArea
    rw [greatest_eq, num_decimal]
    exact lt_of_lt_of_le (by norm_num) (le_max_right _ _)
  have positive {x : ℝ} (hx : 0 < x) (hq : x ≤ convective / surfaceArea radiating) :
      0 < convective := by
    have := (le_div_iff₀ surface).1 hq
    exact lt_of_lt_of_le (mul_pos hx surface) this
  simp only [exposedShare, lt_eq, num_zero, num_one, num_decimal, Bool.or_eq_true,
    Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq, not_lt] at h
  split_ifs at h with h1 h2 h3
  · have hd : 0 < density := not_le.1 fun k => h1 (Or.inr k)
    obtain rfl := Option.some.inj h
    exact ⟨hd, positive (by norm_num) h2, one_pos, le_rfl⟩
  · have hd : 0 < density := not_le.1 fun k => h1 (Or.inr k)
    obtain rfl := Option.some.inj h
    have small : (0 : ℝ) < ((1 : ℕ) : ℝ) / ((10 ^ 3 : ℕ) : ℝ) := by norm_num
    refine ⟨hd, positive small h3.le, small.trans h3, (not_le.1 h2).le.trans ?_⟩
    norm_num

theorem convection_direction (c : Convection ℝ) (h : 0 < c.coefficient) (skin : ℝ) :
    (skin < c.temperature → 0 < c.heat skin) ∧ (c.temperature < skin → c.heat skin < 0) :=
  ⟨fun cold => mul_pos (sub_pos.2 cold) h, fun hot => mul_neg_of_neg_of_pos (sub_neg.2 hot) h⟩

/-! ## 복사 -/

private theorem fourthPower_eq (x : ℝ) : fourthPower x = x ^ 4 := by
  unfold fourthPower; ring

private theorem stefan_pos : (0 : ℝ) < DescentModel.stefanBoltzmann := by
  unfold DescentModel.stefanBoltzmann; rw [num_decimal]; norm_num

theorem emission_pos (p : HeatPart ℝ) (hp : p.IsSound) {area temperature background : ℝ}
    (ha : 0 < area) (hb : 0 ≤ background) (h : background < temperature) :
    0 < p.emission area temperature background := by
  unfold HeatPart.emission
  rw [fourthPower_eq, fourthPower_eq]
  refine mul_pos (mul_pos (mul_pos (sub_pos.2 (pow_lt_pow_left₀ h hb (by norm_num))) stefan_pos)
    (mul_pos hp.emissivity ?_)) ha
  rw [num_decimal]; norm_num

/-- 배경보다 뜨거운 표면이 있으면 패스마다 그만큼 열이 더 나간다. -/
theorem radiation_leaves (e : Exchange ℝ) (hp : e.part.IsSound) (ha : 0 < e.area)
    (hs : 0 < e.skinShare) (isOpen : e.isShielded = false) (t : Temperatures ℝ)
    (carried : SkinHeat ℝ) :
    (0 ≤ e.background.exposed → e.background.exposed < t.skin →
      (e.radiation t carried).exposed < carried.exposed) ∧
    (0 ≤ e.background.shaded → e.skinShare < 1 → e.background.shaded < t.shaded →
      (e.radiation t carried).shaded < carried.shaded) := by
  simp only [Exchange.radiation, isOpen, Bool.false_eq_true, ite_false, num_one]
  constructor
  · intro hb hot
    linarith [emission_pos e.part hp (mul_pos ha hs) hb hot]
  · intro hb hd hot
    linarith [emission_pos e.part hp (mul_pos ha (sub_pos.2 hd)) hb hot]

/-! ## 전도 -/

private theorem keptShare_eq {start change mean : ℝ} (h : 0 < (mean - start) / change) :
    keptShare start change mean = min 1 ((mean - start) / change) := by
  have hc : change ≠ 0 := fun h0 => by simp [h0] at h
  unfold keptShare
  simp only [lt_eq, num_zero, num_one, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  have e : (change - (start + change - mean)) / change = (mean - start) / change := by ring
  rw [e]
  rcases lt_or_gt_of_ne hc with neg | pos
  · split_ifs with q
    · rw [min_eq_right]
      rw [div_le_one_of_neg neg]
      rcases q with q | q <;> linarith [q.1, q.2]
    · rw [min_eq_left]
      rw [one_le_div_of_neg neg]
      by_contra k
      exact q (Or.inr ⟨neg, by linarith⟩)
  · split_ifs with q
    · rw [min_eq_right]
      rw [div_le_one pos]
      rcases q with q | q <;> linarith [q.1, q.2]
    · rw [min_eq_left]
      rw [one_le_div pos]
      by_contra k
      exact q (Or.inl ⟨pos, by linarith⟩)

/-- 줄인 전도는, 두 열용량이 정한 빠르기를 넘지 않는 `rate`로 흐르는 것과 같다. -/
theorem settledFlow_eq {ca cb rate : ℝ} (ha : 0 < ca) (hb : 0 < cb) (hr : 0 < rate) (a b : ℝ) :
    settledFlow ca cb rate a b = min rate (ca * cb / (ca + cb)) * (a - b) := by
  have hab : 0 < ca + cb := by positivity
  rcases eq_or_ne a b with rfl | ne
  · simp [settledFlow]
  have hd : a - b ≠ 0 := sub_ne_zero.2 ne
  have ea : ((a * ca + b * cb) / (ca + cb) - a) / (-(rate * (a - b)) / ca) =
      ca * cb / (ca + cb) / rate := by field_simp; ring
  have eb : ((a * ca + b * cb) / (ca + cb) - b) / (rate * (a - b) / cb) =
      ca * cb / (ca + cb) / rate := by field_simp; ring
  have hk : 0 < ca * cb / (ca + cb) / rate := by positivity
  unfold settledFlow
  simp only [greatest_eq, least_eq, num_zero]
  rw [keptShare_eq (by rw [ea]; exact hk), keptShare_eq (by rw [eb]; exact hk), ea, eb, min_self,
    max_eq_right (le_min zero_le_one hk.le)]
  rw [mul_right_comm, mul_min_of_nonneg _ _ hr.le, mul_one, mul_div_cancel₀ _ hr.ne']

/-- 전도 열은 온도 차이의 0 이상인 배수다. -/
theorem settledFlow_direction {ca cb rate : ℝ} (ha : 0 < ca) (hb : 0 < cb) (hr : 0 ≤ rate)
    (a b : ℝ) : ∃ k, 0 ≤ k ∧ settledFlow ca cb rate a b = k * (a - b) := by
  rcases hr.eq_or_lt with rfl | pos
  · exact ⟨0, le_rfl, by simp [settledFlow]⟩
  · exact ⟨_, by positivity, settledFlow_eq ha hb pos a b⟩

/-- `flow`가 온도 `a`인 쪽에서 `b`인 쪽으로 흐를 때, 찬 쪽에서 뜨거운 쪽으로 가지 않는다. -/
def RunsDownhill (flow a b : ℝ) : Prop := (0 < flow → b < a) ∧ (flow < 0 → a < b)

private theorem downhill_zero (a b : ℝ) : RunsDownhill 0 a b :=
  ⟨fun h => (lt_irrefl _ h).elim, fun h => (lt_irrefl _ h).elim⟩

private theorem settledFlow_downhill {ca cb rate : ℝ} (ha : 0 < ca) (hb : 0 < cb) (hr : 0 ≤ rate)
    (a b : ℝ) : RunsDownhill (settledFlow ca cb rate a b) a b := by
  obtain ⟨k, hk, e⟩ := settledFlow_direction ha hb hr a b
  rw [e]
  constructor
  · intro h
    by_contra c
    nlinarith [mul_nonneg hk (sub_nonneg.2 (not_lt.1 c))]
  · intro h
    by_contra c
    nlinarith [mul_nonneg hk (sub_nonneg.2 (not_lt.1 c))]

private theorem innerFlow_downhill {ca cb rate : ℝ} (ha : 0 < ca) (hb : 0 < cb) (hr : 0 ≤ rate)
    (a b : ℝ) : RunsDownhill (innerFlow ca cb rate a b) a b := by
  unfold innerFlow
  split_ifs
  · exact settledFlow_downhill ha hb hr a b
  · rw [num_zero]; exact downhill_zero a b

/-- 부품 안의 전도는 찬 곳에서 뜨거운 곳으로 가지 않는다. -/
theorem innerFlows_downhill (p : HeatPart ℝ) (hp : p.IsSound) (c : Capacities ℝ) (hc : c.IsSound)
    {area share : ℝ} (ha : 0 ≤ area) (hs : 0 < share) (h1 : share ≤ 1) (t : Temperatures ℝ) :
    RunsDownhill (p.innerFlows c area share t).skinToInner t.skin t.inner ∧
    RunsDownhill (p.innerFlows c area share t).shadedToInner t.shaded t.inner ∧
    RunsDownhill (p.innerFlows c area share t).skinToShaded t.skin t.shaded := by
  have hk := hp.conductivity
  have hi := hp.skinInnerFactor
  have hh := hp.skinSkinFactor
  have hr : 0 ≤ 1 - share := sub_nonneg.2 h1
  have root : 0 ≤ Num.sqrt area := Real.sqrt_nonneg _
  simp only [HeatPart.innerFlows, lt_eq, least_eq, num_zero, num_one, num_whole, num_decimal,
    decide_eq_true_eq]
  refine ⟨innerFlow_downhill (mul_pos hc.skin hs) hc.inner (by positivity) _ _, ?_, ?_⟩
  · split_ifs with h
    · exact innerFlow_downhill (mul_pos hc.skin (sub_pos.2 h)) hc.inner (by positivity) _ _
    · exact downhill_zero _ _
  · split_ifs with h
    · exact innerFlow_downhill (mul_pos hc.skin hs) (mul_pos hc.skin (sub_pos.2 h))
        (by positivity) _ _
    · exact downhill_zero _ _

/-- 두 부품 사이의 전도는 찬 부품에서 뜨거운 부품으로 가지 않는다. -/
theorem links_downhill (a b : Linked ℝ) (ha : a.part.IsSound) (hb : b.part.IsSound)
    (ca : a.capacities.IsSound) (cb : b.capacities.IsSound) (nodeArea : ℝ)
    (ta tb : Temperatures ℝ) :
    RunsDownhill (innerLink a b nodeArea ta tb) ta.inner tb.inner ∧
    RunsDownhill (skinLink a b nodeArea ta tb) (a.skinTemperature ta) (b.skinTemperature tb) := by
  have h1 := ha.conductivity
  have h2 := hb.conductivity
  have h3 := ha.skinSkinFactor
  have h4 := hb.skinSkinFactor
  have area : 0 ≤ linkArea nodeArea := by
    unfold linkArea
    rw [greatest_eq, num_decimal]
    exact le_max_of_le_right (by norm_num)
  have root : 0 ≤ Num.sqrt (linkArea nodeArea) := Real.sqrt_nonneg _
  constructor
  · unfold innerLink
    refine settledFlow_downhill ca.inner cb.inner ?_ _ _
    simp only [num_one, num_whole, num_decimal]
    split_ifs <;> positivity
  · simp only [skinLink]
    split_ifs
    all_goals first
      | (refine settledFlow_downhill ca.skin cb.skin ?_ _ _
         simp only [num_whole, num_decimal]
         positivity)
      | (rw [num_zero]; exact downhill_zero _ _)

/-! ## 한 패스의 열 -/

/-- 다른 부품에서 전도로 들어온 열은 한 패스에 바뀌는 열에 그만큼 더해진다. -/
theorem pass_stores_inflow (e : Exchange ℝ) (hc : e.capacities.IsSound) (hs : 0 < e.skinShare)
    (h1 : e.skinShare ≤ 1) (inflow : Inflow ℝ) (dt : ℝ) (t : Temperatures ℝ)
    (carried : SkinHeat ℝ) :
    e.storedHeat (e.pass inflow dt t carried).1 =
      e.storedHeat (e.pass ⟨0, 0⟩ dt t carried).1 +
        (inflow.inner + inflow.skin) * convergence * dt := by
  have ci := hc.inner.ne'
  have cs := hc.skin.ne'
  have hn := hs.ne'
  simp only [Exchange.storedHeat, Exchange.pass, lt_eq, num_one, decide_eq_true_eq]
  split_ifs with h
  · have hr : 1 - e.skinShare ≠ 0 := (sub_pos.2 h).ne'
    generalize e.skinShare = share at *
    field_simp
    ring
  · have he : e.skinShare = 1 := le_antisymm h1 (not_lt.1 h)
    rw [he]
    field_simp
    ring

/-- 한 부품이 잃은 만큼 다른 부품이 받는 열은 두 부품에 든 열의 합을 바꾸지 않는다. -/
theorem linked_keeps_heat (a b : Exchange ℝ) (ca : a.capacities.IsSound) (cb : b.capacities.IsSound)
    (sa : 0 < a.skinShare ∧ a.skinShare ≤ 1) (sb : 0 < b.skinShare ∧ b.skinShare ≤ 1)
    (inner skin dt : ℝ) (ta tb : Temperatures ℝ) (ra rb : SkinHeat ℝ) :
    a.storedHeat (a.pass ⟨-inner, -skin⟩ dt ta ra).1 + b.storedHeat (b.pass ⟨inner, skin⟩ dt tb rb).1 =
      a.storedHeat (a.pass ⟨0, 0⟩ dt ta ra).1 + b.storedHeat (b.pass ⟨0, 0⟩ dt tb rb).1 := by
  rw [pass_stores_inflow a ca sa.1 sa.2 ⟨-inner, -skin⟩, pass_stores_inflow b cb sb.1 sb.2 ⟨inner, skin⟩]
  ring

/-! ## 온도의 하한 -/

/-- 세 온도가 모두 우주 배경보다 차갑지 않다. -/
def Temperatures.IsAboveSpace (t : Temperatures ℝ) : Prop := 4 ≤ t.inner ∧ 4 ≤ t.skin ∧ 4 ≤ t.shaded

theorem floored_above_space (t : Temperatures ℝ) : t.floored.IsAboveSpace := by
  simp only [Temperatures.IsAboveSpace, Temperatures.floored, greatest_eq,
    DescentModel.spaceTemperature, num_whole]
  exact ⟨le_max_left _ _, le_max_left _ _, le_max_left _ _⟩

theorem pairCount_pos (dt : ℝ) : 0 < pairCount dt := by
  unfold pairCount; split_ifs <;> omega

theorem afterWarped_above_space (e : Exchange ℝ) (before : Option ℝ)
    (inflows : ℕ → Inflow ℝ × Inflow ℝ) (dt : ℝ) (t : Temperatures ℝ) :
    (e.afterWarped before inflows dt t).IsAboveSpace := by
  obtain ⟨n, hn⟩ : ∃ n, pairCount dt = n + 1 := ⟨pairCount dt - 1, by have := pairCount_pos dt; omega⟩
  simp only [Exchange.afterWarped, hn, List.range_succ, List.foldl_append, List.foldl_cons,
    List.foldl_nil]
  exact floored_above_space _

/-! ## 과열 -/

theorem ratio_within (l : HeatLimits ℝ) (hi : 0 < l.inner) (hs : 0 < l.skin) (t : Temperatures ℝ)
    (h1 : t.inner ≤ l.inner) (h2 : t.skin ≤ l.skin) : l.ratio t ≤ 1 := by
  unfold HeatLimits.ratio
  rw [greatest_eq]
  exact max_le ((div_le_one hi).2 h1) ((div_le_one hs).2 h2)

theorem no_explosion_within (l : HeatLimits ℝ) (hi : 0 < l.inner) (hs : 0 < l.skin) (dt : ℝ)
    (t : Temperatures ℝ) (h1 : t.inner ≤ l.inner) (h2 : t.skin ≤ l.skin) :
    (∀ draw, l.explodes dt t draw = false) ∧ l.chance dt t = 0 := by
  have h : (ratioLimit : LoadLimit ℝ).isExceeded (l.ratio t) = false := by
    simp only [LoadLimit.isExceeded, ratioLimit, lt_eq, num_one, Bool.true_and,
      decide_eq_false_iff_not, not_lt]
    exact ratio_within l hi hs t h1 h2
  constructor
  · intro draw; simp [HeatLimits.explodes, LoadLimit.breaks, h]
  · simp only [HeatLimits.chance, LoadLimit.chance, h, Bool.false_eq_true, ite_false, num_zero]

/-! ## 삭마제 -/

theorem ablator_left (a : Ablator ℝ) (hr : 0 ≤ a.lossRate) {dt : ℝ} (hd : 0 ≤ dt) (skin : ℝ)
    (store : Store ℝ) (h0 : 0 ≤ store.amount) (hc : 0 ≤ store.capacity) :
    0 ≤ (a.left dt skin store).amount ∧ (a.left dt skin store).amount ≤ store.amount := by
  have he : 0 ≤ PropulsionModel.ExpNum.exp (a.lossExponent / skin) := (Real.exp_pos _).le
  simp only [Ablator.left, Ablator.burned, least_eq, num_zero]
  split_ifs
  · constructor
    · linarith [min_le_right (a.lossRate * PropulsionModel.ExpNum.exp (a.lossExponent / skin) *
        store.capacity * dt) store.amount]
    · have : 0 ≤ min (a.lossRate * PropulsionModel.ExpNum.exp (a.lossExponent / skin) *
        store.capacity * dt) store.amount := le_min (by positivity) h0
      linarith
  · simpa using h0

/-! ## 라디에이터 -/

theorem taken_nonneg (r : Radiator ℝ) (radiators : ℕ) (dt external : ℝ)
    (parts : List (CooledPart ℝ)) : ∀ heat ∈ r.taken radiators dt external parts, 0 ≤ heat := by
  intro heat h
  simp only [Radiator.taken, List.mem_map] at h
  obtain ⟨p, -, rfl⟩ := h
  split_ifs
  · rw [greatest_eq, num_zero]; exact le_max_left _ _
  · exact num_zero.ge

theorem radiator_keeps_heat (r : Radiator ℝ) (radiators : ℕ) (dt external : ℝ)
    (parts : List (CooledPart ℝ)) :
    r.received radiators dt external parts +
      PropulsionModel.total (r.given radiators dt external parts) = 0 := by
  simp only [Radiator.received, Radiator.given, total_eq]
  generalize r.taken radiators dt external parts = heats
  induction heats with
  | nil => simp
  | cons x rest ih => simp only [List.map_cons, List.sum_cons]; linarith

/-! ## 엔진과 자원 -/

theorem engine_heat_per_capacity (e : EngineHeat ℝ)
    (mach density flowFactor thrustShare vesselFactor : ℝ) {a b : ℝ} (ha : 0 < a) (hb : 0 < b) :
    e.heat mach density flowFactor thrustShare vesselFactor a / a =
      e.heat mach density flowFactor thrustShare vesselFactor b / b := by
  simp only [EngineHeat.heat]
  rw [mul_div_cancel_right₀ _ ha.ne', mul_div_cancel_right₀ _ hb.ne']

theorem mixed_between {capacity temperature added source low high : ℝ} (hc : 0 < capacity)
    (ha : 0 ≤ added) (ht : low ≤ temperature ∧ temperature ≤ high)
    (hs : low ≤ source ∧ source ≤ high) :
    low ≤ mixedTemperature capacity temperature added source ∧
      mixedTemperature capacity temperature added source ≤ high := by
  have pos : 0 < capacity + added := by positivity
  unfold mixedTemperature
  constructor
  · rw [le_div_iff₀ pos]
    nlinarith [mul_le_mul_of_nonneg_right ht.1 hc.le, mul_le_mul_of_nonneg_left hs.1 ha]
  · rw [div_le_iff₀ pos]
    nlinarith [mul_le_mul_of_nonneg_right ht.2 hc.le, mul_le_mul_of_nonneg_left hs.2 ha]

/-- 자원의 값이 뜻이 있는 범위에 있다. -/
def ResourceHeat.IsSound (r : ResourceHeat ℝ) : Prop := 0 ≤ r.density ∧ 0 ≤ r.specificHeat

private theorem carried_nonneg {r : ResourceHeat ℝ} (h : r.IsSound) {amount : ℝ} (ha : 0 ≤ amount) :
    0 ≤ r.capacity amount := mul_nonneg (mul_nonneg ha h.1) h.2

theorem poured_between (r : ResourceHeat ℝ) (hr : r.IsSound) {sharers dt : ℝ} (hn : 0 ≤ sharers)
    (hd : 0 ≤ dt) (giver receiver : Store ℝ) (hg : 0 ≤ giver.amount) (h0 : 0 ≤ receiver.capacity)
    (h1 : receiver.amount ≤ receiver.capacity) {capacity temperature source low high : ℝ}
    (hc : 0 < capacity) (ht : low ≤ temperature ∧ temperature ≤ high)
    (hs : low ≤ source ∧ source ≤ high) :
    low ≤ pouredTemperature r sharers dt giver receiver capacity temperature source ∧
      pouredTemperature r sharers dt giver receiver capacity temperature source ≤ high := by
  have added : 0 ≤ r.capacity (pourAmount sharers dt giver receiver) := by
    refine carried_nonneg hr ?_
    simp only [pourAmount, least_eq, num_whole]
    exact le_min (le_min (by positivity) hg) (sub_nonneg.2 h1)
  exact mixed_between hc added (mixed_between hc added ht hs) hs

theorem fed_between {capacity low high : ℝ} (hc : 0 < capacity) (draws : List (Draw ℝ))
    (h : ∀ d ∈ draws, d.resource.IsSound ∧ 0 ≤ d.amount ∧ low ≤ d.source ∧ d.source ≤ high) :
    ∀ temperature, low ≤ temperature ∧ temperature ≤ high →
      low ≤ fedTemperature capacity temperature draws ∧
        fedTemperature capacity temperature draws ≤ high := by
  unfold fedTemperature
  induction draws with
  | nil => exact fun _ ht => ht
  | cons d rest ih =>
    intro temperature ht
    obtain ⟨sound, amount, between⟩ := h d (by simp)
    exact ih (fun x hx => h x (by simp [hx])) _
      (mixed_between hc (carried_nonneg sound amount) ht between)

end HeatModel
