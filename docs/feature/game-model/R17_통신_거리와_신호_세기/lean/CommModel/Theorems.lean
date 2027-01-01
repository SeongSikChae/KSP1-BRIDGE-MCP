module

public import Mathlib.Tactic
public import CommModel.Network

/-! 다른 증명이 가져다 쓰는 정리. 요구사항 ID 이름의 정리는 `CommRequirements`에 있다. -/

@[expose] public section

namespace CommModel

open OrbitModel AeroModel PropulsionModel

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
private theorem total_eq (values : List ℝ) : total values = values.sum := by
  induction values with
  | nil => exact num_zero
  | cons value rest ih => exact congrArg (value + ·) ih

/-! ## 세기 -/

private theorem remaining_bounds {range distance : ℝ} (near : 0 ≤ distance)
    (inRange : distance < range) : 0 < 1 - distance / range ∧ 1 - distance / range ≤ 1 := by
  have positive : 0 < range := lt_of_le_of_lt near inRange
  refine ⟨?_, sub_le_self _ (div_nonneg near positive.le)⟩
  rwa [sub_pos, div_lt_one positive]

private theorem cubic_lt_cubic {x y : ℝ} (low : 0 ≤ x) (less : x < y) (high : y ≤ 1) :
    3 * x ^ 2 - 2 * x ^ 3 < 3 * y ^ 2 - 2 * y ^ 3 := by
  have positive : 0 < (y - x) * (3 * (x + y) - 2 * (x ^ 2 + x * y + y ^ 2)) := by
    apply mul_pos (sub_pos.2 less)
    nlinarith [mul_nonneg low (sub_nonneg.2 (less.le.trans high)),
      mul_nonneg (low.trans less.le) (sub_nonneg.2 high), mul_nonneg low (sub_nonneg.2 high)]
  nlinarith

private theorem strength_of_inRange {powerA powerB distance : ℝ} (near : 0 ≤ distance)
    (inRange : distance < maximumRange powerA powerB) :
    strength powerA powerB distance =
      3 * (1 - distance / maximumRange powerA powerB) ^ 2 -
        2 * (1 - distance / maximumRange powerA powerB) ^ 3 := by
  obtain ⟨low, high⟩ := remaining_bounds near inRange
  unfold strength strengthKeys
  simp only [lt_eq, decide_eq_true_eq, num_zero, num_one]
  rw [ite_eq_left inRange]
  generalize 1 - distance / maximumRange powerA powerB = x at *
  have two : @OfNat.ofNat ℝ 2 (wholeLiteral 2) = (2 : ℝ) := num_ofNat 2
  have three : @OfNat.ofNat ℝ 3 (wholeLiteral 3) = (3 : ℝ) := num_ofNat 3
  unfold evaluate evaluateAfter evaluateAfter hermite
  simp only [lt_eq, decide_eq_true_eq, num_one, two, three]
  rw [ite_eq_right (not_lt.2 low.le)]
  split
  · ring
  · have full : x = 1 := by linarith
    subst full; norm_num

private theorem strength_of_outOfRange {powerA powerB distance : ℝ}
    (outOfRange : ¬distance < maximumRange powerA powerB) :
    strength powerA powerB distance = 0 := by
  unfold strength
  simp only [lt_eq, decide_eq_true_eq, num_zero]
  exact ite_eq_right outOfRange

/-- 세기는 거리가 최대 거리보다 짧을 때만 0보다 크다. -/
theorem strength_pos_iff (powerA powerB distance : ℝ) (near : 0 ≤ distance) :
    0 < strength powerA powerB distance ↔ distance < maximumRange powerA powerB := by
  by_cases inRange : distance < maximumRange powerA powerB
  · obtain ⟨low, high⟩ := remaining_bounds near inRange
    have rises := cubic_lt_cubic le_rfl low high
    rw [strength_of_inRange near inRange]
    norm_num at rises
    exact iff_of_true (by linarith) inRange
  · rw [strength_of_outOfRange inRange]
    exact iff_of_false (lt_irrefl _) inRange

/-- 최대 거리 안에서는 거리가 멀수록 세기가 작다. -/
theorem strength_lt_of_lt (powerA powerB near far : ℝ) (atLeast : 0 ≤ near) (farther : near < far)
    (inRange : far < maximumRange powerA powerB) :
    strength powerA powerB far < strength powerA powerB near := by
  have positive : 0 < maximumRange powerA powerB :=
    lt_of_le_of_lt (atLeast.trans farther.le) inRange
  rw [strength_of_inRange (atLeast.trans farther.le) inRange,
    strength_of_inRange atLeast (farther.trans inRange)]
  exact cubic_lt_cubic (remaining_bounds (atLeast.trans farther.le) inRange).1.le
    (sub_lt_sub_left (div_lt_div_of_pos_right farther positive) 1)
    (remaining_bounds atLeast (farther.trans inRange)).2

private theorem strength_unit (powerA powerB distance : ℝ) (near : 0 ≤ distance) :
    0 ≤ strength powerA powerB distance ∧ strength powerA powerB distance ≤ 1 := by
  by_cases inRange : distance < maximumRange powerA powerB
  · obtain ⟨low, high⟩ := remaining_bounds near inRange
    have rises := cubic_lt_cubic le_rfl low high
    rw [strength_of_inRange near inRange]
    generalize 1 - distance / maximumRange powerA powerB = x at *
    norm_num at rises
    exact ⟨by linarith, by nlinarith [mul_nonneg (sq_nonneg (1 - x)) low.le]⟩
  · rw [strength_of_outOfRange inRange]
    exact ⟨le_rfl, zero_le_one⟩

/-! ## 안테나 합치기 -/

private theorem strongest_bounds : ∀ antennas : List (Antenna ℝ), (∀ a ∈ antennas, 0 < a.power) →
    0 ≤ strongest antennas ∧ strongest antennas ≤ powerSum antennas
  | [], _ => by simp [strongest, powerSum, total_eq, num_zero]
  | first :: rest, positive => by
    have tail := strongest_bounds rest fun a member => positive a (List.mem_cons_of_mem _ member)
    have head := positive first List.mem_cons_self
    have most : strongest (first :: rest) = max first.power (strongest rest) := greatest_eq _ _
    have sum : powerSum (first :: rest) = first.power + powerSum rest := by
      simp [powerSum, total_eq]
    rw [most, sum]
    exact ⟨le_max_of_le_left head.le, max_le (by linarith) (by linarith)⟩

private theorem weighted_bounds : ∀ antennas : List (Antenna ℝ),
    (∀ a ∈ antennas, 0 < a.power ∧ 0 ≤ a.exponent ∧ a.exponent ≤ 1) →
    0 ≤ (antennas.map fun a => a.power * a.exponent).sum ∧
      (antennas.map fun a => a.power * a.exponent).sum ≤ powerSum antennas
  | [], _ => by simp [powerSum, total_eq]
  | first :: rest, sound => by
    have tail := weighted_bounds rest fun a member => sound a (List.mem_cons_of_mem _ member)
    have head := sound first List.mem_cons_self
    have sum : powerSum (first :: rest) = first.power + powerSum rest := by
      simp [powerSum, total_eq]
    rw [sum, List.map_cons, List.sum_cons]
    exact ⟨add_nonneg (mul_nonneg head.1.le head.2.1) tail.1,
      add_le_add (mul_le_of_le_one_right head.1.le head.2.2) tail.2⟩

/-- 안테나들을 합친 출력은 가장 센 안테나의 출력 이상이고 출력의 합 이하다. -/
theorem combinedPower_bounds (antennas : List (Antenna ℝ))
    (sound : ∀ a ∈ antennas, 0 < a.power ∧ 0 ≤ a.exponent ∧ a.exponent ≤ 1) :
    strongest antennas ≤ combinedPower antennas ∧ combinedPower antennas ≤ powerSum antennas := by
  have most := strongest_bounds antennas fun a member => (sound a member).1
  have weighted := weighted_bounds antennas sound
  unfold combinedPower
  simp only [lt_eq, decide_eq_true_eq, num_zero, total_eq]
  generalize strongest antennas = m at *
  generalize powerSum antennas = S at *
  generalize (antennas.map fun a => a.power * a.exponent).sum = W at *
  split
  · rename_i positive
    have total_positive : 0 < S := lt_of_lt_of_le positive most.2
    have ratio : 1 ≤ S / m := by rw [le_div_iff₀ positive, one_mul]; exact most.2
    have low : 0 ≤ W / S := div_nonneg weighted.1 total_positive.le
    have high : W / S ≤ 1 := by rw [div_le_one total_positive]; exact weighted.2
    change m ≤ m * (S / m) ^ (W / S) ∧ m * (S / m) ^ (W / S) ≤ S
    refine ⟨le_mul_of_one_le_right positive.le (Real.one_le_rpow ratio low), ?_⟩
    have below := Real.rpow_le_rpow_of_exponent_le ratio high
    rw [Real.rpow_one] at below
    calc m * (S / m) ^ (W / S) ≤ m * (S / m) := mul_le_mul_of_nonneg_left below positive.le
      _ = S := by field_simp
  · rename_i empty
    exact ⟨not_lt.1 empty, most.1.trans most.2⟩

/-! ## 경로의 세기 -/

private theorem plasmaShare_unit (plasma : ℝ) (toOther velocity : V3 ℝ) :
    0 ≤ plasmaShare plasma toOther velocity ∧ plasmaShare plasma toOther velocity ≤ 1 := by
  unfold plasmaShare
  simp only [lt_eq, least_eq, num_zero, num_one, num_decimal, decide_eq_true_eq]
  split
  · exact ⟨le_rfl, zero_le_one⟩
  · rename_i enough
    refine ⟨le_min zero_le_one (div_nonneg ?_ (by positivity)), min_le_left _ _⟩
    exact sub_nonneg.2 (not_lt.1 enough)

private theorem share_unit (a b : Node ℝ) : 0 ≤ a.share b ∧ a.share b ≤ 1 := by
  unfold Node.share
  split
  · exact plasmaShare_unit _ _ _
  · rw [num_zero]; exact ⟨le_rfl, zero_le_one⟩

private theorem strengthBetween_unit (bodies : List (Blocker ℝ)) (a b : Node ℝ)
    (powerA powerB : ℝ) :
    0 ≤ strengthBetween bodies a b powerA powerB ∧
      strengthBetween bodies a b powerA powerB ≤ 1 := by
  unfold strengthBetween
  split
  · rw [num_zero]; exact ⟨le_rfl, zero_le_one⟩
  · have base := strength_unit powerA powerB (b.position - a.position).norm (Real.sqrt_nonneg _)
    have own := share_unit a b
    have other := share_unit b a
    have both : 0 ≤ a.share b * b.share a ∧ a.share b * b.share a ≤ 1 :=
      ⟨mul_nonneg own.1 other.1, (mul_le_of_le_one_right own.1 other.2).trans own.2⟩
    exact ⟨mul_nonneg base.1 both.1, (mul_le_of_le_one_right base.1 both.2).trans base.2⟩

private theorem relayLinks_unit (bodies : List (Blocker ℝ)) :
    ∀ (a : Node ℝ) (route : List (Node ℝ)),
    ∀ link ∈ relayLinks bodies a route, 0 ≤ link ∧ link ≤ 1
  | _, [] => by simp [relayLinks]
  | a, b :: rest => by
    intro link member
    rcases List.mem_cons.1 member with rfl | member
    · exact strengthBetween_unit _ _ _ _ _
    · exact relayLinks_unit bodies b rest link member

private theorem routeLinks_unit (bodies : List (Blocker ℝ)) (seeker : Node ℝ)
    (route : List (Node ℝ)) : ∀ link ∈ routeLinks bodies seeker route, 0 ≤ link ∧ link ≤ 1 := by
  cases route with
  | nil => simp [routeLinks]
  | cons next rest =>
    intro link member
    rcases List.mem_cons.1 member with rfl | member
    · unfold seekerLink relayLink
      dsimp only
      split
      · exact strengthBetween_unit _ _ _ _ _
      · split <;> exact strengthBetween_unit _ _ _ _ _
    · exact relayLinks_unit bodies next rest link member

private theorem product_le_factor : ∀ links : List ℝ, (∀ link ∈ links, 0 ≤ link ∧ link ≤ 1) →
    0 ≤ links.foldr (· * ·) 1 ∧ links.foldr (· * ·) 1 ≤ 1 ∧
      ∀ link ∈ links, links.foldr (· * ·) 1 ≤ link
  | [], _ => by simp
  | first :: rest, unit => by
    have head := unit first List.mem_cons_self
    have tail := product_le_factor rest fun link member => unit link (List.mem_cons_of_mem _ member)
    rw [List.foldr_cons]
    refine ⟨mul_nonneg head.1 tail.1, (mul_le_of_le_one_right head.1 tail.2.1).trans head.2,
      fun link member => ?_⟩
    rcases List.mem_cons.1 member with rfl | member
    · exact mul_le_of_le_one_right head.1 tail.2.1
    · exact (mul_le_of_le_one_left tail.1 head.2).trans (tail.2.2 link member)

/-- 경로의 세기는 그 경로의 어느 링크의 세기보다도 크지 않다. -/
theorem routeStrength_le_link (bodies : List (Blocker ℝ)) (seeker : Node ℝ)
    (route : List (Node ℝ)) :
    ∀ link ∈ routeLinks bodies seeker route, routeStrength bodies seeker route ≤ link := by
  intro link member
  unfold routeStrength
  rw [num_one]
  exact (product_le_factor _ (routeLinks_unit bodies seeker route)).2.2 link member

/-! ## 가림 -/

private theorem vec_ext {a b : V3 ℝ} (hx : a.x = b.x) (hy : a.y = b.y) (hz : a.z = b.z) :
    a = b := by
  cases a; cases b; simp_all

private theorem dot_self_nonneg (v : V3 ℝ) : 0 ≤ v.dot v :=
  add_nonneg (add_nonneg (mul_self_nonneg v.x) (mul_self_nonneg v.y)) (mul_self_nonneg v.z)

/-- `s`에서 `d`까지의 선분 위, 비율 `t`인 곳. -/
private noncomputable def along (s d : V3 ℝ) (t : ℝ) : V3 ℝ := s + t • (d - s)

private theorem along_reverse (s d : V3 ℝ) (t : ℝ) : along d s t = along s d (1 - t) :=
  vec_ext
    (show d.x + t * (s.x - d.x) = s.x + (1 - t) * (d.x - s.x) by ring)
    (show d.y + t * (s.y - d.y) = s.y + (1 - t) * (d.y - s.y) by ring)
    (show d.z + t * (s.z - d.z) = s.z + (1 - t) * (d.z - s.z) by ring)

private theorem along_center (center a b : V3 ℝ) (t : ℝ) :
    a + t • (b - a) - center = along (a - center) (b - center) t :=
  vec_ext
    (show a.x + t * (b.x - a.x) - center.x =
      a.x - center.x + t * (b.x - center.x - (a.x - center.x)) by ring)
    (show a.y + t * (b.y - a.y) - center.y =
      a.y - center.y + t * (b.y - center.y - (a.y - center.y)) by ring)
    (show a.z + t * (b.z - a.z) - center.z =
      a.z - center.z + t * (b.z - center.z - (a.z - center.z)) by ring)

/-- 가까운 끝 `s`가 반지름 `r`인 구의 밖이나 표면에 있을 때의 게임의 가림 조건. 구의 중심은 원점이고 `d`는 먼 끝이다. -/
private def Hides (r : ℝ) (s d : V3 ℝ) : Prop :=
  s.dot s - r * r < -((d - s).dot s) ∧
    s.dot s - r * r < -((d - s).dot s) * -((d - s).dot s) / (d - s).dot (d - s)

private theorem quadratic_negative_iff {margin inward reach : ℝ} (outside : 0 ≤ margin)
    (farther : 2 * inward ≤ reach) (length : 0 ≤ reach) :
    (margin < inward ∧ margin < inward * inward / reach) ↔
      ∃ t : ℝ, 0 ≤ t ∧ t ≤ 1 ∧ margin - 2 * t * inward + t ^ 2 * reach < 0 := by
  constructor
  · rintro ⟨first, second⟩
    have toward : 0 < inward := lt_of_le_of_lt outside first
    have positive : 0 < reach := by linarith
    refine ⟨inward / reach, by positivity, by rw [div_le_one positive]; linarith, ?_⟩
    have lowest : margin - 2 * (inward / reach) * inward + (inward / reach) ^ 2 * reach =
        margin - inward * inward / reach := by
      field_simp; ring
    rw [lowest]; exact sub_neg.2 second
  · rintro ⟨t, low, _, negative⟩
    have curve := mul_nonneg (sq_nonneg t) length
    have toward : 0 < inward := by nlinarith
    have positive : 0 < reach := by linarith
    have second : margin < inward * inward / reach := by
      rw [lt_div_iff₀ positive]
      nlinarith [sq_nonneg (t * reach - inward)]
    refine ⟨second.trans_le ?_, second⟩
    rw [div_le_iff₀ positive]
    exact mul_le_mul_of_nonneg_left (by linarith) toward.le

private theorem hides_iff_segment (r : ℝ) (s d : V3 ℝ) (outside : r * r ≤ s.dot s)
    (farther : s.dot s ≤ d.dot d) :
    Hides r s d ↔ ∃ t : ℝ, 0 ≤ t ∧ t ≤ 1 ∧ (along s d t).dot (along s d t) < r * r := by
  have point : ∀ t : ℝ, (along s d t).dot (along s d t) - r * r =
      (s.dot s - r * r) - 2 * t * -((d - s).dot s) + t ^ 2 * (d - s).dot (d - s) := fun t => by
    change (s.x + t * (d.x - s.x)) * (s.x + t * (d.x - s.x)) +
        (s.y + t * (d.y - s.y)) * (s.y + t * (d.y - s.y)) +
        (s.z + t * (d.z - s.z)) * (s.z + t * (d.z - s.z)) - r * r =
      s.x * s.x + s.y * s.y + s.z * s.z - r * r -
        2 * t * -((d.x - s.x) * s.x + (d.y - s.y) * s.y + (d.z - s.z) * s.z) +
        t ^ 2 * ((d.x - s.x) * (d.x - s.x) + (d.y - s.y) * (d.y - s.y) +
          (d.z - s.z) * (d.z - s.z))
    ring
  have split_far : d.dot d - s.dot s = (d - s).dot (d - s) - 2 * -((d - s).dot s) := by
    change d.x * d.x + d.y * d.y + d.z * d.z - (s.x * s.x + s.y * s.y + s.z * s.z) =
      (d.x - s.x) * (d.x - s.x) + (d.y - s.y) * (d.y - s.y) + (d.z - s.z) * (d.z - s.z) -
        2 * -((d.x - s.x) * s.x + (d.y - s.y) * s.y + (d.z - s.z) * s.z)
    ring
  unfold Hides
  rw [quadratic_negative_iff (sub_nonneg.2 outside) (by linarith) (dot_self_nonneg _)]
  refine exists_congr fun t => and_congr_right fun _ => and_congr_right fun _ => ?_
  rw [← point, sub_neg]

private theorem blocks_iff_hides (ball : Blocker ℝ) (a b : V3 ℝ)
    (outsideA : ball.radius * ball.radius ≤ (a - ball.center).dot (a - ball.center))
    (outsideB : ball.radius * ball.radius ≤ (b - ball.center).dot (b - ball.center)) :
    ball.blocks a b = true ↔
      if (b - ball.center).dot (b - ball.center) < (a - ball.center).dot (a - ball.center) then
        Hides ball.radius (b - ball.center) (a - ball.center)
      else Hides ball.radius (a - ball.center) (b - ball.center) := by
  unfold Blocker.blocks Hides
  simp only [lt_eq, num_zero, decide_eq_true_eq]
  by_cases nearer :
      (b - ball.center).dot (b - ball.center) < (a - ball.center).dot (a - ball.center)
  · simp [nearer, not_lt.2 outsideB]
  · simp [nearer, not_lt.2 outsideA]

/-- 두 곳이 가리는 구의 밖이나 표면에 있으면, 구가 신호를 가리는 것은 두 곳을 이은 선분이 구의 안을 지나는 것과 같다. -/
theorem blocks_iff_segment (ball : Blocker ℝ) (a b : V3 ℝ) (radius : 0 ≤ ball.radius)
    (outsideA : ball.radius ≤ (a - ball.center).norm)
    (outsideB : ball.radius ≤ (b - ball.center).norm) :
    ball.blocks a b = true ↔
      ∃ t : ℝ, 0 ≤ t ∧ t ≤ 1 ∧ (a + t • (b - a) - ball.center).norm < ball.radius := by
  have outside : ∀ v : V3 ℝ, ball.radius ≤ v.norm → ball.radius * ball.radius ≤ v.dot v :=
    fun v far => by
      rw [← sq]
      exact (Real.le_sqrt radius (dot_self_nonneg v)).1 far
  have inside : ∀ v : V3 ℝ, v.norm < ball.radius ↔ v.dot v < ball.radius * ball.radius :=
    fun v => by
      rw [← sq]
      exact Real.sqrt_lt (dot_self_nonneg v) radius
  have squareA := outside _ outsideA
  have squareB := outside _ outsideB
  simp only [inside, along_center ball.center]
  rw [blocks_iff_hides ball a b squareA squareB]
  split
  · rename_i nearer
    rw [hides_iff_segment _ _ _ squareB nearer.le]
    constructor <;>
    · rintro ⟨t, low, high, within⟩
      refine ⟨1 - t, by linarith, by linarith, ?_⟩
      simpa only [along_reverse (a - ball.center), sub_sub_cancel] using within
  · rename_i nearer
    exact hides_iff_segment _ _ _ squareA (not_lt.1 nearer)

end CommModel
