module

public import Mathlib.Tactic
public import Mathlib.Analysis.SpecialFunctions.Complex.Arg
public import ResourceModel.Theorems
public import PowerModel.Battery
public import PowerModel.Shadow

/-! 다른 증명이 가져다 쓰는 정리. 요구사항 ID 이름의 정리는 `PowerRequirements`에 있다. -/

@[expose] public section

namespace PowerModel

open OrbitModel AeroModel ResourceModel PropulsionModel

/-! ## `ℝ`에서 본 연산 -/

private theorem num_zero : @OfNat.ofNat ℝ 0 (wholeLiteral 0) = (0 : ℝ) := Nat.cast_zero
private theorem lt_eq (a b : ℝ) : OrderedNum.lt a b = decide (a < b) := by
  rw [Bool.eq_iff_iff]; simp [OrderedNum.lt]

/-! ## 그림자 시간 -/

private theorem dark_iff (bodyRadius : ℝ) (place sunward : V3 ℝ) :
    isBehind bodyRadius ((-1 : ℝ) • place) sunward = true ↔
      0 < -place.dot sunward ∧
        place.dot place - (place.dot sunward) ^ 2 < bodyRadius ^ 2 := by
  have h1 : ((-1 : ℝ) • place).dot sunward = -place.dot sunward := by
    change -1 * place.x * sunward.x + -1 * place.y * sunward.y + -1 * place.z * sunward.z =
      -(place.x * sunward.x + place.y * sunward.y + place.z * sunward.z)
    ring
  have h2 : ((-1 : ℝ) • place).dot ((-1 : ℝ) • place) = place.dot place := by
    change -1 * place.x * (-1 * place.x) + -1 * place.y * (-1 * place.y) +
      -1 * place.z * (-1 * place.z) = place.x * place.x + place.y * place.y + place.z * place.z
    ring
  unfold isBehind
  simp only [lt_eq, h1, h2, num_zero, Bool.and_eq_true, decide_eq_true_eq]
  rw [show -place.dot sunward * -place.dot sunward = (place.dot sunward) ^ 2 by ring,
    show bodyRadius * bodyRadius = bodyRadius ^ 2 by ring]

private theorem dot_ring (a b : ℝ) (e f s : V3 ℝ) :
    (a • e + b • f).dot s = a * e.dot s + b * f.dot s := by
  change (a * e.x + b * f.x) * s.x + (a * e.y + b * f.y) * s.y + (a * e.z + b * f.z) * s.z =
    a * (e.x * s.x + e.y * s.y + e.z * s.z) + b * (f.x * s.x + f.y * s.y + f.z * s.z)
  ring

private theorem dot_self_ring (a b : ℝ) (e f : V3 ℝ) :
    (a • e + b • f).dot (a • e + b • f) =
      a ^ 2 * e.dot e + b ^ 2 * f.dot f + 2 * (a * b) * e.dot f := by
  change (a * e.x + b * f.x) * (a * e.x + b * f.x) + (a * e.y + b * f.y) * (a * e.y + b * f.y) +
      (a * e.z + b * f.z) * (a * e.z + b * f.z) =
    a ^ 2 * (e.x * e.x + e.y * e.y + e.z * e.z) + b ^ 2 * (f.x * f.x + f.y * f.y + f.z * f.z) +
      2 * (a * b) * (e.x * f.x + e.y * f.y + e.z * f.z)
  ring

/-- 세 벡터의 그람 행렬식. -/
private theorem gram (e f s : V3 ℝ) :
    (s.dot (e.cross f)) ^ 2 =
      s.dot s * (e.dot e * f.dot f - (e.dot f) ^ 2) - (e.dot s) ^ 2 * f.dot f -
        (f.dot s) ^ 2 * e.dot e + 2 * (e.dot f * e.dot s * f.dot s) := by
  simp only [V3.dot, V3.cross]
  change (s.x * (e.y * f.z - e.z * f.y) + s.y * (e.z * f.x - e.x * f.z) +
    s.z * (e.x * f.y - e.y * f.x)) ^ 2 = _
  ring

/-- 한 바퀴 안의 각 `y`의 코사인이 `half`의 것보다 큰 것은 `y`가 `-half`와 `half` 사이인 것이다. -/
private theorem cos_window (half y : ℝ) (h0 : 0 ≤ half) (h1 : half ≤ Real.pi) (ly : -half ≤ y)
    (uy : y < 2 * Real.pi - half) : Real.cos half < Real.cos y ↔ -half < y ∧ y < half := by
  constructor
  · intro h
    refine ⟨lt_of_le_of_ne ly fun e => ?_, ?_⟩
    · rw [← e, Real.cos_neg] at h; exact lt_irrefl _ h
    · by_contra c
      rw [not_lt] at c
      refine absurd h (not_lt.2 ?_)
      rcases le_total y Real.pi with p | p
      · exact Real.cos_le_cos_of_nonneg_of_le_pi h0 p c
      · rw [← Real.cos_two_pi_sub y]
        exact Real.cos_le_cos_of_nonneg_of_le_pi h0 (by linarith) (by linarith)
  · rintro ⟨a, b⟩
    rw [← Real.cos_abs y]
    exact Real.cos_lt_cos_of_nonneg_of_le_pi (abs_nonneg y) h1 (abs_lt.2 ⟨a, b⟩)

/-- 원 궤도의 기체는 들어간 시각부터 한 바퀴 동안 꼭 `shadowTime`만큼 이어서 그림자에 있다. -/
theorem dark_window (o : Ring) (bodyRadius : ℝ) (sunward : V3 ℝ) (ho : o.IsSound)
    (hb : 0 < bodyRadius) (hr : bodyRadius < o.radius) (hs : sunward.dot sunward = 1) :
    ∃ enter, ∀ t, enter ≤ t → t < enter + o.period →
      (o.IsDark bodyRadius sunward t ↔
        enter < t ∧ t < enter + shadowTime bodyRadius o.radius o.period (o.sunRise sunward)) := by
  obtain ⟨hT, he, hf, hef⟩ := ho
  have hpi := Real.pi_pos
  have hR : 0 < o.radius := hb.trans hr
  set p := o.start.dot sunward with hp
  set q := o.side.dot sunward with hq
  have hg : p ^ 2 + q ^ 2 = 1 - o.sunRise sunward ^ 2 := by
    have g := gram o.start o.side sunward
    rw [he, hf, hef, hs] at g
    unfold Ring.sunRise
    rw [g]; ring
  set edge := √(o.radius ^ 2 - bodyRadius ^ 2) with hedge
  have he0 : 0 < edge := Real.sqrt_pos.2 (by nlinarith)
  have hes : edge ^ 2 = o.radius ^ 2 - bodyRadius ^ 2 := Real.sq_sqrt (by nlinarith)
  set z : ℂ := ⟨-p, -q⟩ with hz
  have hn : ‖z‖ = √(1 - o.sunRise sunward ^ 2) := by
    rw [← hg, Complex.norm_eq_sqrt_sq_add_sq]; simp [hz]
  have hc : -p = ‖z‖ * Real.cos z.arg := by rw [Complex.norm_mul_cos_arg]
  have hsn : -q = ‖z‖ * Real.sin z.arg := by rw [Complex.norm_mul_sin_arg]
  set w := 2 * Real.pi / o.period with hw
  have hw0 : 0 < w := by positivity
  have dark : ∀ t, o.IsDark bodyRadius sunward t ↔
      edge < o.radius * ‖z‖ * Real.cos (w * t - z.arg) := by
    intro t
    have a : -(o.place t).dot sunward = o.radius * ‖z‖ * Real.cos (w * t - z.arg) := by
      unfold Ring.place
      rw [dot_ring, Real.cos_sub]
      linear_combination o.radius * Real.cos (w * t) * hc + o.radius * Real.sin (w * t) * hsn
    have b : (o.place t).dot (o.place t) = o.radius ^ 2 := by
      unfold Ring.place
      rw [dot_self_ring, he, hf, hef]
      linear_combination o.radius ^ 2 * Real.sin_sq_add_cos_sq (w * t)
    unfold Ring.IsDark
    rw [dark_iff, b, ← neg_sq ((o.place t).dot sunward), a]
    set m := o.radius * ‖z‖ * Real.cos (w * t - z.arg)
    constructor
    · rintro ⟨h1, h2⟩
      exact lt_of_pow_lt_pow_left₀ 2 h1.le (by rw [hes]; linarith)
    · intro h
      have h1 := he0.trans h
      exact ⟨h1, by nlinarith⟩
  by_cases hreach : o.radius * ‖z‖ ≤ edge
  · refine ⟨0, fun t _ _ => ?_⟩
    have st : shadowTime bodyRadius o.radius o.period (o.sunRise sunward) = 0 := by
      simp only [shadowTime, ← hn, ← hedge]; exact ite_eq_left hreach
    rw [dark, st]
    constructor
    · intro h
      have hm : o.radius * ‖z‖ * Real.cos (w * t - z.arg) ≤ o.radius * ‖z‖ :=
        mul_le_of_le_one_right (by positivity) (Real.cos_le_one _)
      linarith
    · rintro ⟨h1, h2⟩; linarith
  · rw [not_le] at hreach
    have hrp : 0 < o.radius * ‖z‖ := he0.trans hreach
    set half := Real.arccos (edge / (o.radius * ‖z‖)) with hhalf
    have st : shadowTime bodyRadius o.radius o.period (o.sunRise sunward) =
        o.period / Real.pi * half := by
      simp only [shadowTime, ← hn, ← hedge]; exact ite_eq_right (not_le.2 hreach)
    have hcos : Real.cos half = edge / (o.radius * ‖z‖) :=
      Real.cos_arccos (by linarith [div_pos he0 hrp]) ((div_le_one hrp).2 hreach.le)
    have h0 : 0 ≤ half := Real.arccos_nonneg _
    have h1 : half ≤ Real.pi := Real.arccos_le_pi _
    have hwt : w * o.period = 2 * Real.pi := by rw [hw]; field_simp
    refine ⟨(z.arg - half) / w, fun t h2 h3 => ?_⟩
    have l2 : z.arg - half ≤ w * t := by rwa [div_le_iff₀' hw0] at h2
    have l3 : w * t < z.arg - half + 2 * Real.pi := by
      have := mul_lt_mul_of_pos_left h3 hw0
      rwa [mul_add, mul_div_cancel₀ _ hw0.ne', hwt] at this
    have hst : w * (o.period / Real.pi * half) = 2 * half := by rw [hw]; field_simp
    rw [dark, st, ← div_lt_iff₀' hrp, ← hcos,
      cos_window half _ h0 h1 (by linarith) (by linarith), div_lt_iff₀' hw0]
    have e2 : t < (z.arg - half) / w + o.period / Real.pi * half ↔ w * t < z.arg + half := by
      rw [← mul_lt_mul_iff_right₀ hw0, mul_add, mul_div_cancel₀ _ hw0.ne', hst]
      constructor <;> intro h <;> linarith
    rw [e2]
    constructor <;> rintro ⟨a, b⟩ <;> constructor <;> linarith

/-- 그림자 시간은 태양이 궤도면에 있을 때 가장 길다. -/
theorem shadow_longest (bodyRadius ringRadius period sunRise : ℝ) (hp : 0 < period)
    (hb : 0 < bodyRadius) (hr : bodyRadius < ringRadius) :
    shadowTime bodyRadius ringRadius period sunRise ≤
      shadowTime bodyRadius ringRadius period 0 := by
  have hR : 0 < ringRadius := hb.trans hr
  have hpi := Real.pi_pos
  have le1 : √(1 - sunRise ^ 2) ≤ 1 := Real.sqrt_le_one.2 (by nlinarith [sq_nonneg sunRise])
  have e0 : √(1 - (0 : ℝ) ^ 2) = 1 := by norm_num
  have hle : ringRadius * √(1 - sunRise ^ 2) ≤ ringRadius := mul_le_of_le_one_right hR.le le1
  have edge0 : 0 ≤ √(ringRadius ^ 2 - bodyRadius ^ 2) := Real.sqrt_nonneg _
  simp only [shadowTime, e0, mul_one]
  split_ifs with h1 h2 h2
  · exact le_rfl
  · exact mul_nonneg (by positivity) (Real.arccos_nonneg _)
  · exact absurd (hle.trans h2) h1
  · rw [not_le] at h1
    exact mul_le_mul_of_nonneg_left
      (Real.arccos_le_arccos (div_le_div_of_nonneg_left edge0 (edge0.trans_lt h1) hle))
      (by positivity)

/-! ## 배터리 -/

/-- 배터리에 든 양은 0과 용량 사이다. -/
def IsWithin (tanks : List (Tank ℝ)) : Prop := ∀ t ∈ tanks, 0 ≤ t.amount ∧ t.amount ≤ t.capacity

private theorem emptied_twice (t : Tank ℝ) : emptied (emptied t) = t := by
  simp [emptied]

private theorem uses_emptied (s : Supply) (t : Tank ℝ) : s.uses (emptied t) = s.uses t := rfl

private theorem IsWithin.stocked {tanks : List (Tank ℝ)} (h : IsWithin tanks) : IsStocked tanks :=
  fun t ht => (h t ht).1

private theorem IsWithin.emptied {tanks : List (Tank ℝ)} (h : IsWithin tanks) :
    IsWithin (tanks.map emptied) := by
  intro t ht
  obtain ⟨u, hu, rfl⟩ := List.mem_map.1 ht
  have := h u hu
  exact ⟨by simpa [PowerModel.emptied] using this.2, by simpa [PowerModel.emptied] using this.1⟩

private theorem sum_eq (values : List ℝ) : total values = values.sum := by
  induction values with
  | nil => exact num_zero
  | cons a rest ih => rw [List.sum_cons, ← ih]; rfl

/-- 쓸 수 있는 배터리의 용량의 합. -/
def room (s : Supply) (tanks : List (Tank ℝ)) : ℝ := ((tanks.filter s.uses).map (·.capacity)).sum

private theorem vacant_eq (s : Supply) (tanks : List (Tank ℝ)) :
    vacant s tanks = room s tanks - s.stored tanks := by
  unfold vacant room Supply.stored
  rw [sum_eq, sum_eq]
  induction tanks with
  | nil => simp
  | cons t rest ih =>
    rw [List.map_cons, List.filter_cons, List.filter_cons, uses_emptied]
    split_ifs
    · simp only [List.map_cons, List.sum_cons, ih, emptied]; ring
    · exact ih

private theorem stored_nonneg (s : Supply) (tanks : List (Tank ℝ)) (h : IsStocked tanks) :
    0 ≤ s.stored tanks := by
  unfold Supply.stored
  rw [sum_eq]
  refine List.sum_nonneg fun x hx => ?_
  obtain ⟨t, ht, rfl⟩ := List.mem_map.1 hx
  exact h t (List.mem_of_mem_filter ht)

private theorem draw_within (s : Supply) (q : ℝ) (hq : 0 ≤ q) (tanks : List (Tank ℝ))
    (h : IsWithin tanks) : IsWithin (s.draw q tanks) := by
  intro t ht
  obtain ⟨u, hu, rfl⟩ := List.mem_map.1 ht
  have b := draw_between s q hq tanks h.stocked u hu
  have c : (s.drawTank q tanks u).capacity = u.capacity := by
    unfold Supply.drawTank; split_ifs <;> rfl
  exact ⟨b.1, b.2.trans ((h u hu).2.trans_eq c.symm)⟩

private theorem room_draw (s : Supply) (q : ℝ) (tanks : List (Tank ℝ)) :
    room s (s.draw q tanks) = room s tanks := by
  unfold room Supply.draw
  have u : ∀ t, s.uses (s.drawTank q tanks t) = s.uses t := fun t => by
    unfold Supply.drawTank; split_ifs <;> rfl
  have c : ∀ t, (s.drawTank q tanks t).capacity = t.capacity := fun t => by
    unfold Supply.drawTank; split_ifs <;> rfl
  rw [List.filter_map, List.map_map]
  simp only [Function.comp_def, u, c]

private theorem room_emptied (s : Supply) (tanks : List (Tank ℝ)) :
    room s (tanks.map emptied) = room s tanks := by
  unfold room
  rw [List.filter_map, List.map_map]; rfl

private theorem room_fill (s : Supply) (made : ℝ) (tanks : List (Tank ℝ)) :
    room s (fill s made tanks) = room s tanks := by
  unfold fill
  rw [room_emptied, room_draw, room_emptied]

theorem fill_within (s : Supply) (made : ℝ) (hm : 0 ≤ made) (tanks : List (Tank ℝ))
    (h : IsWithin tanks) : IsWithin (fill s made tanks) :=
  (draw_within s made hm _ h.emptied).emptied

/-- 배터리에 늘어난 양은 만든 양과 빈 자리 가운데 작은 쪽이다. -/
theorem stored_fill (s : Supply) (made : ℝ) (hm : 0 ≤ made) (tanks : List (Tank ℝ))
    (h : IsWithin tanks) :
    s.stored (fill s made tanks) - s.stored tanks = min made (vacant s tanks) := by
  have a := stored_draw s made hm _ h.emptied.stocked
  have b := vacant_eq s (fill s made tanks)
  have c := vacant_eq s tanks
  have r := room_fill s made tanks
  have d : vacant s (fill s made tanks) = s.stored (s.draw made (tanks.map emptied)) := by
    unfold vacant fill
    rw [List.map_map]
    congr 1
    exact (List.map_congr_left fun t _ => emptied_twice t).trans (List.map_id _)
  have v : s.stored (tanks.map emptied) = vacant s tanks := rfl
  rw [d, a, v, r] at b
  rcases le_total made (vacant s tanks) with l | l
  · rw [min_eq_left l]; rw [max_eq_right (by linarith)] at b; linarith
  · rw [min_eq_right l]; rw [max_eq_left (by linarith)] at b; linarith

/-- 배터리마다 채운 뒤 든 양은 처음 양 이상이고 용량 이하다. -/
theorem fill_between (s : Supply) (made : ℝ) (hm : 0 ≤ made) (tanks : List (Tank ℝ))
    (h : IsWithin tanks) :
    List.Forall₂ (fun before after => before.amount ≤ after.amount ∧ after.amount ≤ before.capacity)
      tanks (fill s made tanks) := by
  unfold fill Supply.draw
  rw [List.map_map, List.map_map, List.forall₂_map_right_iff, List.forall₂_same]
  intro t ht
  have b := draw_between s made hm _ h.emptied.stocked (emptied t) (List.mem_map_of_mem ht)
  have c : (s.drawTank made (tanks.map emptied) (emptied t)).capacity = t.capacity := by
    unfold Supply.drawTank; split_ifs <;> rfl
  simp only [Function.comp, emptied] at b c ⊢
  rw [c]
  constructor <;> linarith [b.1, b.2]

/-- 차례로 한 요구가 저마다 요구한 만큼 받는 것은 요구의 합이 든 양 이하인 것과 같다. -/
theorem met_iff (s : Supply) (requests : List (Exchange ℝ)) (hr : ∀ r ∈ requests, 0 ≤ r.amount)
    (tanks : List (Tank ℝ)) (h : IsStocked tanks) :
    IsMet s requests tanks ↔ (requests.map (·.amount)).sum ≤ s.stored tanks := by
  induction requests generalizing tanks with
  | nil => simpa [IsMet] using stored_nonneg s tanks h
  | cons r rest ih =>
    have r0 := hr r List.mem_cons_self
    have rest0 : ∀ x ∈ rest, 0 ≤ x.amount := fun x hx => hr x (List.mem_cons_of_mem _ hx)
    have sum0 : 0 ≤ (rest.map (·.amount)).sum := List.sum_nonneg fun y hy => by
      obtain ⟨x, hx, rfl⟩ := List.mem_map.1 hy; exact rest0 x hx
    have same : ∀ t : List (Tank ℝ), (r.supply s).stored t = s.stored t := fun _ => rfl
    rw [IsMet, ih rest0 _ (draw_stocked _ r.amount r0 tanks h), received_least _ r.amount r0 tanks h,
      ← same, ← same, stored_draw _ r.amount r0 tanks h, List.map_cons, List.sum_cons]
    rw [same]
    constructor
    · rintro ⟨a, b⟩
      have a' := min_eq_left_iff.1 a
      rw [max_eq_right (by linarith)] at b
      linarith
    · intro a
      have : r.amount ≤ s.stored tanks := by linarith
      exact ⟨min_eq_left this, by rw [max_eq_right (by linarith)]; linarith⟩

/-- 프레임마다 같은 장치들이 저마다의 차례로 `rates`만큼 쓰면, 내내 요구한 만큼 받는 것은 처음에 든 양이 소비의 합 × 프레임들의
길이의 합 이상인 것과 같다. `frames`는 프레임의 길이와 그 프레임에 장치들이 도는 차례다. -/
theorem shadow_met_iff (s : Supply) (rates : List (Exchange ℝ)) (hr : ∀ r ∈ rates, 0 ≤ r.amount)
    (frames : List (ℝ × List (Exchange ℝ))) (hf : ∀ f ∈ frames, 0 ≤ f.1 ∧ f.2.Perm rates)
    (tanks : List (Tank ℝ)) (h : IsStocked tanks) :
    IsMet s (frames.flatMap fun f => f.2.map (·.over f.1)) tanks ↔
      (rates.map (·.amount)).sum * (frames.map (·.1)).sum ≤ s.stored tanks := by
  have e : ((frames.flatMap fun f => f.2.map (·.over f.1)).map (·.amount)).sum =
      (rates.map (·.amount)).sum * (frames.map (·.1)).sum := by
    clear h
    induction frames with
    | nil => simp
    | cons f rest ih =>
      have o : (f.2.map (·.over f.1)).map (·.amount) = f.2.map (·.amount * f.1) := by
        rw [List.map_map]; rfl
      rw [List.flatMap_cons, List.map_append, List.sum_append,
        ih fun x hx => hf x (List.mem_cons_of_mem _ hx), o, List.sum_map_mul_right,
        ((hf f List.mem_cons_self).2.map _).sum_eq, List.map_cons, List.sum_cons]
      ring
  rw [met_iff s _ ?_ tanks h, e]
  intro x hx
  obtain ⟨f, hm, hx⟩ := List.mem_flatMap.1 hx
  obtain ⟨r, hr', rfl⟩ := List.mem_map.1 hx
  exact mul_nonneg (hr r ((hf f hm).2.mem_iff.1 hr')) (hf f hm).1

/-- 든 양이나 빈 자리 안에서 장치 하나가 만들거나 쓰면, 든 양과 빈 자리는 꼭 그만큼 바뀐다. -/
private theorem change_exact (s : Supply) (e : Exchange ℝ) (tanks : List (Tank ℝ))
    (h : IsWithin tanks) (used : -e.amount ≤ s.stored tanks) (made : e.amount ≤ vacant s tanks) :
    IsWithin (change s tanks e) ∧ s.stored (change s tanks e) = s.stored tanks + e.amount ∧
      vacant s (change s tanks e) = vacant s tanks - e.amount := by
  have same : ∀ t : List (Tank ℝ), s.stored t = (e.supply s).stored t := fun _ => rfl
  have same' : ∀ t : List (Tank ℝ), vacant s t = vacant (e.supply s) t := fun _ => rfl
  rw [same] at used
  rw [same'] at made
  simp only [same, same']
  unfold change
  rw [lt_eq, num_zero]
  generalize e.supply s = own at used made ⊢
  by_cases hx : e.amount < 0
  · simp only [hx, decide_true, ite_true]
    have st : own.stored (own.draw (-e.amount) tanks) = own.stored tanks + e.amount := by
      rw [stored_draw own _ (by linarith) tanks h.stocked, max_eq_right (by linarith)]; ring
    refine ⟨draw_within own _ (by linarith) tanks h, st, ?_⟩
    rw [vacant_eq, vacant_eq, room_draw, st]; ring
  · rw [not_lt] at hx
    simp only [not_lt.2 hx, decide_false, Bool.false_eq_true, ite_false]
    have st : own.stored (fill own e.amount tanks) = own.stored tanks + e.amount := by
      have := stored_fill own e.amount hx tanks h
      rw [min_eq_left made] at this; linarith
    refine ⟨fill_within own e.amount hx tanks h, st, ?_⟩
    rw [vacant_eq, vacant_eq, room_fill, st]; ring

/-- 쓴 양의 합이 든 양 이하이고 만든 양의 합이 빈 자리 이하이면, 남는 양은 처음 양에 모두 더한 것이다. -/
theorem stored_changes (s : Supply) (exchanges : List (Exchange ℝ)) (tanks : List (Tank ℝ))
    (h : IsWithin tanks) (used : (exchanges.map fun e => max (-e.amount) 0).sum ≤ s.stored tanks)
    (made : (exchanges.map fun e => max e.amount 0).sum ≤ vacant s tanks) :
    s.stored (changeEach s exchanges tanks) = s.stored tanks + (exchanges.map (·.amount)).sum := by
  induction exchanges generalizing tanks with
  | nil => simp [changeEach]
  | cons e rest ih =>
    have u0 : 0 ≤ (rest.map fun e => max (-e.amount) 0).sum :=
      List.sum_nonneg fun y hy => by
        obtain ⟨_, _, rfl⟩ := List.mem_map.1 hy; exact le_max_right _ _
    have m0 : 0 ≤ (rest.map fun e => max e.amount 0).sum :=
      List.sum_nonneg fun y hy => by
        obtain ⟨_, _, rfl⟩ := List.mem_map.1 hy; exact le_max_right _ _
    rw [List.map_cons, List.sum_cons] at used made
    have step : changeEach s (e :: rest) tanks = changeEach s rest (change s tanks e) := rfl
    have l1 := le_max_left (-e.amount) 0
    have l2 := le_max_left e.amount 0
    have l3 := le_max_right (-e.amount) 0
    have l4 := le_max_right e.amount 0
    have l5 : max (-e.amount) 0 = max e.amount 0 - e.amount := by
      rcases le_total 0 e.amount with p | p
      · rw [max_eq_right (by linarith), max_eq_left p]; ring
      · rw [max_eq_left (by linarith), max_eq_right p]; ring
    have key := change_exact s e tanks h (by linarith) (by linarith)
    rw [step, ih _ key.1 ?_ ?_, key.2.1, List.map_cons, List.sum_cons]
    · ring
    · rw [key.2.1]; linarith
    · rw [key.2.2]; linarith

end PowerModel
