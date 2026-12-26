module

public import Mathlib.Analysis.LocallyConvex.Separation
public import Mathlib.Analysis.SpecialFunctions.Trigonometric.Arctan
public import WheelModel.TouchdownTheorems

/-! 마찰, 미끄러짐, 넘어짐의 정리. -/

@[expose] public section

namespace WheelModel

open OrbitModel AeroModel PropulsionModel Set

@[simp] private theorem add_side (a b : Planar ℝ) : (a + b).side = a.side + b.side := rfl
@[simp] private theorem add_forward (a b : Planar ℝ) : (a + b).forward = a.forward + b.forward := rfl
@[simp] private theorem sub_side (a b : Planar ℝ) : (a - b).side = a.side - b.side := rfl
@[simp] private theorem sub_forward (a b : Planar ℝ) : (a - b).forward = a.forward - b.forward := rfl
@[simp] private theorem smul_side (c : ℝ) (a : Planar ℝ) : (c • a).side = c * a.side := rfl
@[simp] private theorem smul_forward (c : ℝ) (a : Planar ℝ) : (c • a).forward = c * a.forward := rfl

private theorem cross_eq (a b : Planar ℝ) :
    a.cross b = a.side * b.forward - a.forward * b.side := rfl

private theorem length_eq (a : Planar ℝ) :
    a.length = √(a.side * a.side + a.forward * a.forward) := rfl

private theorem length_smul (c : ℝ) (a : Planar ℝ) : (c • a).length = |c| * a.length := by
  rw [length_eq, length_eq, ← Real.sqrt_sq_eq_abs, ← Real.sqrt_mul (sq_nonneg c)]
  congr 1; simp; ring

/-! ## 마찰의 상한 -/

private theorem hermite_flat_bounds {a b : GripPoint ℝ} {top x : ℝ} (ha : 0 ≤ a.grip)
    (hb : 0 ≤ b.grip) (hat : a.grip ≤ top) (hbt : b.grip ≤ top) (h0 : a.slip ≤ x)
    (h1 : x < b.slip) :
    0 ≤ hermite a.flatKey b.flatKey x ∧ hermite a.flatKey b.flatKey x ≤ top := by
  have e : hermite a.flatKey b.flatKey x =
      (2 * ((x - a.slip) / (b.slip - a.slip)) ^ 3 - 3 * ((x - a.slip) / (b.slip - a.slip)) ^ 2 + 1) *
        a.grip + (3 * ((x - a.slip) / (b.slip - a.slip)) ^ 2 -
          2 * ((x - a.slip) / (b.slip - a.slip)) ^ 3) * b.grip := by
    unfold hermite GripPoint.flatKey
    simp only []
    rw [num_nat 0, num_nat 1, num_nat 2, num_nat 3]
    push_cast
    ring
  rw [e]
  set s := (x - a.slip) / (b.slip - a.slip)
  have hs0 : 0 ≤ s := div_nonneg (by linarith) (by linarith)
  have hs1 : s ≤ 1 := (div_le_one (by linarith)).2 (by linarith)
  have hw : 0 ≤ 3 * s ^ 2 - 2 * s ^ 3 := by
    have : 3 * s ^ 2 - 2 * s ^ 3 = s ^ 2 * (3 - 2 * s) := by ring
    rw [this]; exact mul_nonneg (sq_nonneg s) (by linarith)
  have hw' : 0 ≤ 2 * s ^ 3 - 3 * s ^ 2 + 1 := by
    have : 2 * s ^ 3 - 3 * s ^ 2 + 1 = (1 - s) ^ 2 * (1 + 2 * s) := by ring
    rw [this]; exact mul_nonneg (sq_nonneg _) (by linarith)
  constructor
  · exact add_nonneg (mul_nonneg hw' ha) (mul_nonneg hw hb)
  · have h2 := mul_le_mul_of_nonneg_left hat hw'
    have h3 := mul_le_mul_of_nonneg_left hbt hw
    linarith

/-- 정점의 비율이 가장 큰 곡선에서 마찰의 비율은 0 이상이고 정점의 비율을 넘지 않는다. -/
theorem gripAt_bounds {t : Tire ℝ} (h0 : 0 ≤ t.adherent.grip) (h1 : 0 ≤ t.limit.grip)
    (ha : t.adherent.grip ≤ t.peak.grip) (hl : t.limit.grip ≤ t.peak.grip) (slip : ℝ) :
    0 ≤ t.gripAt slip ∧ t.gripAt slip ≤ t.peak.grip := by
  have hp := h0.trans ha
  unfold Tire.gripAt
  simp only [lt_eq, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]
  split_ifs with h2 h3 h4
  · exact hermite_flat_bounds h0 hp ha le_rfl h2.le h3
  · exact hermite_flat_bounds hp h1 le_rfl hl (not_lt.1 h3) h4
  · exact ⟨h1, hl⟩
  · exact ⟨h0, ha⟩

/-- 마찰은 정점의 비율 × 곡선에 곱한 배수 × 하중을 넘지 않는다. -/
theorem tire_force_le (t : Tire ℝ) {factor load : ℝ} (h0 : 0 ≤ t.adherent.grip)
    (h1 : 0 ≤ t.limit.grip) (ha : t.adherent.grip ≤ t.peak.grip) (hl : t.limit.grip ≤ t.peak.grip)
    (hf : 0 ≤ factor) (hload : 0 ≤ load) (slip : Planar ℝ) :
    ((t.scaled factor).force load slip).length ≤ t.peak.grip * factor * load := by
  obtain ⟨g0, g1⟩ := gripAt_bounds (t := t.scaled factor) (mul_nonneg h0 hf) (mul_nonneg h1 hf)
    (mul_le_mul_of_nonneg_right ha hf) (mul_le_mul_of_nonneg_right hl hf) slip.length
  unfold Tire.force
  simp only [lt_eq, decide_eq_true_eq]
  split_ifs with hsmall
  · rw [length_eq, num_nat 0]
    simpa using mul_nonneg (mul_nonneg (h0.trans ha) hf) hload
  · have hpos : 0 < slip.length := by
      refine lt_of_lt_of_le ?_ (not_lt.1 hsmall)
      rw [num_decimal]; norm_num
    rw [length_smul, length_smul, num_nat 1, Nat.cast_one, abs_of_pos (one_div_pos.2 hpos),
      one_div_mul_cancel hpos.ne', mul_one]
    show |-(load * _)| ≤ _
    rw [abs_neg, abs_of_nonneg (mul_nonneg hload g0), mul_comm]
    exact mul_le_mul_of_nonneg_right g1 hload

/-! ## 경사에서 멈춰 있는 조건 -/

theorem total_eq (values : List ℝ) : total values = values.sum := by
  unfold total; rw [num_nat 0, Nat.cast_zero]; rfl

/-- 접점들이 버티는 힘의 합이 끄는 힘 이상일 때, 그리고 그때만 멈춰 있다. -/
theorem canHold_iff {contacts : List (GroundContact ℝ)} (hc : ∀ c ∈ contacts, 0 ≤ c.hold)
    {pull : ℝ} (hp : 0 ≤ pull) : CanHold contacts pull ↔ pull ≤ totalHold contacts := by
  unfold totalHold
  rw [total_eq]
  constructor
  · rintro ⟨forces, hall, rfl⟩
    clear hp
    induction hall with
    | nil => simp
    | cons h _ ih =>
      simp only [List.sum_cons, List.map_cons]
      exact add_le_add ((le_abs_self _).trans h) (ih fun c hc' => hc c (List.mem_cons_of_mem _ hc'))
  · intro hle
    set S := (contacts.map GroundContact.hold).sum with hS
    have hr0 : 0 ≤ pull / S := div_nonneg hp (hp.trans hle)
    have hr1 : pull / S ≤ 1 := div_le_one_of_le₀ hle (hp.trans hle)
    refine ⟨contacts.map fun c => pull / S * c.hold, ?_, ?_⟩
    · rw [List.forall₂_map_left_iff, List.forall₂_same]
      intro c hc'
      rw [abs_of_nonneg (mul_nonneg hr0 (hc c hc'))]
      exact mul_le_of_le_one_left (hc c hc') hr1
    · rw [List.sum_map_mul_left]
      rcases eq_or_ne S 0 with h0 | h0
      · rw [← hS, h0, mul_zero]; linarith
      · exact div_mul_cancel₀ pull h0

/-- 모든 접점의 비율이 경사의 탄젠트 이상이고 하중의 합이 무게의 지면에 수직인 성분 이상이면 경사에서 멈춰 있다. -/
theorem holds_on_slope {contacts : List (GroundContact ℝ)} {mass gravity slope grip : ℝ}
    (hw : 0 ≤ mass * gravity) (h0 : 0 ≤ slope) (h1 : slope < Real.pi / 2)
    (hl : ∀ c ∈ contacts, 0 ≤ c.load) (hg : ∀ c ∈ contacts, grip ≤ c.grip)
    (hload : mass * gravity * Real.cos slope ≤ (contacts.map GroundContact.load).sum)
    (ht : Real.tan slope ≤ grip) : CanHold contacts (slopePull mass gravity slope) := by
  have hcos : 0 < Real.cos slope := Real.cos_pos_of_mem_Ioo ⟨by linarith [Real.pi_pos], h1⟩
  have hsin : 0 ≤ Real.sin slope := Real.sin_nonneg_of_nonneg_of_le_pi h0 (by linarith [Real.pi_pos])
  have hgrip : 0 ≤ grip := by
    refine le_trans ?_ ht; rw [Real.tan_eq_sin_div_cos]; exact div_nonneg hsin hcos.le
  have hpull : slopePull mass gravity slope = mass * gravity * Real.sin slope := rfl
  rw [canHold_iff (fun c hc => mul_nonneg (hgrip.trans (hg c hc)) (hl c hc))
    (by rw [hpull]; exact mul_nonneg hw hsin), hpull]
  unfold totalHold
  rw [total_eq]
  have hsum : grip * (contacts.map GroundContact.load).sum ≤
      (contacts.map GroundContact.hold).sum := by
    rw [← List.sum_map_mul_left]
    exact List.sum_le_sum fun c hc => mul_le_mul_of_nonneg_right (hg c hc) (hl c hc)
  have hs : Real.sin slope ≤ grip * Real.cos slope := by
    rwa [Real.tan_eq_sin_div_cos, div_le_iff₀ hcos] at ht
  calc mass * gravity * Real.sin slope ≤ mass * gravity * (grip * Real.cos slope) :=
        mul_le_mul_of_nonneg_left hs hw
    _ = grip * (mass * gravity * Real.cos slope) := by ring
    _ ≤ grip * (contacts.map GroundContact.load).sum := mul_le_mul_of_nonneg_left hload hgrip
    _ ≤ _ := hsum

/-! ## 넘어지지 않는 조건 -/

private theorem edge_mem (feet : List (Planar ℝ)) {i : ℕ} (hi : i < feet.length) :
    (feet[i], feet[(i + 1) % feet.length]'(Nat.mod_lt _ (by omega))) ∈
      feet.zip (feet.rotate 1) := by
  rw [List.mem_iff_getElem]
  refine ⟨i, by simpa using hi, ?_⟩
  rw [List.getElem_zip, List.getElem_rotate]

private theorem inside_iff (edge : Planar ℝ × Planar ℝ) (p : Planar ℝ) :
    ¬insideDistance edge p < 0 ↔ 0 ≤ (edge.2 - edge.1).cross (p - edge.1) := by
  unfold insideDistance
  rw [not_lt]
  have hnn : 0 ≤ (edge.2 - edge.1).length := Real.sqrt_nonneg _
  rcases hnn.lt_or_eq with h | h
  · constructor
    · intro h1; by_contra h2
      exact absurd (div_neg_of_neg_of_pos (not_le.1 h2) h) (not_lt.2 h1)
    · intro h1; exact div_nonneg h1 h.le
  · have h0 : (edge.2 - edge.1).side * (edge.2 - edge.1).side +
        (edge.2 - edge.1).forward * (edge.2 - edge.1).forward = 0 := by
      have := h.symm; rw [length_eq, Real.sqrt_eq_zero (add_nonneg (mul_self_nonneg _) (mul_self_nonneg _))] at this
      exact this
    have hx : (edge.2 - edge.1).side = 0 := by
      nlinarith [mul_self_nonneg (edge.2 - edge.1).side, mul_self_nonneg (edge.2 - edge.1).forward]
    have hy : (edge.2 - edge.1).forward = 0 := by
      nlinarith [mul_self_nonneg (edge.2 - edge.1).side, mul_self_nonneg (edge.2 - edge.1).forward]
    rw [← h, cross_eq, hx, hy]; simp

theorem isSteady_iff {s : Stance ℝ} (hn : 3 ≤ s.feet.length) : s.isSteady = true ↔
    ∀ edge ∈ s.edges, 0 ≤ (edge.2 - edge.1).cross (s.footprint - edge.1) := by
  unfold Stance.isSteady
  rw [decide_eq_true hn, Bool.true_and, List.all_eq_true]
  refine forall₂_congr fun edge _ => ?_
  rw [lt_eq, num_nat 0, Nat.cast_zero, Bool.not_eq_true', decide_eq_false_iff_not, inside_iff]

private noncomputable def blendFeet {n : ℕ} (p : Fin n → ℝ × ℝ) (w : Fin n → ℝ) : ℝ × ℝ :=
  ∑ i, w i • p i

private theorem blendFeet_linear {n : ℕ} (p : Fin n → ℝ × ℝ) : IsLinearMap ℝ (blendFeet p) where
  map_add x y := by simp [blendFeet, add_smul, Finset.sum_add_distrib]
  map_smul c x := by simp [blendFeet, mul_smul, Finset.smul_sum]

/-- 0 이상이고 합이 1인 무게. -/
private def weights (n : ℕ) : Set (Fin n → ℝ) := {w | (∀ i, 0 ≤ w i) ∧ ∑ i, w i = 1}

private theorem weights_convex (n : ℕ) : Convex ℝ (weights n) := by
  intro x hx y hy a b ha hb hab
  refine ⟨fun i => add_nonneg (mul_nonneg ha (hx.1 i)) (mul_nonneg hb (hy.1 i)), ?_⟩
  simp only [Pi.add_apply, Pi.smul_apply, smul_eq_mul, Finset.sum_add_distrib, ← Finset.mul_sum,
    hx.2, hy.2, mul_one, hab]

private theorem weights_compact (n : ℕ) : IsCompact (weights n) := by
  refine (isCompact_univ_pi fun _ : Fin n => isCompact_Icc (a := (0 : ℝ)) (b := 1)).of_isClosed_subset
    ?_ fun w hw i _ => ⟨hw.1 i, ?_⟩
  · have h1 : IsClosed {w : Fin n → ℝ | ∀ i, 0 ≤ w i} := by
      simp only [ofPred_forall]
      exact isClosed_iInter fun i => isClosed_le continuous_const (continuous_apply i)
    exact h1.inter (isClosed_eq (by fun_prop) continuous_const)
  · rw [← hw.2]
    exact Finset.single_le_sum (f := w) (fun j _ => hw.1 j) (Finset.mem_univ i)

private theorem around {n k : ℕ} (hn : 3 ≤ n) (hkn : k < n) :
    ((k + n - 1) % n + 1) % n = k ∧ (k + 1) % n ≠ k ∧ (k + 1) % n ≠ (k + n - 1) % n := by
  refine ⟨?_, ?_, ?_⟩
  · rw [Nat.mod_add_mod, show k + n - 1 + 1 = k + n by omega, Nat.add_mod_right,
      Nat.mod_eq_of_lt hkn]
  · intro h
    rcases Nat.lt_or_ge (k + 1) n with h1 | h1
    · rw [Nat.mod_eq_of_lt h1] at h; omega
    · rw [show k + 1 = n by omega, Nat.mod_self] at h; omega
  · intro h
    rcases Nat.lt_or_ge (k + 1) n with h1 | h1
    · rw [Nat.mod_eq_of_lt h1] at h
      rcases Nat.eq_zero_or_pos k with h2 | h2
      · rw [h2, Nat.mod_eq_of_lt (by omega)] at h; omega
      · rw [show k + n - 1 = k - 1 + n by omega, Nat.add_mod_right,
          Nat.mod_eq_of_lt (by omega)] at h; omega
    · rw [show k + 1 = n by omega, Nat.mod_self, show k + n - 1 = k - 1 + n by omega,
        Nat.add_mod_right, Nat.mod_eq_of_lt (by omega)] at h; omega

/-- 볼록한 받침의 모든 변 안쪽에 있는 자리는 꼭짓점을 0 이상의 무게로 평균한 것이다. -/
private theorem weights_of_inside {feet : List (Planar ℝ)} (hc : IsConvexSupport feet)
    {q : Planar ℝ} (hq : ∀ edge ∈ feet.zip (feet.rotate 1), 0 ≤ (edge.2 - edge.1).cross (q - edge.1)) :
    ∃ w : Fin feet.length → ℝ, (∀ i, 0 ≤ w i) ∧ ∑ i, w i = 1 ∧
      ∑ i, w i * feet[i].side = q.side ∧ ∑ i, w i * feet[i].forward = q.forward := by
  obtain ⟨hn, hnodup, hturn⟩ := hc
  set p : Fin feet.length → ℝ × ℝ := fun i => (feet[i].side, feet[i].forward) with hp
  by_contra hno
  have hout : (q.side, q.forward) ∉ blendFeet p '' weights feet.length := by
    rintro ⟨w, ⟨hw0, hw1⟩, hw⟩
    refine hno ⟨w, hw0, hw1, ?_, ?_⟩
    · have := congrArg Prod.fst hw; simpa [blendFeet, hp, Prod.fst_sum] using this
    · have := congrArg Prod.snd hw; simpa [blendFeet, hp, Prod.snd_sum] using this
  have hconvex := (weights_convex feet.length).is_linear_image (blendFeet_linear p)
  have hcont : Continuous (blendFeet p) := by unfold blendFeet; fun_prop
  have hclosed := ((weights_compact feet.length).image hcont).isClosed
  obtain ⟨f, u, hin, hfq⟩ := geometric_hahn_banach_closed_point hconvex hclosed hout
  have hf : ∀ x y, f (x, y) = x * f (1, 0) + y * f (0, 1) := by
    intro x y
    have : ((x, y) : ℝ × ℝ) = x • (1, 0) + y • (0, 1) := by simp
    rw [this, map_add, map_smul, map_smul]; simp
  set α := f (1, 0)
  set β := f (0, 1)
  have hvertex : ∀ i, f (p i) < f (q.side, q.forward) := by
    intro i
    refine (hin _ ⟨Pi.single i 1, ⟨fun j => ?_, by simp⟩, ?_⟩).trans hfq
    · by_cases hj : j = i <;> simp [hj]
    · simp [blendFeet, Pi.single_apply]
  have : Nonempty (Fin feet.length) := ⟨⟨0, by omega⟩⟩
  obtain ⟨k, hk⟩ := Finite.exists_max fun i => f (p i)
  have hkn := k.2
  have hj : (k.1 + feet.length - 1) % feet.length < feet.length := Nat.mod_lt _ (by omega)
  have hl : (k.1 + 1) % feet.length < feet.length := Nat.mod_lt _ (by omega)
  obtain ⟨hjk, hlk, hlj⟩ := around hn hkn
  have ein := edge_mem feet hj
  have eout := edge_mem feet hkn
  have hin' : (feet[(k.1 + feet.length - 1) % feet.length], feet[k.1]) ∈ feet.zip (feet.rotate 1) := by
    convert ein using 3; exact hjk.symm
  have h1 := hq _ hin'
  have h2 := hq _ eout
  have h3 := hturn _ hin' feet[(k.1 + 1) % feet.length] (List.getElem_mem hl)
    (fun h => hlj ((hnodup.getElem_inj_iff).1 h)) (fun h => hlk ((hnodup.getElem_inj_iff).1 h))
  have h4 := hk ⟨(k.1 + feet.length - 1) % feet.length, hj⟩
  have h5 := hk ⟨(k.1 + 1) % feet.length, hl⟩
  have h6 := hvertex k
  simp only [hp, hf, Fin.getElem_fin] at h4 h5 h6
  simp only [cross_eq, sub_side, sub_forward] at h1 h2 h3
  generalize feet[(k.1 + feet.length - 1) % feet.length] = a at *
  generalize feet[(k.1 + 1) % feet.length] = c at *
  generalize feet[k.1] = b at *
  have key : ((b.side - a.side) * (c.forward - b.forward) -
        (b.forward - a.forward) * (c.side - b.side)) *
        ((q.side - b.side) * α + (q.forward - b.forward) * β) +
      ((c.side - b.side) * (q.forward - b.forward) - (c.forward - b.forward) * (q.side - b.side)) *
        ((b.side - a.side) * α + (b.forward - a.forward) * β) -
      ((b.side - a.side) * (q.forward - b.forward) - (b.forward - a.forward) * (q.side - b.side)) *
        ((c.side - b.side) * α + (c.forward - b.forward) * β) = 0 := by ring
  have t1 : 0 < ((b.side - a.side) * (c.forward - b.forward) -
        (b.forward - a.forward) * (c.side - b.side)) *
        ((q.side - b.side) * α + (q.forward - b.forward) * β) :=
    mul_pos (by linarith) (by linarith)
  have t2 := mul_nonneg h2
    (by linarith : 0 ≤ (b.side - a.side) * α + (b.forward - a.forward) * β)
  have t3 := mul_nonneg (by linarith : 0 ≤ (b.side - a.side) * (q.forward - b.forward) -
      (b.forward - a.forward) * (q.side - b.side))
    (by linarith : 0 ≤ -((c.side - b.side) * α + (c.forward - b.forward) * β))
  linarith

/-- 받침이 볼록하면, 지면의 힘으로 균형을 이룰 수 있을 때, 그리고 그때만 어느 변의 바깥으로도 넘어지지 않는다. -/
theorem isBalanced_iff {s : Stance ℝ} (hc : IsConvexSupport s.feet) {weight : ℝ} (hw : 0 < weight) :
    s.IsBalanced weight ↔ s.isSteady = true := by
  rw [isSteady_iff hc.1]
  have hfs : s.footprint.side = s.center.side + s.height * s.tilt.side := rfl
  have hff : s.footprint.forward = s.center.forward + s.height * s.tilt.forward := rfl
  constructor
  · rintro ⟨push, drag, h0, hsum, hds, hdf, hts, htf, -⟩ edge hedge
    have hs : ∑ i, push i * s.feet[i].side = weight * s.footprint.side := by
      rw [Finset.sum_add_distrib, ← Finset.mul_sum, hds] at hts
      simp only [mul_sub, Finset.sum_sub_distrib, ← Finset.sum_mul, hsum] at hts
      rw [hfs]; linarith
    have hf : ∑ i, push i * s.feet[i].forward = weight * s.footprint.forward := by
      rw [Finset.sum_add_distrib, ← Finset.mul_sum, hdf] at htf
      simp only [mul_sub, Finset.sum_sub_distrib, ← Finset.sum_mul, hsum] at htf
      rw [hff]; linarith
    have hinner : ∀ i : Fin s.feet.length, 0 ≤ (edge.2 - edge.1).cross (s.feet[i] - edge.1) := by
      intro i
      by_cases h1 : s.feet[i] = edge.1
      · rw [h1, cross_eq]; simp
      by_cases h2 : s.feet[i] = edge.2
      · rw [h2, cross_eq]; exact le_of_eq (by ring)
      · exact (hc.2.2 edge hedge _ (List.getElem_mem _) h1 h2).le
    have htotal : 0 ≤ ∑ i, push i * (edge.2 - edge.1).cross (s.feet[i] - edge.1) :=
      Finset.sum_nonneg fun i _ => mul_nonneg (h0 i) (hinner i)
    have hsplit : ∑ i, push i * (edge.2 - edge.1).cross (s.feet[i] - edge.1) =
        weight * (edge.2 - edge.1).cross (s.footprint - edge.1) := by
      have : ∀ i : Fin s.feet.length, push i * (edge.2 - edge.1).cross (s.feet[i] - edge.1) =
          (edge.2 - edge.1).side * (push i * s.feet[i].forward) -
            (edge.2 - edge.1).forward * (push i * s.feet[i].side) -
            push i * (edge.2 - edge.1).cross edge.1 := by
        intro i; simp only [cross_eq, sub_side, sub_forward]; ring
      simp only [this, Finset.sum_sub_distrib, ← Finset.mul_sum, ← Finset.sum_mul, hs, hf, hsum]
      simp only [cross_eq, sub_side, sub_forward]; ring
    rw [hsplit] at htotal
    exact nonneg_of_mul_nonneg_right htotal hw
  · intro hq
    obtain ⟨w, hw0, hw1, hws, hwf⟩ := weights_of_inside hc hq
    refine ⟨fun i => weight * w i, fun i => (-(weight * w i)) • s.tilt,
      fun i => mul_nonneg hw.le (hw0 i), ?_, ?_, ?_, ?_, ?_, ?_⟩
    · rw [← Finset.mul_sum, hw1, mul_one]
    · simp only [smul_side]
      rw [← Finset.sum_mul, Finset.sum_neg_distrib, ← Finset.mul_sum, hw1]; ring
    · simp only [smul_forward]
      rw [← Finset.sum_mul, Finset.sum_neg_distrib, ← Finset.mul_sum, hw1]; ring
    · have : ∀ i : Fin s.feet.length, weight * w i * (s.feet[i].side - s.center.side) +
          s.height * ((-(weight * w i)) • s.tilt).side = weight * (w i * s.feet[i].side) -
            w i * (weight * s.footprint.side) := by
        intro i; rw [smul_side, hfs]; ring
      simp only [this, Finset.sum_sub_distrib, ← Finset.mul_sum, ← Finset.sum_mul, hws, hw1]; ring
    · have : ∀ i : Fin s.feet.length, weight * w i * (s.feet[i].forward - s.center.forward) +
          s.height * ((-(weight * w i)) • s.tilt).forward = weight * (w i * s.feet[i].forward) -
            w i * (weight * s.footprint.forward) := by
        intro i; rw [smul_forward, hff]; ring
      simp only [this, Finset.sum_sub_distrib, ← Finset.mul_sum, ← Finset.sum_mul, hwf, hw1]; ring
    · have : ∀ i : Fin s.feet.length, (s.feet[i] - s.center).cross ((-(weight * w i)) • s.tilt) =
          -weight * (s.tilt.forward * (w i * s.feet[i].side) -
            s.tilt.side * (w i * s.feet[i].forward) - w i * s.center.cross s.tilt) := by
        intro i; simp only [cross_eq, sub_side, sub_forward, smul_side, smul_forward]; ring
      simp only [this, ← Finset.mul_sum, Finset.sum_sub_distrib, ← Finset.sum_mul, hws, hwf, hw1]
      rw [hfs, hff, cross_eq]; ring

/-! ## 걸려 넘어지지 않는 속력 -/

theorem tripLimit_eq (gravity height distance : ℝ) : tripLimit gravity height distance =
    2 * gravity * (√(distance ^ 2 + height ^ 2) - height) := by
  unfold tripLimit
  rw [num_nat 2, Nat.cast_ofNat, pow_two, pow_two]; rfl

/-- 옆으로 가던 기체가 변에 걸려 돌아도, 속력의 제곱이 그 변까지의 거리나 더 짧은 거리로 구한 한계보다 작으면 질량 중심이
변 위를 넘어가지 않는다. -/
theorem trip_does_not_topple {mass gravity inertia distance height speed duration nearest : ℝ}
    {angle rate : ℝ → ℝ}
    (h : IsTripping mass gravity inertia distance height speed duration angle rate)
    (hm : 0 < mass) (hg : 0 ≤ gravity) (hh : 0 < height) (hn : 0 ≤ nearest)
    (hd : 0 < distance) (hnd : nearest ≤ distance)
    (hI : mass * (distance ^ 2 + height ^ 2) ≤ inertia)
    (hv : speed ^ 2 < tripLimit gravity height nearest) : ∀ t ∈ Icc 0 duration, angle t < 0 := by
  intro t ht
  by_contra hover
  rw [not_lt] at hover
  set r := √(distance ^ 2 + height ^ 2) with hr
  have hr2 : r ^ 2 = distance ^ 2 + height ^ 2 := Real.sq_sqrt (by positivity)
  have hr0 : 0 < r := Real.sqrt_pos.2 (by positivity)
  have hI0 : 0 < inertia := lt_of_lt_of_le (by positivity) hI
  have hangle : ContinuousOn angle (Icc 0 duration) := fun u hu =>
    (h.angle_deriv u hu).continuousWithinAt
  have hrate : ContinuousOn rate (Icc 0 duration) := fun u hu =>
    (h.rate_deriv u hu).continuousWithinAt
  have hstart : angle 0 ≤ 0 := by
    rw [h.angle_start, neg_nonpos]; exact Real.arctan_nonneg.2 (by positivity)
  obtain ⟨s, hs, hs0⟩ := intermediate_value_Icc ht.1
    (hangle.mono (Icc_subset_Icc_right ht.2)) (show (0 : ℝ) ∈ Icc (angle 0) (angle t) from ⟨hstart, hover⟩)
  have hsd : s ≤ duration := hs.2.trans ht.2
  have hE := le_of_right_deriv_nonpos
    (f := fun u => inertia / 2 * rate u ^ 2 + mass * gravity * r * Real.cos (angle u)) hs.1
    (((hrate.mono (Icc_subset_Icc_right hsd)).pow 2 |>.const_smul (inertia / 2)).add
      ((Real.continuous_cos.comp_continuousOn (hangle.mono (Icc_subset_Icc_right hsd))).const_smul
        (mass * gravity * r)))
    (fun u hu => by
      have hu' : u ∈ Icc 0 duration := ⟨hu.1, hu.2.le.trans hsd⟩
      have hmem : Icc 0 duration ∈ nhdsWithin u (Ici u) :=
        Icc_mem_nhdsGE_of_mem ⟨hu.1, hu.2.trans_le hsd⟩
      exact ((((h.rate_deriv u hu').mono_of_mem_nhdsWithin hmem).pow 2).const_mul (inertia / 2)).add
        ((((h.angle_deriv u hu').mono_of_mem_nhdsWithin hmem).cos).const_mul (mass * gravity * r)))
    (fun u _ => by
      apply le_of_eq
      field_simp
      ring)
  have hcos : r * Real.cos (angle 0) = height := by
    rw [h.angle_start, Real.cos_neg, Real.cos_arctan]
    have : √(1 + (distance / height) ^ 2) = r / height := by
      rw [hr, ← Real.sqrt_sq hh.le, ← Real.sqrt_div (by positivity), Real.sqrt_sq hh.le]
      congr 1; field_simp; ring
    rw [this]; field_simp
  simp only [hs0, Real.cos_zero, h.rate_start] at hE
  have hkin : inertia / 2 * (mass * height * speed / inertia) ^ 2 ≤ mass / 2 * speed ^ 2 := by
    have h1 : mass * height ^ 2 ≤ inertia := by nlinarith [sq_nonneg distance]
    have h2 : inertia / 2 * (mass * height * speed / inertia) ^ 2 =
        mass / 2 * speed ^ 2 * (mass * height ^ 2 / inertia) := by field_simp
    rw [h2]
    exact mul_le_of_le_one_right (by positivity) ((div_le_one hI0).2 h1)
  have hnear : √(nearest ^ 2 + height ^ 2) ≤ r :=
    Real.sqrt_le_sqrt (by nlinarith)
  rw [tripLimit_eq] at hv
  have h3 : 0 ≤ inertia / 2 * rate s ^ 2 := by positivity
  have h4 : mass * (gravity * (r - height)) ≤ mass * (speed ^ 2 / 2) := by
    have : mass * gravity * r * Real.cos (angle 0) = mass * gravity * height := by
      rw [mul_assoc, hcos]
    linarith
  have h5 := le_of_mul_le_mul_left h4 hm
  have h6 := mul_le_mul_of_nonneg_left hnear hg
  linarith

end WheelModel
