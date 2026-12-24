module

public import Mathlib.Tactic
public import PropulsionModel.Real
public import PropulsionModel.Theorems
public import ResourceModel.Reach
public import ResourceModel.Feed
public import ResourceModel.Transfer
public import ResourceModel.Drain

/-! 다른 증명이 가져다 쓰는 정리. 요구사항 ID 이름의 정리는 `ResourceRequirements`에 있다. -/

@[expose] public section

namespace ResourceModel

open OrbitModel AeroModel PropulsionModel

/-! ## `ℝ`에서 본 연산 -/

private theorem num_zero : @OfNat.ofNat ℝ 0 (wholeLiteral 0) = (0 : ℝ) := Nat.cast_zero
private theorem num_one : @OfNat.ofNat ℝ 1 (wholeLiteral 1) = (1 : ℝ) := Nat.cast_one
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
private theorem total_eq (values : List ℝ) : total values = values.sum := by
  induction values with
  | nil => exact num_zero
  | cons a rest ih => rw [List.sum_cons, ← ih]; rfl

private theorem sum_sub {β : Type} (f g : β → ℝ) (l : List β) :
    (l.map fun b => f b - g b).sum = (l.map f).sum - (l.map g).sum := by
  induction l with
  | nil => simp
  | cons b l ih => simp only [List.map_cons, List.sum_cons, ih]; ring

private theorem sum_zero_iff (l : List ℝ) (h : ∀ x ∈ l, 0 ≤ x) : l.sum = 0 ↔ ∀ x ∈ l, x = 0 := by
  induction l with
  | nil => simp
  | cons a l ih =>
    have ha := h a List.mem_cons_self
    have hl := fun x hx => h x (List.mem_cons_of_mem _ hx)
    rw [List.sum_cons, add_eq_zero_iff_of_nonneg ha (List.sum_nonneg hl), ih hl]
    simp

private theorem sum_filter {β : Type} (f : β → ℝ) (p : β → Bool) (l : List β) :
    ((l.filter p).map f).sum = (l.map fun b => if p b then f b else 0).sum := by
  induction l with
  | nil => rfl
  | cons b l ih => cases h : p b <;> simp [h, ih]

/-! ## 묶음마다 남는 비율 -/

private theorem kept_cons (held : Int → ℝ) (r p : Int) (rest : List Int) (q : ℝ) :
    keptShare held r (p :: rest) q = if q < held p then (if p = r then 1 - q / held p else 1)
      else if p = r then 0 else keptShare held r rest (q - held p) := by
  conv_lhs => unfold keptShare
  simp only [lt_eq, decide_eq_true_eq, num_zero, num_one]

private theorem kept_nil (held : Int → ℝ) (r : Int) (q : ℝ) : keptShare held r [] q = 1 := num_one

private theorem kept_bounds (held : Int → ℝ) (r : Int) (ranks : List Int) (q : ℝ) (hq : 0 ≤ q) :
    0 ≤ keptShare held r ranks q ∧ keptShare held r ranks q ≤ 1 := by
  induction ranks generalizing q with
  | nil => rw [kept_nil]; norm_num
  | cons p rest ih =>
    rw [kept_cons]
    split_ifs with h1 h2 h2
    · have hp : 0 < held p := lt_of_le_of_lt hq h1
      have := div_nonneg hq hp.le
      have := (div_le_one hp).2 h1.le
      constructor <;> linarith
    · norm_num
    · norm_num
    · exact ih _ (by linarith)

private theorem kept_congr (a b : Int → ℝ) (r : Int) (ranks : List Int) (q : ℝ)
    (h : ∀ p ∈ ranks, a p = b p) : keptShare a r ranks q = keptShare b r ranks q := by
  induction ranks generalizing q with
  | nil => simp only [kept_nil]
  | cons p rest ih =>
    rw [kept_cons, kept_cons, h p List.mem_cons_self]
    simp only [ih _ fun x hx => h x (List.mem_cons_of_mem _ hx)]

/-- 앞 묶음에 남은 것이 있으면 뒤 묶음은 그대로다. -/
private theorem kept_order (held : Int → ℝ) (p r : Int) (hr : r < p) (ranks : List Int) (q : ℝ)
    (hs : ranks.Pairwise (· > ·)) (hp : p ∈ ranks) (h : keptShare held p ranks q ≠ 0) :
    keptShare held r ranks q = 1 := by
  induction ranks generalizing q with
  | nil => exact kept_nil _ _ _
  | cons x rest ih =>
    rw [List.pairwise_cons] at hs
    have hx : x ≠ r := by
      rintro rfl
      rcases List.mem_cons.1 hp with e | e
      · omega
      · have := hs.1 _ e; omega
    rw [kept_cons] at h ⊢
    by_cases h1 : q < held x
    · simp [h1, hx]
    · by_cases h2 : x = p
      · subst h2; simp [h1] at h
      · simp only [h1, h2, hx, ite_false] at h ⊢
        exact ih _ hs.2 ((List.mem_cons.1 hp).resolve_left (Ne.symm h2)) h

/-- `least` 이상인 묶음에 남는 양의 합. -/
private theorem kept_sum (held : Int → ℝ) (h0 : ∀ p, 0 ≤ held p) (least : Int) (ranks : List Int)
    (q : ℝ) (hq : 0 ≤ q) (hs : ranks.Pairwise (· > ·)) :
    (ranks.map fun p => if least ≤ p then held p * keptShare held p ranks q else 0).sum =
      max 0 ((ranks.map fun p => if least ≤ p then held p else 0).sum - q) := by
  induction ranks generalizing q with
  | nil => simp [hq]
  | cons x rest ih =>
    rw [List.pairwise_cons] at hs
    have ne : ∀ p ∈ rest, x ≠ p := fun p hp e => by have := hs.1 p hp; omega
    have nn : 0 ≤ (rest.map fun p => if least ≤ p then held p else 0).sum :=
      List.sum_nonneg (by
        simp only [List.mem_map]; rintro _ ⟨p, -, rfl⟩; split_ifs; exacts [h0 p, le_rfl])
    by_cases hx : least ≤ x
    · simp only [List.map_cons, List.sum_cons, hx, ite_true]
      by_cases h1 : q < held x
      · have e : (rest.map fun p => if least ≤ p then held p * keptShare held p (x :: rest) q else 0) =
            rest.map fun p => if least ≤ p then held p else 0 :=
          List.map_congr_left fun p hp => by rw [kept_cons]; simp [h1, ne p hp]
        rw [e, kept_cons]
        simp only [h1, ite_true]
        have hp : held x ≠ 0 := by linarith
        rw [max_eq_right (by linarith)]
        field_simp
        ring
      · have e : (rest.map fun p => if least ≤ p then held p * keptShare held p (x :: rest) q else 0) =
            rest.map fun p => if least ≤ p then held p * keptShare held p rest (q - held x) else 0 :=
          List.map_congr_left fun p hp => by rw [kept_cons]; simp [h1, ne p hp]
        rw [e, ih _ (by linarith) hs.2, kept_cons]
        simp only [h1, ite_false, ite_true, mul_zero, zero_add]
        congr 1; ring
    · have z : ∀ f : Int → ℝ, ((x :: rest).map fun p => if least ≤ p then f p else 0).sum = 0 :=
        fun f => List.sum_eq_zero (by
          simp only [List.mem_map]
          rintro _ ⟨p, hp, rfl⟩
          rw [ite_eq_right]
          rcases List.mem_cons.1 hp with rfl | hp
          · exact hx
          · have := hs.1 p hp; omega)
      rw [z, z]; simp [hq]

/-- 이어서 두 번 요구하면 합쳐서 한 번 요구한 것과 같다. -/
private theorem kept_twice (held : Int → ℝ) (r : Int) (ranks : List Int)
    (a b : ℝ) (ha : 0 ≤ a) (hb : 0 ≤ b) (hs : ranks.Pairwise (· > ·)) :
    keptShare held r ranks a *
        keptShare (fun p => held p * keptShare held p ranks a) r ranks b =
      keptShare held r ranks (a + b) := by
  induction ranks generalizing a b with
  | nil => simp [kept_nil]
  | cons x rest ih =>
    rw [List.pairwise_cons] at hs
    have ne : ∀ p ∈ rest, x ≠ p := fun p hp e => by have := hs.1 p hp; omega
    by_cases h1 : a < held x
    · have hp : 0 < held x := by linarith
      have hx : held x * keptShare held x (x :: rest) a = held x - a := by
        rw [kept_cons]; simp only [h1, ite_true]; field_simp
      have hc : ∀ c, keptShare (fun p => held p * keptShare held p (x :: rest) a) r rest c =
          keptShare held r rest c := fun c =>
        kept_congr _ _ _ _ _ fun p hp => by rw [kept_cons]; simp [h1, ne p hp]
      rw [kept_cons _ _ _ _ b, kept_cons held r x rest a, kept_cons held r x rest (a + b), hc, hx]
      by_cases h2 : a + b < held x
      · have h3 : b < held x - a := by linarith
        have h4 : held x - a ≠ 0 := by linarith
        simp only [h1, h2, h3, ite_true]
        by_cases h5 : x = r
        · subst h5
          simp only [ite_true]
          field_simp
          ring
        · simp [h5]
      · have h3 : ¬ b < held x - a := by linarith
        simp only [h1, h2, h3, ite_true, ite_false]
        by_cases h5 : x = r
        · simp [h5]
        · simp only [h5, ite_false, one_mul]; congr 1; ring
    · have hx : held x * keptShare held x (x :: rest) a = 0 := by
        rw [kept_cons]; simp [h1]
      have hc : ∀ c, keptShare (fun p => held p * keptShare held p (x :: rest) a) r rest c =
          keptShare (fun p => held p * keptShare held p rest (a - held x)) r rest c := fun c =>
        kept_congr _ _ _ _ _ fun p hp => by rw [kept_cons]; simp [h1, ne p hp]
      rw [kept_cons _ _ _ _ b, kept_cons held r x rest a, kept_cons held r x rest (a + b), hc, hx]
      have h2 : ¬ a + b < held x := by linarith
      have h3 : ¬ b < 0 := by linarith
      simp only [h1, h2, h3, ite_false]
      by_cases h5 : x = r
      · simp [h5]
      · simp only [h5, ite_false, sub_zero]
        rw [ih _ _ (by linarith) hb hs.2]; congr 1; ring

/-! ## 탱크의 묶음 -/

/-- 탱크마다 든 양이 0 이상이다. -/
def IsStocked (tanks : List (Tank ℝ)) : Prop := ∀ t ∈ tanks, 0 ≤ t.amount

private theorem mem_insertRank (r x : Int) (ranks : List Int) :
    x ∈ insertRank r ranks ↔ x = r ∨ x ∈ ranks := by
  induction ranks with
  | nil => simp [insertRank]
  | cons p rest ih =>
    unfold insertRank
    split_ifs with h1 h2
    · simp
    · subst h2; simp
    · simp [ih, or_left_comm]

private theorem insertRank_sorted (r : Int) (ranks : List Int) (h : ranks.Pairwise (· > ·)) :
    (insertRank r ranks).Pairwise (· > ·) := by
  induction ranks with
  | nil => simp [insertRank]
  | cons p rest ih =>
    have h' := List.pairwise_cons.1 h
    unfold insertRank
    split_ifs with h1 h2
    · refine List.pairwise_cons.2 ⟨fun x hx => ?_, h⟩
      rcases List.mem_cons.1 hx with rfl | hx
      · exact h1
      · have := h'.1 x hx; omega
    · exact h
    · refine List.pairwise_cons.2 ⟨fun x hx => ?_, ih h'.2⟩
      rcases (mem_insertRank r x rest).1 hx with rfl | hx
      · omega
      · exact h'.1 x hx

private theorem ranks_sorted (s : Supply) (tanks : List (Tank ℝ)) :
    (s.ranks tanks).Pairwise (· > ·) := by
  unfold Supply.ranks
  induction tanks.filter s.uses with
  | nil => exact List.Pairwise.nil
  | cons t rest ih => exact insertRank_sorted _ _ ih

private theorem mem_ranks (s : Supply) (tanks : List (Tank ℝ)) (r : Int) :
    r ∈ s.ranks tanks ↔ ∃ t ∈ tanks, s.uses t = true ∧ s.rank t = r := by
  have h : ∀ l : List (Tank ℝ), r ∈ l.foldr (fun t ranks => insertRank (s.rank t) ranks) [] ↔
      ∃ t ∈ l, s.rank t = r := by
    intro l
    induction l with
    | nil => simp
    | cons t rest ih => simp [mem_insertRank, ih, eq_comm]
  simp [Supply.ranks, h, List.mem_filter, and_assoc]

private theorem heldAt_eq (s : Supply) (tanks : List (Tank ℝ)) (r : Int) :
    s.heldAt tanks r =
      (tanks.map fun t => if s.uses t = true ∧ s.rank t = r then t.amount else 0).sum := by
  unfold Supply.heldAt
  rw [total_eq, sum_filter]
  simp

private theorem heldFrom_eq (s : Supply) (tanks : List (Tank ℝ)) (r : Int) :
    s.heldFrom tanks r =
      (tanks.map fun t => if s.uses t = true ∧ r ≤ s.rank t then t.amount else 0).sum := by
  unfold Supply.heldFrom
  rw [total_eq, sum_filter]
  simp

private theorem stored_eq (s : Supply) (tanks : List (Tank ℝ)) :
    s.stored tanks = (tanks.map fun t => if s.uses t = true then t.amount else 0).sum := by
  unfold Supply.stored
  rw [total_eq, sum_filter]

private theorem heldAt_nonneg (s : Supply) (tanks : List (Tank ℝ)) (h : IsStocked tanks) (r : Int) :
    0 ≤ s.heldAt tanks r := by
  rw [heldAt_eq]
  refine List.sum_nonneg fun x hx => ?_
  obtain ⟨t, ht, rfl⟩ := List.mem_map.1 hx
  split_ifs
  exacts [h t ht, le_rfl]

private theorem sum_single (f : Int → ℝ) (r : Int) (ranks : List Int) (hs : ranks.Pairwise (· > ·)) :
    (ranks.map fun p => if r = p then f p else 0).sum = if r ∈ ranks then f r else 0 := by
  induction ranks with
  | nil => simp
  | cons x rest ih =>
    rw [List.pairwise_cons] at hs
    rw [List.map_cons, List.sum_cons, ih hs.2]
    by_cases h : r = x
    · subst h
      have : r ∉ rest := fun hr => lt_irrefl _ (hs.1 r hr)
      simp [this]
    · simp [h]

/-- 탱크마다의 합을 묶음마다의 합으로 바꾼다. -/
private theorem sum_by_rank (s : Supply) (f : Int → ℝ) (ranks : List Int)
    (hs : ranks.Pairwise (· > ·)) (tanks : List (Tank ℝ))
    (h : ∀ t ∈ tanks, s.uses t = true → s.rank t ∈ ranks) :
    (tanks.map fun t => if s.uses t = true then t.amount * f (s.rank t) else 0).sum =
      (ranks.map fun p => s.heldAt tanks p * f p).sum := by
  simp only [heldAt_eq]
  induction tanks with
  | nil => simp
  | cons t rest ih =>
    rw [List.map_cons, List.sum_cons, ih fun u hu => h u (List.mem_cons_of_mem _ hu)]
    simp only [List.map_cons, List.sum_cons, add_mul, List.sum_map_add]
    congr 1
    by_cases hu : s.uses t = true
    · have e : (fun p => (if s.uses t = true ∧ s.rank t = p then t.amount else 0) * f p) =
          fun p => if s.rank t = p then t.amount * f p else 0 := by
        funext p; by_cases hp : s.rank t = p <;> simp [hu, hp]
      rw [e, sum_single (fun p => t.amount * f p) _ _ hs, ite_eq_left (h t List.mem_cons_self hu)]
      simp [hu]
    · simp [hu]

/-! ## 한 번의 요구 -/

private theorem uses_drawTank (s s' : Supply) (q : ℝ) (tanks : List (Tank ℝ)) (t : Tank ℝ) :
    s'.uses (s.drawTank q tanks t) = s'.uses t := by
  unfold Supply.drawTank; split_ifs <;> rfl
private theorem rank_drawTank (s s' : Supply) (q : ℝ) (tanks : List (Tank ℝ)) (t : Tank ℝ) :
    s'.rank (s.drawTank q tanks t) = s'.rank t := by
  unfold Supply.drawTank; split_ifs <;> rfl

private theorem amount_drawTank (s : Supply) (q : ℝ) (tanks : List (Tank ℝ)) (t : Tank ℝ) :
    (s.drawTank q tanks t).amount = if s.uses t = true then
      t.amount * keptShare (s.heldAt tanks) (s.rank t) (s.ranks tanks) q else t.amount := by
  unfold Supply.drawTank; split_ifs <;> rfl

private theorem drawTank_eq (s : Supply) (q : ℝ) (tanks : List (Tank ℝ)) (t : Tank ℝ) :
    s.drawTank q tanks t = { t with amount := (s.drawTank q tanks t).amount } := by
  unfold Supply.drawTank; split_ifs <;> rfl

theorem draw_stocked (s : Supply) (q : ℝ) (hq : 0 ≤ q) (tanks : List (Tank ℝ))
    (h : IsStocked tanks) : IsStocked (s.draw q tanks) := by
  intro t ht
  obtain ⟨u, hu, rfl⟩ := List.mem_map.1 ht
  rw [amount_drawTank]
  split_ifs
  exacts [mul_nonneg (h u hu) (kept_bounds _ _ _ _ hq).1, h u hu]

private theorem heldAt_draw (s : Supply) (q : ℝ) (tanks : List (Tank ℝ)) (r : Int) :
    s.heldAt (s.draw q tanks) r =
      s.heldAt tanks r * keptShare (s.heldAt tanks) r (s.ranks tanks) q := by
  rw [heldAt_eq, heldAt_eq, ← List.sum_map_mul_right, Supply.draw, List.map_map]
  congr 1
  refine List.map_congr_left fun t _ => ?_
  simp only [Function.comp, uses_drawTank, rank_drawTank, amount_drawTank]
  by_cases hu : s.uses t = true <;> by_cases hr : s.rank t = r <;> simp [hu, hr]

private theorem ranks_draw (s : Supply) (q : ℝ) (tanks : List (Tank ℝ)) :
    s.ranks (s.draw q tanks) = s.ranks tanks := by
  unfold Supply.ranks Supply.draw
  have e : (s.uses ∘ s.drawTank q tanks) = s.uses := funext fun t => uses_drawTank _ _ _ _ _
  rw [List.filter_map, List.foldr_map, e]
  simp only [rank_drawTank]

/-- 요구한 뒤 `least` 이상인 묶음에 남는 양. -/
theorem heldFrom_draw (s : Supply) (q : ℝ) (hq : 0 ≤ q) (tanks : List (Tank ℝ))
    (h : IsStocked tanks) (least : Int) :
    s.heldFrom (s.draw q tanks) least = max 0 (s.heldFrom tanks least - q) := by
  have hr : ∀ t ∈ tanks, s.uses t = true → s.rank t ∈ s.ranks tanks :=
    fun t ht hu => (mem_ranks _ _ _).2 ⟨t, ht, hu, rfl⟩
  have key := kept_sum (s.heldAt tanks) (heldAt_nonneg s tanks h) least _ q hq (ranks_sorted s tanks)
  have a := sum_by_rank s (fun p => if least ≤ p then
    keptShare (s.heldAt tanks) p (s.ranks tanks) q else 0) _ (ranks_sorted s tanks) tanks hr
  have b := sum_by_rank s (fun p => if least ≤ p then 1 else 0) _ (ranks_sorted s tanks) tanks hr
  simp only [mul_ite, mul_zero, mul_one] at a b
  rw [← a, ← b] at key
  rw [heldFrom_eq, heldFrom_eq, Supply.draw, List.map_map]
  convert key using 2
  · refine List.map_congr_left fun t _ => ?_
    simp only [Function.comp, uses_drawTank, rank_drawTank, amount_drawTank]
    by_cases hu : s.uses t = true <;> by_cases hl : least ≤ s.rank t <;> simp [hu, hl]
  · congr 1
    refine congrArg _ (List.map_congr_left fun t _ => ?_)
    by_cases hu : s.uses t = true <;> by_cases hl : least ≤ s.rank t <;> simp [hu, hl]

private theorem exists_least (s : Supply) (tanks : List (Tank ℝ)) :
    ∃ least, ∀ t ∈ tanks, least ≤ s.rank t := by
  induction tanks with
  | nil => exact ⟨0, by simp⟩
  | cons t rest ih =>
    obtain ⟨b, hb⟩ := ih
    refine ⟨min b (s.rank t), fun u hu => ?_⟩
    rcases List.mem_cons.1 hu with rfl | hu
    · exact min_le_right _ _
    · exact (min_le_left _ _).trans (hb u hu)

private theorem heldFrom_all (s : Supply) (tanks : List (Tank ℝ)) (least : Int)
    (h : ∀ t ∈ tanks, least ≤ s.rank t) : s.heldFrom tanks least = s.stored tanks := by
  rw [heldFrom_eq, stored_eq]
  exact congrArg _ (List.map_congr_left fun t ht => by simp [h t ht])

theorem stored_draw (s : Supply) (q : ℝ) (hq : 0 ≤ q) (tanks : List (Tank ℝ))
    (h : IsStocked tanks) : s.stored (s.draw q tanks) = max 0 (s.stored tanks - q) := by
  obtain ⟨least, hl⟩ := exists_least s tanks
  rw [← heldFrom_all s tanks least hl, ← heldFrom_draw s q hq tanks h, heldFrom_all]
  intro t ht
  obtain ⟨u, hu, rfl⟩ := List.mem_map.1 ht
  rw [rank_drawTank]; exact hl u hu

/-- 받은 양은 쓸 수 있는 탱크에서 줄어든 양의 합이다. -/
theorem received_eq (s : Supply) (q : ℝ) (tanks : List (Tank ℝ)) :
    s.received q tanks = s.stored tanks - s.stored (s.draw q tanks) := by
  unfold Supply.received
  rw [total_eq, sum_filter, stored_eq, stored_eq, Supply.draw, List.map_map, ← sum_sub]
  refine congrArg _ (List.map_congr_left fun t _ => ?_)
  simp only [Function.comp, uses_drawTank]
  split_ifs <;> simp

private theorem stored_nonneg (s : Supply) (tanks : List (Tank ℝ)) (h : IsStocked tanks) :
    0 ≤ s.stored tanks := by
  rw [stored_eq]
  refine List.sum_nonneg fun x hx => ?_
  obtain ⟨t, ht, rfl⟩ := List.mem_map.1 hx
  split_ifs
  exacts [h t ht, le_rfl]

/-- 받은 양은 요구와 쓸 수 있는 탱크에 든 양 가운데 작은 쪽이다. -/
theorem received_least (s : Supply) (q : ℝ) (hq : 0 ≤ q) (tanks : List (Tank ℝ))
    (h : IsStocked tanks) : s.received q tanks = min q (s.stored tanks) := by
  rw [received_eq, stored_draw s q hq tanks h]
  rcases le_total (s.stored tanks) q with c | c
  · rw [max_eq_left (by linarith), min_eq_right c, sub_zero]
  · rw [max_eq_right (by linarith), min_eq_left c]; ring

/-- 쓰지 않는 탱크는 그대로다. -/
theorem draw_unused (s : Supply) (q : ℝ) (tanks : List (Tank ℝ)) (t : Tank ℝ)
    (h : s.uses t = false) : s.drawTank q tanks t = t := by
  simp [Supply.drawTank, h]

/-- 쓴 탱크는 0과 처음 양 사이에 있다. -/
theorem draw_between (s : Supply) (q : ℝ) (hq : 0 ≤ q) (tanks : List (Tank ℝ))
    (h : IsStocked tanks) (t : Tank ℝ) (ht : t ∈ tanks) :
    0 ≤ (s.drawTank q tanks t).amount ∧ (s.drawTank q tanks t).amount ≤ t.amount := by
  rw [amount_drawTank]
  have b := kept_bounds (s.heldAt tanks) (s.rank t) (s.ranks tanks) q hq
  split_ifs
  · exact ⟨mul_nonneg (h t ht) b.1, mul_le_of_le_one_right (h t ht) b.2⟩
  · exact ⟨h t ht, le_rfl⟩

/-- 앞 묶음의 탱크에 남은 것이 있으면 뒤 묶음의 탱크는 줄지 않는다. -/
theorem draw_order (s : Supply) (q : ℝ) (tanks : List (Tank ℝ)) (t u : Tank ℝ) (ht : t ∈ tanks)
    (st : s.uses t = true) (hr : s.rank u < s.rank t)
    (left : 0 < (s.drawTank q tanks t).amount) : s.drawTank q tanks u = u := by
  by_cases su : s.uses u = true
  · rw [amount_drawTank, ite_eq_left st] at left
    have k := kept_order (s.heldAt tanks) _ _ hr (s.ranks tanks) q (ranks_sorted s tanks)
      ((mem_ranks _ _ _).2 ⟨t, ht, st, rfl⟩) (right_ne_zero_of_mul left.ne')
    unfold Supply.drawTank
    rw [ite_eq_left su, k, mul_one]
  · exact draw_unused _ _ _ _ (by simpa using su)

/-- 같은 묶음의 탱크는 같은 비율로 준다. -/
theorem draw_same_share (s : Supply) (q : ℝ) (hq : 0 ≤ q) (tanks : List (Tank ℝ)) (r : Int) :
    ∃ share, 0 ≤ share ∧ share ≤ 1 ∧ ∀ t, s.uses t = true → s.rank t = r →
      (s.drawTank q tanks t).amount = t.amount * share :=
  ⟨_, (kept_bounds (s.heldAt tanks) r (s.ranks tanks) q hq).1, (kept_bounds _ _ _ _ hq).2,
    fun t hu hr => by rw [amount_drawTank, ite_eq_left hu, hr]⟩

/-- 같은 묶음의 탱크는 함께 빈다. -/
theorem draw_together (s : Supply) (q : ℝ) (hq : 0 ≤ q) (tanks : List (Tank ℝ)) (t u : Tank ℝ)
    (ht : s.uses t = true) (hu : s.uses u = true) (hr : s.rank t = s.rank u) (t0 : 0 < t.amount)
    (u0 : 0 < u.amount) :
    (s.drawTank q tanks t).amount = 0 ↔ (s.drawTank q tanks u).amount = 0 := by
  obtain ⟨share, -, -, h⟩ := draw_same_share s q hq tanks (s.rank u)
  rw [h t ht hr, h u hu rfl, mul_eq_zero, mul_eq_zero]
  simp [t0.ne', u0.ne']

/-! ## 쓰는 탱크가 같은 요구 -/

/-- `tanks`에서 쓰는 탱크와 우선순위를 보는지가 같다. -/
def Supply.Matches (s s' : Supply) (tanks : List (Tank ℝ)) : Prop :=
  s.isByPriority = s'.isByPriority ∧ ∀ t ∈ tanks, s.uses t = s'.uses t

private theorem Supply.Matches.symm {s s' : Supply} {tanks : List (Tank ℝ)}
    (h : s.Matches s' tanks) : s'.Matches s tanks := ⟨h.1.symm, fun t ht => (h.2 t ht).symm⟩

private theorem Supply.Matches.rank {s s' : Supply} {tanks : List (Tank ℝ)}
    (h : s.Matches s' tanks) (t : Tank ℝ) : s.rank t = s'.rank t := by
  unfold Supply.rank; rw [h.1]

theorem matches_draw (s s' r : Supply) (q : ℝ) (tanks : List (Tank ℝ)) (h : s.Matches s' tanks) :
    s.Matches s' (r.draw q tanks) := by
  refine ⟨h.1, fun t ht => ?_⟩
  obtain ⟨u, hu, rfl⟩ := List.mem_map.1 ht
  rw [uses_drawTank, uses_drawTank]
  exact h.2 u hu

theorem stored_matches (s s' : Supply) (tanks : List (Tank ℝ)) (h : s.Matches s' tanks) :
    s.stored tanks = s'.stored tanks := by
  unfold Supply.stored
  rw [List.filter_congr h.2]

theorem draw_matches (s s' : Supply) (q : ℝ) (tanks : List (Tank ℝ)) (h : s.Matches s' tanks) :
    s.draw q tanks = s'.draw q tanks := by
  have held : s.heldAt tanks = s'.heldAt tanks := funext fun r => by
    unfold Supply.heldAt
    rw [List.filter_congr fun t ht => by rw [h.2 t ht, h.rank t]]
  have ranks : s.ranks tanks = s'.ranks tanks := by
    unfold Supply.ranks
    rw [List.filter_congr h.2, funext h.rank]
  refine List.map_congr_left fun t ht => ?_
  unfold Supply.drawTank
  rw [h.2 t ht, h.rank t, held, ranks]

/-! ## 이어진 요구 -/

theorem draw_twice (s : Supply) (a b : ℝ) (ha : 0 ≤ a) (hb : 0 ≤ b) (tanks : List (Tank ℝ)) :
    s.draw b (s.draw a tanks) = s.draw (a + b) tanks := by
  have hh : s.heldAt (s.draw a tanks) = fun p =>
      s.heldAt tanks p * keptShare (s.heldAt tanks) p (s.ranks tanks) a :=
    funext fun p => heldAt_draw s a tanks p
  have key : ∀ t, s.drawTank b (s.draw a tanks) (s.drawTank a tanks t) =
      s.drawTank (a + b) tanks t := by
    intro t
    rw [drawTank_eq s b, drawTank_eq s (a + b), amount_drawTank s b, amount_drawTank s (a + b),
      uses_drawTank, rank_drawTank, ranks_draw, hh, drawTank_eq s a, amount_drawTank s a]
    split_ifs
    · rw [← kept_twice (s.heldAt tanks) (s.rank t) (s.ranks tanks) a b
        ha hb (ranks_sorted s tanks), mul_assoc]
    · rfl
  show ((tanks.map _).map _) = _
  rw [List.map_map]
  exact List.map_congr_left fun t _ => key t

theorem received_twice (s : Supply) (a b : ℝ) (ha : 0 ≤ a) (hb : 0 ≤ b) (tanks : List (Tank ℝ)) :
    s.received a tanks + s.received b (s.draw a tanks) = s.received (a + b) tanks := by
  rw [received_eq, received_eq, received_eq, draw_twice s a b ha hb]; ring

theorem draw_zero (s : Supply) (tanks : List (Tank ℝ)) (h : IsStocked tanks) :
    s.draw 0 tanks = tanks := by
  conv_rhs => rw [← List.map_id tanks]
  refine List.map_congr_left fun t ht => ?_
  have b := draw_between s 0 le_rfl tanks h t ht
  suffices e : (s.drawTank 0 tanks t).amount = t.amount by
    rw [drawTank_eq, e]; rfl
  have r := received_least s 0 le_rfl tanks h
  rw [min_eq_left (stored_nonneg s tanks h)] at r
  unfold Supply.received at r
  rw [total_eq] at r
  by_cases hu : s.uses t = true
  · have := (sum_zero_iff _ ?_).1 r _
      (List.mem_map_of_mem (List.mem_filter.2 ⟨ht, hu⟩))
    · linarith
    · intro x hx
      obtain ⟨u, hu, rfl⟩ := List.mem_map.1 hx
      have := draw_between s 0 le_rfl tanks h u (List.mem_of_mem_filter hu)
      linarith
  · rw [draw_unused _ _ _ _ (by simpa using hu)]

/-- 차례로 한 요구들은 합친 요구 하나와 같다. -/
theorem draw_each (s : Supply) (requests : List ℝ) (hr : ∀ q ∈ requests, 0 ≤ q)
    (tanks : List (Tank ℝ)) (h : IsStocked tanks) :
    s.drawEach requests tanks = s.draw requests.sum tanks := by
  induction requests generalizing tanks with
  | nil => simp [Supply.drawEach, draw_zero s tanks h]
  | cons q rest ih =>
    have hq := hr q List.mem_cons_self
    have hrest := fun x hx => hr x (List.mem_cons_of_mem _ hx)
    show s.drawEach rest (s.draw q tanks) = _
    rw [ih hrest _ (draw_stocked s q hq tanks h),
      draw_twice s q _ hq (List.sum_nonneg hrest) tanks, List.sum_cons]

/-- 쓰는 탱크와 우선순위를 보는지가 같은 두 요구는 합친 요구 하나와 같다. -/
theorem draw_twice_matches (s s' : Supply) (a b : ℝ) (ha : 0 ≤ a) (hb : 0 ≤ b)
    (tanks : List (Tank ℝ)) (h : s.Matches s' tanks) :
    s'.draw b (s.draw a tanks) = s.draw (a + b) tanks ∧
      s.received a tanks + s'.received b (s.draw a tanks) = s.received (a + b) tanks := by
  have m := matches_draw s s' s a tanks h
  have d := draw_matches s s' b _ m
  refine ⟨by rw [← d, draw_twice s a b ha hb], ?_⟩
  rw [received_eq s', ← d, ← stored_matches s s' _ m,
    ← stored_matches s s' _ (matches_draw s s' s b _ m), ← received_eq, received_twice s a b ha hb]

/-- 쓰는 탱크와 우선순위를 보는지가 같은 요구들을 차례로 하면 합친 요구 하나와 같다. -/
theorem draw_in_turn (s : Supply) (requests : List (Supply × ℝ)) (tanks : List (Tank ℝ))
    (hr : ∀ e ∈ requests, 0 ≤ e.2) (same : ∀ e ∈ requests, s.Matches e.1 tanks)
    (h : IsStocked tanks) :
    drawInTurn requests tanks = s.draw (requests.map (·.2)).sum tanks := by
  induction requests generalizing tanks with
  | nil => simp [drawInTurn, draw_zero s tanks h]
  | cons e rest ih =>
    have hq := hr e List.mem_cons_self
    have hrest := fun x hx => hr x (List.mem_cons_of_mem _ hx)
    show drawInTurn rest (e.1.draw e.2 tanks) = _
    rw [← draw_matches s e.1 e.2 tanks (same e List.mem_cons_self),
      ih _ hrest (fun x hx => matches_draw _ _ _ _ _ (same x (List.mem_cons_of_mem _ hx)))
        (draw_stocked s _ hq tanks h),
      draw_twice s _ _ hq (List.sum_nonneg fun x hx => ?_) tanks, List.map_cons, List.sum_cons]
    obtain ⟨y, hy, rfl⟩ := List.mem_map.1 hx
    exact hrest y hy

/-- 일정한 빠르기로 쓰면 `least` 이상인 묶음은, 거기 든 양 / 빠르기의 시간이 지났을 때부터 비어 있다. -/
theorem empties_at (s : Supply) (rate : ℝ) (hr : 0 < rate) (times : List ℝ)
    (ht : ∀ dt ∈ times, 0 ≤ dt) (tanks : List (Tank ℝ)) (h : IsStocked tanks) (least : Int) :
    (∀ t ∈ s.drawEach (times.map (rate * ·)) tanks, s.uses t = true → least ≤ s.rank t →
        t.amount = 0) ↔ s.heldFrom tanks least / rate ≤ times.sum := by
  have hq : ∀ q ∈ times.map (rate * ·), 0 ≤ q := by
    intro q hq
    obtain ⟨dt, hd, rfl⟩ := List.mem_map.1 hq
    exact mul_nonneg hr.le (ht dt hd)
  have hs : 0 ≤ rate * times.sum := mul_nonneg hr.le (List.sum_nonneg ht)
  rw [draw_each s _ hq tanks h, List.sum_map_mul_left, List.map_id', div_le_iff₀ hr, mul_comm _ rate]
  have st := draw_stocked s _ hs tanks h
  have e := heldFrom_draw s _ hs tanks h least
  have z : (∀ t ∈ s.draw (rate * times.sum) tanks, s.uses t = true → least ≤ s.rank t →
      t.amount = 0) ↔ s.heldFrom (s.draw (rate * times.sum) tanks) least = 0 := by
    rw [heldFrom_eq, sum_zero_iff]
    · simp only [List.mem_map, forall_exists_index, and_imp, forall_apply_eq_imp_iff₂]
      refine forall₂_congr fun t _ => ?_
      by_cases a : s.uses t = true <;> by_cases b : least ≤ s.rank t <;> simp [a, b]
    · intro x hx
      obtain ⟨t, ht, rfl⟩ := List.mem_map.1 hx
      split_ifs
      exacts [st t ht, le_rfl]
  rw [z, e]
  constructor
  · intro m; linarith [le_max_right 0 (s.heldFrom tanks least - rate * times.sum)]
  · intro m; exact max_eq_left (by linarith)

/-! ## 뽑을 수 있는 부품 -/

private theorem countP_lt {β : Type} (p q : β → Bool) (l : List β)
    (h : ∀ b ∈ l, q b = true → p b = true) (b : β) (hb : b ∈ l) (hp : p b = true)
    (hq : q b = false) : l.countP q < l.countP p := by
  induction l with
  | nil => simp at hb
  | cons a l ih =>
    have hl := fun x hx => h x (List.mem_cons_of_mem _ hx)
    have mono : l.countP q ≤ l.countP p := List.countP_mono_left hl
    rcases List.mem_cons.1 hb with rfl | hb
    · simp only [List.countP_cons, hp, hq]
      simpa using Nat.lt_succ_of_le mono
    · have := ih hl hb
      have ha := h a List.mem_cons_self
      simp only [List.countP_cons]
      cases hpa : p a <;> cases hqa : q a <;> simp_all

private theorem mem_spread (edges : List (Nat × Nat)) (reached : List Nat) (q : Nat) :
    q ∈ spread edges reached ↔ q ∈ reached ∨ ∃ p ∈ reached, (p, q) ∈ edges := by
  unfold spread
  simp only [List.mem_append, List.mem_filterMap, Option.ite_none_right_eq_some, Option.some.injEq,
    Bool.and_eq_true, List.contains_iff_mem, Bool.not_eq_true', Prod.exists]
  constructor
  · rintro (h | ⟨a, b, he, ⟨ha, -⟩, rfl⟩)
    · exact .inl h
    · exact .inr ⟨a, ha, he⟩
  · rintro (h | ⟨p, hp, he⟩)
    · exact .inl h
    · by_cases hq : q ∈ reached
      · exact .inl hq
      · exact .inr ⟨p, q, he, ⟨hp, by simpa using hq⟩, rfl⟩

private def IsClosed (edges : List (Nat × Nat)) (reached : List Nat) : Prop :=
  ∀ p q, (p, q) ∈ edges → p ∈ reached → q ∈ reached

private theorem spread_closed (edges : List (Nat × Nat)) (reached : List Nat)
    (h : IsClosed edges reached) : IsClosed edges (spread edges reached) := by
  intro p q he hp
  refine (mem_spread _ _ _).2 (.inr ⟨p, ?_, he⟩)
  rcases (mem_spread _ _ _).1 hp with hp | ⟨a, ha, e⟩
  exacts [hp, h a p e ha]

private theorem closed_iterate (edges : List (Nat × Nat)) (n : Nat) (reached : List Nat)
    (h : IsClosed edges reached ∨ edges.countP (fun e => !reached.contains e.2) ≤ n) :
    IsClosed edges ((spread edges)^[n] reached) := by
  induction n generalizing reached with
  | zero =>
    rcases h with h | h
    · exact h
    · intro p q he _
      have := List.countP_eq_zero.1 (Nat.le_zero.1 h) _ he
      simpa using this
  | succ n ih =>
    rw [Function.iterate_succ_apply]
    apply ih
    by_cases hc : IsClosed edges reached
    · exact .inl (spread_closed _ _ hc)
    · right
      have h := h.resolve_left hc
      unfold IsClosed at hc
      push Not at hc
      obtain ⟨p, q, he, hp, hq⟩ := hc
      have := countP_lt (fun e => !reached.contains e.2)
        (fun e => !(spread edges reached).contains e.2) edges
        (fun e _ => by simp +contextual [mem_spread]) (p, q) he (by simpa using hq)
        (by simpa using (mem_spread edges reached q).2 (.inr ⟨p, hp, he⟩))
      omega

/-- `Plumbing.reachable`은 바로 뽑을 수 있는 쌍을 이어 가서 닿는 부품 모두다. -/
theorem mem_reachable (w : Plumbing) (p q : Nat) :
    q ∈ w.reachable p ↔ Relation.ReflTransGen (fun a b => (a, b) ∈ w.edges) p q := by
  have grows : ∀ n (reached : List Nat), p ∈ reached → p ∈ (spread w.edges)^[n] reached := by
    intro n
    induction n with
    | zero => exact fun _ h => h
    | succ n ih =>
      intro reached h
      rw [Function.iterate_succ_apply]
      exact ih _ ((mem_spread _ _ _).2 (.inl h))
  have sound : ∀ n (reached : List Nat),
      (∀ x ∈ reached, Relation.ReflTransGen (fun a b => (a, b) ∈ w.edges) p x) →
      ∀ x ∈ (spread w.edges)^[n] reached,
        Relation.ReflTransGen (fun a b => (a, b) ∈ w.edges) p x := by
    intro n
    induction n with
    | zero => exact fun _ h => h
    | succ n ih =>
      intro reached h
      rw [Function.iterate_succ_apply]
      refine ih _ fun x hx => ?_
      rcases (mem_spread _ _ _).1 hx with hx | ⟨a, ha, e⟩
      exacts [h x hx, (h a ha).tail e]
  constructor
  · exact fun h => sound _ [p] (by simp [Relation.ReflTransGen.refl]) q h
  · intro h
    have c := closed_iterate w.edges w.edges.length [p] (.inr List.countP_le_length)
    induction h with
    | refl => exact grows _ _ (by simp)
    | tail _ e ih => exact c _ _ e ih

theorem mem_edges (w : Plumbing) (p q : Nat) : (p, q) ∈ w.edges ↔
    (∃ l ∈ w.lines, l.finish = p ∧ l.start = q) ∨ ((p, q) ∈ w.docks ∨ (q, p) ∈ w.docks) ∨
    (∃ l ∈ w.nodes, w.crossfeeds p = true ∧ l.isOpen = true ∧ l.part = p ∧ l.other = q) ∨
    (w.crossfeeds p = true ∧ w.crossfeeds q = true ∧
      ((p, q) ∈ w.surfaces ∨ (q, p) ∈ w.surfaces)) := by
  simp only [Plumbing.edges, bothWays, List.mem_append, List.mem_map, List.mem_flatMap,
    List.mem_filter, List.mem_cons, List.not_mem_nil, or_false, Prod.exists, Prod.swap,
    Prod.mk.injEq, Bool.and_eq_true, or_assoc]
  aesop

/-- 통과를 끈 부품에서 바로 뽑을 수 있는 것은 연료관이나 비행 중의 도킹으로 이어진 부품뿐이다. -/
theorem closed_part_edges (w : Plumbing) (p q : Nat) (h : w.crossfeeds p = false)
    (e : (p, q) ∈ w.edges) :
    (∃ l ∈ w.lines, l.finish = p ∧ l.start = q) ∨ (p, q) ∈ w.docks ∨ (q, p) ∈ w.docks := by
  rcases (mem_edges w p q).1 e with a | a | ⟨l, _, b, _⟩ | ⟨b, _⟩
  · exact .inl a
  · exact .inr a
  · simp [h] at b
  · simp [h] at b

theorem closed_part_reach (w : Plumbing) (p q : Nat) (h : w.crossfeeds p = false)
    (hq : q ∈ w.reachable p) : q = p ∨ ∃ r, q ∈ w.reachable r ∧
      ((∃ l ∈ w.lines, l.finish = p ∧ l.start = r) ∨ (p, r) ∈ w.docks ∨ (r, p) ∈ w.docks) := by
  rcases Relation.ReflTransGen.cases_head ((mem_reachable w p q).1 hq) with e | ⟨r, e, hr⟩
  · exact .inl e.symm
  · exact .inr ⟨r, (mem_reachable w r q).2 hr, closed_part_edges w p r h e⟩

/-- 시작한 쪽에서 끝난 쪽을 바로 뽑을 수 있는 쌍이 없으면, 끝난 부품은 시작한 부품이 뽑을 수 있는 것을 모두 뽑을 수 있고,
시작한 쪽은 끝난 쪽을 뽑을 수 없다. -/
theorem line_one_way (w : Plumbing) (isFinishSide : Nat → Bool) (line : FuelLine)
    (hl : line ∈ w.lines)
    (blocked : ∀ e ∈ w.edges, isFinishSide e.1 = false → isFinishSide e.2 = false) :
    (∀ q ∈ w.reachable line.start, q ∈ w.reachable line.finish) ∧
      ∀ p q, isFinishSide p = false → isFinishSide q = true → q ∉ w.reachable p := by
  constructor
  · intro q hq
    exact (mem_reachable _ _ _).2 (.head ((mem_edges _ _ _).2 (.inl ⟨line, hl, rfl, rfl⟩))
      ((mem_reachable _ _ _).1 hq))
  · intro p q hp hq h
    have stays : ∀ x, Relation.ReflTransGen (fun a b => (a, b) ∈ w.edges) p x →
        isFinishSide x = false := by
      intro x hx
      induction hx with
      | refl => exact hp
      | tail _ e ih => exact blocked _ e ih
    have := stays q ((mem_reachable _ _ _).1 h)
    simp [hq] at this

/-! ## 손으로 옮기기 -/

private theorem pour_eq (n dt : ℝ) (giver receiver : Store ℝ) : pourAmount n dt giver receiver =
    min (min (receiver.capacity / 20 / n * dt) giver.amount) (receiver.capacity - receiver.amount) := by
  unfold pourAmount
  rw [least_eq, least_eq]

/-- 탱크들에 든 양의 합. -/
noncomputable def heldBy (stores : List (Store ℝ)) : ℝ := (stores.map (·.amount)).sum

theorem receive_keeps_sum (n dt : ℝ) (receiver : Store ℝ) (givers : List (Store ℝ)) :
    heldBy (receiveAll n dt receiver givers).1 + (receiveAll n dt receiver givers).2.amount =
      heldBy givers + receiver.amount := by
  induction givers generalizing receiver with
  | nil => rfl
  | cons g rest ih =>
    have := ih { receiver with amount := receiver.amount + pourAmount n dt g receiver }
    simp only [receiveAll, heldBy, List.map_cons, List.sum_cons] at this ⊢
    linarith

theorem give_keeps_sum (n dt : ℝ) (giver : Store ℝ) (receivers : List (Store ℝ)) :
    (giveAll n dt giver receivers).1.amount + heldBy (giveAll n dt giver receivers).2 =
      giver.amount + heldBy receivers := by
  induction receivers generalizing giver with
  | nil => rfl
  | cons r rest ih =>
    have := ih { giver with amount := giver.amount - pourAmount n dt giver r }
    simp only [giveAll, heldBy, List.map_cons, List.sum_cons] at this ⊢
    linarith

/-- "받기"로 옮기는 동안 두 쪽의 합은 그대로다. -/
theorem receiveOver_keeps_sum (times : List ℝ) (givers : List (Store ℝ)) (receiver : Store ℝ) :
    heldBy (receiveOver times givers receiver).1 + (receiveOver times givers receiver).2.amount =
      heldBy givers + receiver.amount := by
  unfold receiveOver
  generalize countGivers givers = n
  induction times generalizing givers receiver with
  | nil => rfl
  | cons dt rest ih =>
    rw [List.foldl_cons]
    exact (ih _ _).trans (receive_keeps_sum n dt receiver givers)

/-- "주기"로 옮기는 동안 두 쪽의 합은 그대로다. -/
theorem giveOver_keeps_sum (times : List ℝ) (giver : Store ℝ) (receivers : List (Store ℝ)) :
    (giveOver times giver receivers).1.amount + heldBy (giveOver times giver receivers).2 =
      giver.amount + heldBy receivers := by
  unfold giveOver
  generalize countReceivers receivers = n
  induction times generalizing giver receivers with
  | nil => rfl
  | cons dt rest ih =>
    rw [List.foldl_cons]
    exact (ih _ _).trans (give_keeps_sum n dt giver receivers)

/-- 비지 않은 주는 탱크들에서 한 프레임에 받은 뒤. -/
private theorem receive_frame (n dt : ℝ) (receiver : Store ℝ) (givers : List (Store ℝ))
    (hx : 0 ≤ receiver.capacity / 20 / n * dt) (hr : receiver.amount ≤ receiver.capacity)
    (h : ∀ g ∈ (receiveAll n dt receiver givers).1, 0 < g.amount) :
    (receiveAll n dt receiver givers).2.capacity = receiver.capacity ∧
    (receiveAll n dt receiver givers).2.amount = min receiver.capacity
      (receiver.amount + givers.length * (receiver.capacity / 20 / n * dt)) ∧
    (receiveAll n dt receiver givers).1.length = givers.length ∧ ∀ g ∈ givers, 0 < g.amount := by
  induction givers generalizing receiver with
  | nil => exact ⟨rfl, by simp [receiveAll, hr], rfl, by simp⟩
  | cons g rest ih =>
    have p := pour_eq n dt g receiver
    have hg : 0 < g.amount - pourAmount n dt g receiver := h _ List.mem_cons_self
    have hrest := fun x hx => h x (List.mem_cons_of_mem _ hx)
    generalize hm : pourAmount n dt g receiver = m at p hg
    generalize hc : receiver.capacity / 20 / n * dt = x at *
    have e : m = min x (receiver.capacity - receiver.amount) := by
      rw [p]
      rcases min_choice (min x g.amount) (receiver.capacity - receiver.amount) with c | c
      · rcases min_choice x g.amount with d | d
        · rw [d]
        · rw [c, d] at p; linarith
      · rw [c]
        have := min_eq_right_iff.1 c
        exact (min_eq_right (this.trans (min_le_left _ _))).symm
    have hm0 : 0 ≤ m := by rw [e]; exact le_min hx (by linarith)
    have hmc : m ≤ receiver.capacity - receiver.amount := e ▸ min_le_right _ _
    simp only [receiveAll, hm] at hrest ⊢
    obtain ⟨a, b, c, d⟩ := ih { receiver with amount := receiver.amount + m } (by simpa [hc] using hx)
      (by simp only; linarith) hrest
    refine ⟨a, ?_, by simp [c], ?_⟩
    · rw [b]
      simp only [hc, List.length_cons]
      push_cast
      have hk : 0 ≤ (rest.length : ℝ) * x := by positivity
      rcases le_total x (receiver.capacity - receiver.amount) with l | l
      · rw [e, min_eq_left l]; congr 1; ring
      · rw [e, min_eq_right l, min_eq_left (by linarith), min_eq_left (by nlinarith)]
    · intro y hy
      rcases List.mem_cons.1 hy with rfl | hy
      · linarith
      · exact d y hy

private theorem receive_shape (n dt : ℝ) (receiver : Store ℝ) (givers : List (Store ℝ))
    (hr : receiver.amount ≤ receiver.capacity) :
    (receiveAll n dt receiver givers).1.length = givers.length ∧
    (receiveAll n dt receiver givers).2.capacity = receiver.capacity ∧
    (receiveAll n dt receiver givers).2.amount ≤ receiver.capacity := by
  induction givers generalizing receiver with
  | nil => exact ⟨rfl, rfl, hr⟩
  | cons g rest ih =>
    have p : pourAmount n dt g receiver ≤ receiver.capacity - receiver.amount := by
      rw [pour_eq]; exact min_le_right _ _
    obtain ⟨a, b, c⟩ := ih { receiver with amount := receiver.amount + pourAmount n dt g receiver }
      (by simp only; linarith)
    exact ⟨by simp [receiveAll, a], b, c⟩

private theorem receive_frames (n : ℝ) (hn : 0 ≤ n) (times : List ℝ) (ht : ∀ dt ∈ times, 0 ≤ dt)
    (givers : List (Store ℝ)) (receiver : Store ℝ) (hc : 0 ≤ receiver.capacity)
    (hr : receiver.amount ≤ receiver.capacity)
    (h : ∀ g ∈ (times.foldl (fun now dt => receiveAll n dt now.2 now.1) (givers, receiver)).1,
      0 < g.amount) :
    (∀ g ∈ givers, 0 < g.amount) ∧
    (times.foldl (fun now dt => receiveAll n dt now.2 now.1) (givers, receiver)).2.amount =
      min receiver.capacity
        (receiver.amount + givers.length * (receiver.capacity / 20 / n * times.sum)) := by
  induction times generalizing givers receiver with
  | nil => exact ⟨h, by simp [hr]⟩
  | cons dt rest ih =>
    have hd := ht dt List.mem_cons_self
    have hrest := fun x hx => ht x (List.mem_cons_of_mem _ hx)
    have hx : 0 ≤ receiver.capacity / 20 / n * dt := by positivity
    have hs : 0 ≤ rest.sum := List.sum_nonneg hrest
    rw [List.foldl_cons] at h ⊢
    obtain ⟨c1, c2, c3⟩ := receive_shape n dt receiver givers hr
    obtain ⟨a, b⟩ := ih hrest _ _ (by rw [c2]; exact hc) (by rw [c2]; exact c3) h
    obtain ⟨-, d, -, e⟩ := receive_frame n dt receiver givers hx hr a
    refine ⟨e, ?_⟩
    rw [b, c2, d, c1, List.sum_cons]
    have hk : 0 ≤ (givers.length : ℝ) * (receiver.capacity / 20 / n * rest.sum) := by positivity
    rcases le_total receiver.capacity
      (receiver.amount + givers.length * (receiver.capacity / 20 / n * dt)) with l | l
    · rw [min_eq_left l, min_eq_left (by linarith), min_eq_left (by rw [mul_add, mul_add]; linarith)]
    · rw [min_eq_right l]; congr 1; ring

private theorem count_all (givers : List (Store ℝ)) (h : ∀ g ∈ givers, 0 < g.amount) :
    countGivers givers = (givers.length : ℝ) := by
  unfold countGivers
  rw [List.filter_eq_self.2 fun g hg => by rw [lt_eq]; simpa [num_zero] using h g hg]
  rfl

/-- "받기"로 받는 탱크는 주는 탱크가 하나도 비지 않는 동안 1초에 용량의 1/20씩 찬다. -/
theorem receive_fills (times : List ℝ) (ht : ∀ dt ∈ times, 0 ≤ dt) (givers : List (Store ℝ))
    (hn : givers ≠ []) (receiver : Store ℝ) (hc : 0 ≤ receiver.capacity)
    (hr : receiver.amount ≤ receiver.capacity)
    (h : ∀ g ∈ (receiveOver times givers receiver).1, 0 < g.amount) :
    (receiveOver times givers receiver).2.amount =
      min receiver.capacity (receiver.amount + receiver.capacity / 20 * times.sum) := by
  have hl : (givers.length : ℝ) ≠ 0 := by simpa using hn
  unfold receiveOver at h ⊢
  have hcount : 0 ≤ (countGivers givers : ℝ) := Nat.cast_nonneg _
  obtain ⟨a, b⟩ := receive_frames _ hcount times ht givers receiver hc hr h
  rw [b, count_all givers a]
  congr 2
  field_simp

private theorem give_as_receive (n : ℝ) (times : List ℝ) (giver receiver : Store ℝ) :
    ∃ g r, times.foldl (fun now dt => giveAll n dt now.1 now.2) (giver, [receiver]) = (g, [r]) ∧
      times.foldl (fun now dt => receiveAll n dt now.2 now.1) ([giver], receiver) = ([g], r) := by
  induction times generalizing giver receiver with
  | nil => exact ⟨_, _, rfl, rfl⟩
  | cons dt rest ih => rw [List.foldl_cons, List.foldl_cons]; exact ih _ _

/-- "주기"로 탱크 하나에 주면, 주는 탱크가 비지 않는 동안 받는 탱크는 1초에 용량의 1/20씩 찬다. -/
theorem give_fills (times : List ℝ) (ht : ∀ dt ∈ times, 0 ≤ dt) (giver receiver : Store ℝ)
    (hc : 0 ≤ receiver.capacity) (hr : receiver.amount < receiver.capacity)
    (h : 0 < (giveOver times giver [receiver]).1.amount) :
    heldBy (giveOver times giver [receiver]).2 =
      min receiver.capacity (receiver.amount + receiver.capacity / 20 * times.sum) := by
  have one : (countReceivers [receiver] : ℝ) = 1 := by
    unfold countReceivers
    rw [List.filter_eq_self.2 fun r h => by rw [lt_eq]; simp_all]
    exact Nat.cast_one
  unfold giveOver at h ⊢
  rw [one] at h ⊢
  obtain ⟨g, r, a, b⟩ := give_as_receive 1 times giver receiver
  have f := receive_frames 1 zero_le_one times ht [giver] receiver hc hr.le
  rw [b] at f
  rw [a] at h ⊢
  have e := (f (by simpa using h)).2
  simp only [heldBy, List.map_cons, List.map_nil, List.sum_singleton]
  rw [e]
  simp

theorem full_in_twenty (capacity time : ℝ) (hc : 0 < capacity) :
    min capacity (0 + capacity / 20 * time) = capacity ↔ 20 ≤ time := by
  rw [min_eq_left_iff, zero_add]
  constructor <;> intro h <;> nlinarith

/-! ## 서로 다른 자원의 요구 -/

private theorem apart (s s' : Supply) (h : s.resource ≠ s'.resource) (t : Tank ℝ)
    (hu : s'.uses t = true) : s.uses t = false := by
  unfold Supply.uses at hu ⊢
  simp only [Bool.and_eq_true, beq_iff_eq] at hu
  have : (t.resource == s.resource) = false := by
    rw [hu.1.1]; simpa using fun e => h e.symm
  simp [this]

private theorem heldAt_other (s s' : Supply) (h : s.resource ≠ s'.resource) (q : ℝ)
    (tanks : List (Tank ℝ)) (r : Int) : s'.heldAt (s.draw q tanks) r = s'.heldAt tanks r := by
  rw [heldAt_eq, heldAt_eq, Supply.draw, List.map_map]
  refine congrArg _ (List.map_congr_left fun t _ => ?_)
  simp only [Function.comp, uses_drawTank, rank_drawTank]
  by_cases hu : s'.uses t = true
  · rw [draw_unused s q tanks t (apart s s' h t hu)]
  · simp [hu]

private theorem ranks_other (s s' : Supply) (q : ℝ) (tanks : List (Tank ℝ)) :
    s'.ranks (s.draw q tanks) = s'.ranks tanks := by
  unfold Supply.ranks Supply.draw
  have e : (s'.uses ∘ s.drawTank q tanks) = s'.uses := funext fun t => uses_drawTank _ _ _ _ _
  rw [List.filter_map, List.foldr_map, e]
  simp only [rank_drawTank]

private theorem stored_other (s s' : Supply) (h : s.resource ≠ s'.resource) (q : ℝ)
    (tanks : List (Tank ℝ)) : s'.stored (s.draw q tanks) = s'.stored tanks := by
  rw [stored_eq, stored_eq, Supply.draw, List.map_map]
  refine congrArg _ (List.map_congr_left fun t _ => ?_)
  simp only [Function.comp, uses_drawTank]
  by_cases hu : s'.uses t = true
  · rw [draw_unused s q tanks t (apart s s' h t hu)]
  · simp [hu]

private theorem drawTank_other (s s' : Supply) (h : s.resource ≠ s'.resource) (a b : ℝ)
    (tanks : List (Tank ℝ)) (t : Tank ℝ) :
    s'.drawTank b (s.draw a tanks) t = s'.drawTank b tanks t := by
  unfold Supply.drawTank
  rw [ranks_other, funext (heldAt_other s s' h a tanks)]

private theorem draw_comm_other (s s' : Supply) (h : s.resource ≠ s'.resource) (a b : ℝ)
    (tanks : List (Tank ℝ)) :
    s'.draw b (s.draw a tanks) = s.draw a (s'.draw b tanks) := by
  have key : ∀ t, s'.drawTank b (s.draw a tanks) (s.drawTank a tanks t) =
      s.drawTank a (s'.draw b tanks) (s'.drawTank b tanks t) := by
    intro t
    rw [drawTank_other s s' h, drawTank_other s' s h.symm]
    by_cases hu : s'.uses t = true
    · have hs := apart s s' h t hu
      rw [draw_unused s _ _ t hs, draw_unused s _ _ _ (by rw [uses_drawTank]; exact hs)]
    · have hs : s'.uses t = false := by simpa using hu
      rw [draw_unused s' _ _ t hs, draw_unused s' _ _ _ (by rw [uses_drawTank]; exact hs)]
  show (tanks.map _).map _ = (tanks.map _).map _
  rw [List.map_map, List.map_map]
  exact List.map_congr_left fun t _ => key t

private theorem draw_comm (s s' : Supply) (a b : ℝ) (ha : 0 ≤ a) (hb : 0 ≤ b)
    (tanks : List (Tank ℝ)) (h : s.resource = s'.resource → s.Matches s' tanks) :
    s'.draw b (s.draw a tanks) = s.draw a (s'.draw b tanks) := by
  by_cases e : s.resource = s'.resource
  · have m := h e
    rw [(draw_twice_matches s s' a b ha hb tanks m).1,
      (draw_twice_matches s' s b a hb ha tanks m.symm).1, add_comm, draw_matches s s' _ tanks m]
  · exact draw_comm_other s s' e a b tanks

/-- 같은 자원의 요구끼리 쓰는 탱크와 우선순위를 보는지가 같으면, 요구들의 차례가 달라도 남는 탱크가 같다. -/
private theorem draw_any_order (first second : List (Supply × ℝ)) (perm : first.Perm second)
    (tanks : List (Tank ℝ)) (h0 : ∀ e ∈ first, 0 ≤ e.2)
    (same : ∀ x ∈ first, ∀ y ∈ first, x.1.resource = y.1.resource → x.1.Matches y.1 tanks) :
    drawInTurn first tanks = drawInTurn second tanks := by
  induction perm generalizing tanks with
  | nil => rfl
  | cons e _ ih =>
    exact ih _ (fun x hx => h0 x (List.mem_cons_of_mem _ hx)) fun x hx y hy r =>
      matches_draw _ _ _ _ _ (same x (List.mem_cons_of_mem _ hx) y (List.mem_cons_of_mem _ hy) r)
  | swap x y rest =>
    show drawInTurn rest (x.1.draw x.2 (y.1.draw y.2 tanks)) =
      drawInTurn rest (y.1.draw y.2 (x.1.draw x.2 tanks))
    rw [draw_comm y.1 x.1 _ _ (h0 y (by simp)) (h0 x (by simp)) tanks
      (same y (by simp) x (by simp))]
  | trans a _ iha ihb =>
    rw [iha tanks h0 same]
    exact ihb tanks (fun e he => h0 e (a.mem_iff.2 he)) fun x hx y hy =>
      same x (a.mem_iff.2 hx) y (a.mem_iff.2 hy)

/-! ## 엔진 하나의 한 프레임 -/

/-- 추진제의 비율은 0보다 크고, 남기는 양과 태우려는 양은 0 이상이며, 추진제마다 자원이 다르다. -/
structure FedEngine.IsSound (u : FedEngine ℝ) : Prop where
  ratios : ∀ f ∈ u.feeds, 0 < f.ratio
  reserves : ∀ f ∈ u.feeds, 0 ≤ f.reserve
  units : 0 ≤ u.engine.unitsIn u.input (u.feeds.map (Feed.propellant [])) u.state
  resources : u.feeds.Pairwise fun f g => f.supply.resource ≠ g.supply.resource

/-- 추진제 `p`가 `q`가 되도록 나간 양이 0과 쓸 수 있는 양 사이에 있다. -/
private def Gives (p q : Propellant ℝ) : Prop := ∃ t, 0 ≤ t ∧ t ≤ p.available ∧ q = p.after t

private theorem available_eq (p : Propellant ℝ) : p.available = max 0 (p.stored - p.reserve) := by
  unfold Propellant.available; rw [greatest_eq, num_zero]

private theorem received_min (p : Propellant ℝ) (need : ℝ) :
    p.received need = min p.available need := least_eq _ _

private theorem available_nonneg (p : Propellant ℝ) : 0 ≤ p.available := by
  rw [available_eq]; exact le_max_left _ _

private theorem gives_received (p : Propellant ℝ) (need : ℝ) (h : 0 ≤ need) :
    Gives p (p.after (p.received need)) := by
  rw [received_min]
  exact ⟨_, le_min (available_nonneg p) h, min_le_left _ _, rfl⟩

private theorem gives_refl (ps : List (Propellant ℝ)) : List.Forall₂ Gives ps ps := by
  induction ps with
  | nil => exact .nil
  | cons p ps ih =>
    exact .cons ⟨0, le_rfl, available_nonneg p, by simp [Propellant.after]⟩ ih

private theorem limited_gives (units : ℝ) (hu : 0 ≤ units) (share : ℝ) (hs : 0 ≤ share)
    (ps : List (Propellant ℝ)) (hr : ∀ p ∈ ps, 0 < p.ratio) :
    List.Forall₂ Gives ps (drawLimitedFrom units share ps).remaining := by
  induction ps generalizing share with
  | nil => exact .nil
  | cons p ps ih =>
    have hp := hr p List.mem_cons_self
    have hn : 0 ≤ units * p.ratio := mul_nonneg hu hp.le
    refine .cons (gives_received p _ (mul_nonneg hn hs)) (ih _ ?_ fun q hq =>
      hr q (List.mem_cons_of_mem _ hq))
    split_ifs
    · refine div_nonneg ?_ hn
      rw [received_min]
      exact le_min (available_nonneg p) (mul_nonneg hn hs)
    · exact hs

private theorem draw_gives (isLimitedByLeast : Bool) (units : ℝ) (hu : 0 ≤ units)
    (ps : List (Propellant ℝ)) (hr : ∀ p ∈ ps, 0 < p.ratio) :
    List.Forall₂ Gives ps (draw isLimitedByLeast units ps).remaining := by
  cases isLimitedByLeast
  · show List.Forall₂ Gives ps ((ps.map _).map _)
    rw [List.map_map]
    refine List.forall₂_map_right_iff.2 (List.forall₂_same.2 fun p hp => ?_)
    exact gives_received p _ (mul_nonneg hu (hr p hp).le)
  · exact limited_gives units hu _ (by rw [num_one]; exact zero_le_one) ps hr

private theorem engine_gives (e : Engine ℝ) (i : EngineInput ℝ) (ps : List (Propellant ℝ))
    (s : EngineState ℝ) (hr : ∀ p ∈ ps, 0 < p.ratio) (hu : 0 ≤ e.unitsIn i ps s) :
    List.Forall₂ Gives ps (e.frame i ps s).propellants := by
  unfold Engine.frame
  dsimp only
  split_ifs <;> first | exact gives_refl _ | exact draw_gives _ _ hu _ hr

private theorem units_same (u : FedEngine ℝ) (tanks : List (Tank ℝ)) :
    u.engine.unitsIn u.input (u.feeds.map (Feed.propellant tanks)) u.state =
      u.engine.unitsIn u.input (u.feeds.map (Feed.propellant [])) u.state := by
  unfold Engine.unitsIn mixtureUnits mixtureDensity
  simp only [List.map_map]
  rfl

private theorem drawFeeds_cons (f : Feed ℝ) (feeds : List (Feed ℝ)) (t : ℝ) (taken : List ℝ)
    (tanks : List (Tank ℝ)) : drawFeeds (f :: feeds) (t :: taken) tanks =
      drawFeeds feeds taken (f.supply.draw t tanks) := rfl

private theorem drawFeeds_other (s : Supply) (feeds : List (Feed ℝ)) (taken : List ℝ)
    (h : ∀ f ∈ feeds, f.supply.resource ≠ s.resource) (tanks : List (Tank ℝ)) :
    s.stored (drawFeeds feeds taken tanks) = s.stored tanks := by
  induction feeds generalizing taken tanks with
  | nil => rfl
  | cons f feeds ih =>
    cases taken with
    | nil => rfl
    | cons t taken =>
      rw [drawFeeds_cons, ih _ (fun g hg => h g (List.mem_cons_of_mem _ hg)),
        stored_other _ _ (h f List.mem_cons_self)]

/-- 추진제마다 쓸 수 있는 양을 넘지 않게 요구하면, 저마다 요구한 만큼 줄어든다. -/
private theorem drawFeeds_stored (feeds : List (Feed ℝ)) (after : List (Propellant ℝ))
    (tanks : List (Tank ℝ)) (h : IsStocked tanks)
    (apartness : feeds.Pairwise fun f g => f.supply.resource ≠ g.supply.resource)
    (reserves : ∀ f ∈ feeds, 0 ≤ f.reserve)
    (gives : List.Forall₂ Gives (feeds.map (Feed.propellant tanks)) after) :
    feeds.map (fun f => f.supply.stored (drawFeeds feeds
      (List.zipWith (fun old new => old.stored - new.stored)
        (feeds.map (Feed.propellant tanks)) after) tanks)) = after.map (·.stored) := by
  induction feeds generalizing after tanks with
  | nil => cases gives; rfl
  | cons f feeds ih =>
    rw [List.map_cons] at gives
    obtain _ | ⟨⟨t, t0, t1, rfl⟩, gives⟩ := gives
    rename_i after
    have hp := List.pairwise_cons.1 apartness
    have hf : (Feed.propellant tanks f).stored = f.supply.stored tanks := rfl
    have hc : (Feed.propellant tanks f).stored - ((Feed.propellant tanks f).after t).stored = t := by
      show f.supply.stored tanks - (f.supply.stored tanks - t) = t
      ring
    have ht : t ≤ f.supply.stored tanks := by
      rw [available_eq] at t1
      refine t1.trans (max_le (stored_nonneg _ _ h) ?_)
      have := reserves f List.mem_cons_self
      show f.supply.stored tanks - f.reserve ≤ _
      linarith
    have same : feeds.map (Feed.propellant (f.supply.draw t tanks)) =
        feeds.map (Feed.propellant tanks) := List.map_congr_left fun g hg => by
      unfold Feed.propellant; rw [stored_other _ _ (hp.1 g hg)]
    have rest := ih after (f.supply.draw t tanks) (draw_stocked _ _ t0 _ h) hp.2
      (fun g hg => reserves g (List.mem_cons_of_mem _ hg)) (same ▸ gives)
    rw [same] at rest
    simp only [List.map_cons, List.zipWith_cons_cons, hc, drawFeeds_cons]
    rw [rest, drawFeeds_other _ _ _ fun g hg => (hp.1 g hg).symm, stored_draw _ _ t0 _ h,
      max_eq_right (by linarith)]
    rfl

/-- 엔진이 쓴 뒤 추진제마다 탱크에 남은 양은 추진 모델이 낸 남은 양이다. -/
theorem engine_leaves (u : FedEngine ℝ) (hu : u.IsSound) (tanks : List (Tank ℝ))
    (h : IsStocked tanks) :
    u.feeds.map (fun f => f.supply.stored (u.after tanks)) =
      (u.engine.frame u.input (u.feeds.map (Feed.propellant tanks)) u.state).propellants.map
        (·.stored) := by
  refine drawFeeds_stored _ _ tanks h hu.resources hu.reserves (engine_gives _ _ _ _ ?_ ?_)
  · intro p hp
    obtain ⟨f, hf, rfl⟩ := List.mem_map.1 hp
    exact hu.ratios f hf
  · rw [units_same]; exact hu.units

/-! ## 여러 엔진의 한 프레임 -/

private theorem request_eq (u : FedEngine ℝ) (f : Feed ℝ) : u.request f =
    if u.state.isIgnited = true ∧
        ¬ u.engine.flowMultiplier u.input.airDensity u.input.mach < u.engine.flameoutBar then
      u.engine.unitsIn u.input (u.feeds.map (Feed.propellant [])) u.state * f.ratio
    else 0 := by
  unfold FedEngine.request
  rw [lt_eq, num_zero]
  simp

private theorem request_nonneg (u : FedEngine ℝ) (hu : u.IsSound) (f : Feed ℝ) (hf : f ∈ u.feeds) :
    0 ≤ u.request f := by
  rw [request_eq]
  split_ifs
  exacts [mul_nonneg hu.units (hu.ratios f hf).le, le_rfl]

private theorem limited_all (units : ℝ) (hu : 0 < units) (ps : List (Propellant ℝ))
    (hr : ∀ p ∈ ps, 0 < p.ratio) (ha : ∀ p ∈ ps, units * p.ratio ≤ p.available) :
    (drawLimitedFrom units 1 ps).remaining = ps.map fun p => p.after (units * p.ratio) := by
  induction ps with
  | nil => rfl
  | cons p ps ih =>
    have hn : units * p.ratio ≠ 0 := (mul_pos hu (hr p List.mem_cons_self)).ne'
    have e : p.received (units * p.ratio) = units * p.ratio := by
      rw [received_min, min_eq_right (ha p List.mem_cons_self)]
    unfold drawLimitedFrom
    simp only [mul_one, e, div_self hn, lt_eq, lt_irrefl, decide_false, Bool.false_and,
      Bool.false_eq_true, ite_false, List.map_cons]
    rw [ih (fun q hq => hr q (List.mem_cons_of_mem _ hq))
      fun q hq => ha q (List.mem_cons_of_mem _ hq)]

private theorem draw_remaining (isLimitedByLeast : Bool) (units : ℝ) (hu : 0 < units)
    (ps : List (Propellant ℝ)) (hr : ∀ p ∈ ps, 0 < p.ratio)
    (ha : ∀ p ∈ ps, units * p.ratio ≤ p.available) :
    (draw isLimitedByLeast units ps).remaining = ps.map fun p => p.after (units * p.ratio) := by
  cases isLimitedByLeast
  · show (ps.map _).map _ = _
    rw [List.map_map]
    refine List.map_congr_left fun p hp => ?_
    simp only [Function.comp]
    rw [received_min, min_eq_right (ha p hp)]
  · show (drawLimitedFrom units _ ps).remaining = _
    rw [num_one]
    exact limited_all units hu ps hr ha

/-- 엔진의 요구에 남기는 양을 더해도 탱크에 든 양을 넘지 않는다. -/
private def IsFed (u : FedEngine ℝ) (tanks : List (Tank ℝ)) : Prop :=
  ∀ f ∈ u.feeds, u.request f + f.reserve ≤ f.supply.stored tanks

private theorem zip_taken (feeds : List (Feed ℝ)) (tanks : List (Tank ℝ)) (g : Feed ℝ → ℝ) :
    List.zipWith (fun old new : Propellant ℝ => old.stored - new.stored)
      (feeds.map (Feed.propellant tanks))
      (feeds.map fun f => (Feed.propellant tanks f).after (g f)) = feeds.map g := by
  induction feeds with
  | nil => rfl
  | cons f feeds ih =>
    simp only [List.map_cons, List.zipWith_cons_cons, ih]
    congr 1
    show f.supply.stored tanks - (f.supply.stored tanks - g f) = g f
    ring

private theorem zip_same (feeds : List (Feed ℝ)) (tanks : List (Tank ℝ)) :
    List.zipWith (fun old new : Propellant ℝ => old.stored - new.stored)
      (feeds.map (Feed.propellant tanks)) (feeds.map (Feed.propellant tanks)) =
      feeds.map fun _ => 0 := by
  induction feeds with
  | nil => rfl
  | cons f feeds ih => rw [List.map_cons, List.zipWith_cons_cons, ih, sub_self, List.map_cons]

private theorem isSame_iff (a b : ℝ) : isSame a b = true ↔ a = b := by
  unfold isSame
  rw [lt_eq, lt_eq]
  simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, not_lt]
  exact ⟨fun h => le_antisymm h.2 h.1, fun h => ⟨h.ge, h.le⟩⟩

/-- 요구를 모두 채우는 엔진의 한 프레임은 탱크에 든 양과 상관없다. -/
private theorem frame_fed (u : FedEngine ℝ) (hu : u.IsSound) (ht : u.engine.ignitionThreshold ≤ 1) :
    ∃ whole : FedFrame ℝ, whole.taken = u.feeds.map u.request ∧
      ∀ tanks, IsFed u tanks → u.frame tanks = whole := by
  by_cases hn : u.feeds = []
  · refine ⟨u.frame [], by simp [FedEngine.frame, hn], fun tanks _ => ?_⟩
    simp [FedEngine.frame, hn]
  let units := u.engine.unitsIn u.input (u.feeds.map (Feed.propellant [])) u.state
  let followed (isIgnited : Bool) : EngineState ℝ := { u.state with
    isIgnited
    requested := u.engine.requestedThrottle u.input u.state
    throttle := u.engine.throttleIn u.input u.state }
  let zero : ℝ := @OfNat.ofNat ℝ 0 (wholeLiteral 0)
  by_cases ig : u.state.isIgnited = true
  swap
  · refine ⟨⟨followed false, zero, zero, u.feeds.map u.request⟩, rfl, fun tanks _ => ?_⟩
    have e : u.feeds.map u.request = u.feeds.map fun _ => 0 :=
      List.map_congr_left fun f _ => by rw [request_eq]; simp [ig]
    rw [e, ← zip_same u.feeds tanks]
    unfold FedEngine.frame Engine.frame
    simp only [ig, Bool.not_false, ite_true]
    rfl
  by_cases mu : u.engine.flowMultiplier u.input.airDensity u.input.mach < u.engine.flameoutBar
  · refine ⟨⟨(followed true).flameOut, zero, zero, u.feeds.map u.request⟩, rfl, fun tanks _ => ?_⟩
    have e : u.feeds.map u.request = u.feeds.map fun _ => 0 :=
      List.map_congr_left fun f _ => by rw [request_eq]; simp [mu]
    rw [e, ← zip_same u.feeds tanks]
    unfold FedEngine.frame Engine.frame
    simp only [ig, Bool.not_true, Bool.false_eq_true, ite_false, lt_eq, mu, decide_true, ite_true]
    rfl
  have rq : ∀ f, u.request f = units * f.ratio := fun f => by
    rw [request_eq, ite_eq_left ⟨ig, mu⟩]
  by_cases z : units = 0
  · have z' : isSame units (@OfNat.ofNat ℝ 0 (wholeLiteral 0)) = true := by
      rw [num_zero, isSame_iff]; exact z
    refine ⟨⟨followed true, zero, zero, u.feeds.map u.request⟩, rfl, fun tanks _ => ?_⟩
    have e : u.feeds.map u.request = u.feeds.map fun _ => 0 :=
      List.map_congr_left fun f _ => by rw [rq, z, zero_mul]
    rw [e, ← zip_same u.feeds tanks]
    unfold FedEngine.frame Engine.frame
    simp only [ig, Bool.not_true, Bool.false_eq_true, ite_false, lt_eq, mu, decide_false,
      units_same u tanks]
    rw [ite_eq_left z']
  · have pos : 0 < units := lt_of_le_of_ne hu.units (Ne.symm z)
    have z' : ¬ isSame units (@OfNat.ofNat ℝ 0 (wholeLiteral 0)) = true := by
      rw [num_zero, isSame_iff]; exact z
    refine ⟨⟨{ followed true with isFlamedOut := false },
      u.engine.fullThrust u.input.pressure (followed true).throttle
        (u.engine.flowMultiplier u.input.airDensity u.input.mach) * 1,
      total (u.feeds.map fun f => units * f.ratio * f.density), u.feeds.map u.request⟩, rfl,
      fun tanks fed => ?_⟩
    have hr : ∀ p ∈ u.feeds.map (Feed.propellant tanks), 0 < p.ratio := by
      intro p hp
      obtain ⟨f, hf, rfl⟩ := List.mem_map.1 hp
      exact hu.ratios f hf
    have ha : ∀ p ∈ u.feeds.map (Feed.propellant tanks), units * p.ratio ≤ p.available := by
      intro p hp
      obtain ⟨f, hf, rfl⟩ := List.mem_map.1 hp
      have := fed f hf
      rw [rq] at this
      rw [available_eq]
      refine le_max_of_le_right ?_
      show units * f.ratio ≤ f.supply.stored tanks - f.reserve
      linarith
    have nd : ¬ isDeprived u.engine.ignitionThreshold units
        (u.feeds.map (Feed.propellant tanks)) = true := by
      rw [deprived_iff]
      rintro ⟨p, hp, lt⟩
      have a := ha p hp
      have b := mul_pos pos (hr p hp)
      nlinarith
    obtain ⟨sh, um⟩ := draw_all u.engine.isLimitedByLeast _ pos _ (by simpa using hn) hr ha
    have rm := draw_remaining u.engine.isLimitedByLeast _ pos _ hr ha
    have e : u.feeds.map u.request = u.feeds.map fun f => units * f.ratio :=
      List.map_congr_left fun f _ => rq f
    rw [e]
    unfold FedEngine.frame Engine.frame
    simp only [ig, Bool.not_true, Bool.false_eq_true, ite_false, lt_eq, mu, decide_false,
      units_same u tanks]
    rw [ite_eq_right z', ite_eq_right nd]
    simp only [units] at sh um rm ⊢
    simp only [sh, um, rm, List.map_map]
    exact congrArg (FedFrame.mk _ _ _) (zip_taken u.feeds tanks _)

private theorem taken_fed (u : FedEngine ℝ) (hu : u.IsSound) (ht : u.engine.ignitionThreshold ≤ 1)
    (tanks : List (Tank ℝ)) (fed : IsFed u tanks) :
    u.after tanks = (u.feeds.map fun f => (f.supply, u.request f)).foldl
      (fun left e => e.1.draw e.2 left) tanks := by
  obtain ⟨whole, a, b⟩ := frame_fed u hu ht
  unfold FedEngine.after drawFeeds
  rw [b tanks fed, a, List.zip_map_right, List.foldl_map, List.foldl_map]
  have : u.feeds.zip u.feeds = u.feeds.map fun f => (f, f) := by
    induction u.feeds with
    | nil => rfl
    | cons f feeds ih => simp [ih]
  rw [this, List.foldl_map]
  rfl

private noncomputable def demands (us : List (FedEngine ℝ)) : List (Supply × ℝ) :=
  us.flatMap fun u => u.feeds.map fun f => (f.supply, u.request f)

/-- 요구 `requests` 가운데 자원 `resource`의 합. -/
private noncomputable def sumFor (resource : String) (requests : List (Supply × ℝ)) : ℝ :=
  ((requests.filter fun e => e.1.resource == resource).map (·.2)).sum

private theorem sumFor_nonneg (resource : String) (requests : List (Supply × ℝ))
    (h : ∀ e ∈ requests, 0 ≤ e.2) : 0 ≤ sumFor resource requests := by
  refine List.sum_nonneg fun x hx => ?_
  obtain ⟨e, he, rfl⟩ := List.mem_map.1 hx
  exact h e (List.mem_of_mem_filter he)

/-- 넉넉한 탱크에서는 요구한 만큼 줄어든다. -/
private theorem stored_demands (s : Supply) (requests : List (Supply × ℝ))
    (h0 : ∀ e ∈ requests, 0 ≤ e.2) (tanks : List (Tank ℝ))
    (same : ∀ e ∈ requests, e.1.resource = s.resource → e.1.Matches s tanks)
    (h : IsStocked tanks) (enough : sumFor s.resource requests ≤ s.stored tanks) :
    IsStocked (drawInTurn requests tanks) ∧
      s.stored (drawInTurn requests tanks) = s.stored tanks - sumFor s.resource requests := by
  induction requests generalizing tanks with
  | nil => exact ⟨h, by simp [drawInTurn, sumFor]⟩
  | cons e rest ih =>
    have e0 := h0 e List.mem_cons_self
    have r0 := fun x hx => h0 x (List.mem_cons_of_mem _ hx)
    have hrest := sumFor_nonneg s.resource rest r0
    have st := draw_stocked e.1 e.2 e0 tanks h
    have next := ih r0 (e.1.draw e.2 tanks)
      (fun x hx r => matches_draw _ _ _ _ _ (same x (List.mem_cons_of_mem _ hx) r)) st
    show IsStocked (drawInTurn rest (e.1.draw e.2 tanks)) ∧
      s.stored (drawInTurn rest (e.1.draw e.2 tanks)) = _
    by_cases hs : e.1.resource = s.resource
    · have c : sumFor s.resource (e :: rest) = e.2 + sumFor s.resource rest := by
        simp [sumFor, hs]
      have q : s.stored (e.1.draw e.2 tanks) = s.stored tanks - e.2 := by
        rw [draw_matches _ _ _ _ (same e List.mem_cons_self hs), stored_draw s _ e0 tanks h,
          max_eq_right (by linarith)]
      rw [c] at enough ⊢
      rw [q] at next
      obtain ⟨a, b⟩ := next (by linarith)
      exact ⟨a, by rw [b]; ring⟩
    · have c : sumFor s.resource (e :: rest) = sumFor s.resource rest := by
        simp [sumFor, hs]
      rw [c] at enough ⊢
      rw [stored_other _ _ hs] at next
      exact next enough

private theorem requestOf_eq (u : FedEngine ℝ) (resource : String) :
    u.requestOf resource = sumFor resource (u.feeds.map fun f => (f.supply, u.request f)) := by
  unfold FedEngine.requestOf sumFor
  rw [total_eq, List.filter_map, List.map_map]
  rfl

private theorem sumFor_demands (resource : String) (us : List (FedEngine ℝ)) :
    sumFor resource (demands us) = (us.map (·.requestOf resource)).sum := by
  induction us with
  | nil => rfl
  | cons u us ih =>
    rw [List.map_cons, List.sum_cons, ← ih, requestOf_eq]
    simp [demands, sumFor, List.flatMap_cons, List.filter_append]

private theorem demands_nonneg (us : List (FedEngine ℝ)) (sound : ∀ u ∈ us, u.IsSound) :
    ∀ e ∈ demands us, 0 ≤ e.2 := by
  intro e he
  obtain ⟨u, hu, he⟩ := List.mem_flatMap.1 he
  obtain ⟨f, hf, rfl⟩ := List.mem_map.1 he
  exact request_nonneg u (sound u hu) f hf

private theorem requestOf_nonneg (u : FedEngine ℝ) (hu : u.IsSound) (resource : String) :
    0 ≤ u.requestOf resource := by
  rw [requestOf_eq]
  refine sumFor_nonneg _ _ fun e he => ?_
  obtain ⟨f, hf, rfl⟩ := List.mem_map.1 he
  exact request_nonneg u hu f hf

private theorem request_le (u : FedEngine ℝ) (hu : u.IsSound) (f : Feed ℝ) (hf : f ∈ u.feeds) :
    u.request f ≤ u.requestOf f.supply.resource := by
  unfold FedEngine.requestOf
  rw [total_eq]
  refine List.single_le_sum (fun x hx => ?_) _
    (List.mem_map_of_mem (List.mem_filter.2 ⟨hf, by simp⟩))
  obtain ⟨g, hg, rfl⟩ := List.mem_map.1 hx
  exact request_nonneg u hu g (List.mem_of_mem_filter hg)

/-- 같은 자원을 쓰는 엔진들은 `tanks`에서 쓰는 탱크와 우선순위를 보는지가 같다. -/
def ShareTanks (us : List (FedEngine ℝ)) (tanks : List (Tank ℝ)) : Prop :=
  ∀ u ∈ us, ∀ f ∈ u.feeds, ∀ v ∈ us, ∀ g ∈ v.feeds,
    f.supply.resource = g.supply.resource → f.supply.Matches g.supply tanks

/-- 자원마다 엔진들의 한 프레임 요구의 합에 어느 엔진이 남기는 양을 더해도 탱크에 든 양을 넘지 않는다. -/
def FillsAll (us : List (FedEngine ℝ)) (tanks : List (Tank ℝ)) : Prop :=
  ∀ u ∈ us, ∀ f ∈ u.feeds,
    (us.map (·.requestOf f.supply.resource)).sum + f.reserve ≤ f.supply.stored tanks

private theorem frames_fed (us : List (FedEngine ℝ)) (sound : ∀ u ∈ us, u.IsSound)
    (bars : ∀ u ∈ us, u.engine.ignitionThreshold ≤ 1) (tanks : List (Tank ℝ))
    (share : ShareTanks us tanks) (h : IsStocked tanks) (enough : FillsAll us tanks) :
    framesInOrder us tanks = (us.map (·.frame tanks), drawInTurn (demands us) tanks) := by
  induction us generalizing tanks with
  | nil => rfl
  | cons u us ih =>
    have su := sound u List.mem_cons_self
    have sus := fun v hv => sound v (List.mem_cons_of_mem u hv)
    have rest0 : ∀ resource, 0 ≤ (us.map (·.requestOf resource)).sum := fun resource =>
      List.sum_nonneg fun x hx => by
        obtain ⟨v, hv, rfl⟩ := List.mem_map.1 hx
        exact requestOf_nonneg v (sus v hv) resource
    have fed : IsFed u tanks := fun f hf => by
      have a := enough u List.mem_cons_self f hf
      rw [List.map_cons, List.sum_cons] at a
      linarith [request_le u su f hf, rest0 f.supply.resource]
    have after := taken_fed u su (bars u List.mem_cons_self) tanks fed
    have left : ∀ v ∈ us, ∀ g ∈ v.feeds, IsStocked (u.after tanks) ∧
        g.supply.stored (u.after tanks) =
          g.supply.stored tanks - u.requestOf g.supply.resource := by
      intro v hv g hg
      rw [after, requestOf_eq]
      refine stored_demands g.supply _ ?_ tanks ?_ h ?_
      · intro e he
        obtain ⟨f, hf, rfl⟩ := List.mem_map.1 he
        exact request_nonneg u su f hf
      · intro e he hs
        obtain ⟨f, hf, rfl⟩ := List.mem_map.1 he
        exact share u List.mem_cons_self f hf v (List.mem_cons_of_mem _ hv) g hg hs
      · have a := enough v (List.mem_cons_of_mem _ hv) g hg
        rw [List.map_cons, List.sum_cons] at a
        rw [← requestOf_eq]
        linarith [rest0 g.supply.resource, (sus v hv).reserves g hg]
    have stocked : IsStocked (u.after tanks) := by
      rw [after]
      have all : ∀ (requests : List (Supply × ℝ)), (∀ e ∈ requests, 0 ≤ e.2) → ∀ tanks,
          IsStocked tanks → IsStocked (drawInTurn requests tanks) := by
        intro requests
        induction requests with
        | nil => exact fun _ _ h => h
        | cons e rest ih =>
          intro h0 tanks h
          exact ih (fun x hx => h0 x (List.mem_cons_of_mem _ hx)) _
            (draw_stocked _ _ (h0 e List.mem_cons_self) _ h)
      refine all _ (fun e he => ?_) tanks h
      obtain ⟨f, hf, rfl⟩ := List.mem_map.1 he
      exact request_nonneg u su f hf
    have enough' : FillsAll us (u.after tanks) := fun v hv g hg => by
      have a := enough v (List.mem_cons_of_mem _ hv) g hg
      rw [List.map_cons, List.sum_cons] at a
      rw [(left v hv g hg).2]
      linarith
    have kept : ∀ (requests : List (Supply × ℝ)) (s s' : Supply) (tanks : List (Tank ℝ)),
        s.Matches s' tanks → s.Matches s' (drawInTurn requests tanks) := by
      intro requests s s'
      induction requests with
      | nil => exact fun _ m => m
      | cons e rest ih => exact fun tanks m => ih _ (matches_draw s s' e.1 e.2 tanks m)
    have share' : ShareTanks us (u.after tanks) := fun v hv f hf w hw g hg r => by
      rw [after]
      exact kept _ _ _ _
        (share v (List.mem_cons_of_mem _ hv) f hf w (List.mem_cons_of_mem _ hw) g hg r)
    have next := ih sus (fun v hv => bars v (List.mem_cons_of_mem _ hv))
      (u.after tanks) share' stocked enough'
    unfold framesInOrder
    rw [next]
    refine Prod.ext ?_ ?_
    · show _ :: _ = _ :: _
      congr 1
      refine List.map_congr_left fun v hv => ?_
      obtain ⟨whole, -, w⟩ := frame_fed v (sus v hv) (bars v (List.mem_cons_of_mem _ hv))
      have fv : ∀ tanks, FillsAll us tanks → IsFed v tanks := fun tanks en g hg => by
        have a := en v hv g hg
        have b := List.single_le_sum (l := us.map (·.requestOf g.supply.resource)) (fun x hx => by
          obtain ⟨w, hw, rfl⟩ := List.mem_map.1 hx
          exact requestOf_nonneg w (sus w hw) _) _ (List.mem_map_of_mem hv)
        linarith [request_le v (sus v hv) g hg]
      rw [w _ (fv _ enough'), w _ (fv _ fun x hx g hg => ?_)]
      have a := enough x (List.mem_cons_of_mem _ hx) g hg
      rw [List.map_cons, List.sum_cons] at a
      linarith [requestOf_nonneg u su g.supply.resource]
    · show drawInTurn (demands us) (u.after tanks) = drawInTurn (demands (u :: us)) tanks
      rw [after]
      unfold drawInTurn demands
      rw [List.flatMap_cons, List.foldl_append]

/-- 요구의 합에 남기는 양을 더해도 든 양을 넘지 않으면, 엔진들의 차례가 달라도 엔진마다의 결과와 남는 탱크가 같다. -/
theorem frames_any_order (us vs : List (FedEngine ℝ)) (perm : us.Perm vs)
    (sound : ∀ u ∈ us, u.IsSound) (bars : ∀ u ∈ us, u.engine.ignitionThreshold ≤ 1)
    (tanks : List (Tank ℝ)) (share : ShareTanks us tanks) (h : IsStocked tanks)
    (enough : FillsAll us tanks) :
    (framesInOrder us tanks).1 = us.map (·.frame tanks) ∧
      (framesInOrder vs tanks).1 = vs.map (·.frame tanks) ∧
      (∀ u ∈ us, (u.frame tanks).taken = u.feeds.map u.request) ∧
      (framesInOrder us tanks).2 = (framesInOrder vs tanks).2 := by
  have mem : ∀ v, v ∈ vs → v ∈ us := fun v => perm.mem_iff.2
  have b := frames_fed vs (fun v hv => sound v (mem v hv)) (fun v hv => bars v (mem v hv))
    tanks (fun v hv f hf w hw => share v (mem v hv) f hf w (mem w hw)) h fun v hv f hf => by
      rw [← (perm.map (·.requestOf f.supply.resource)).sum_eq]
      exact enough v (mem v hv) f hf
  rw [frames_fed us sound bars tanks share h enough, b]
  refine ⟨rfl, rfl, fun u hu => ?_, ?_⟩
  · obtain ⟨whole, a, w⟩ := frame_fed u (sound u hu) (bars u hu)
    rw [w tanks fun f hf => ?_, a]
    have a := enough u hu f hf
    have b := List.single_le_sum (l := us.map (·.requestOf f.supply.resource)) (fun x hx => by
      obtain ⟨w, hw, rfl⟩ := List.mem_map.1 hx
      exact requestOf_nonneg w (sound w hw) _) _ (List.mem_map_of_mem hu)
    linarith [request_le u (sound u hu) f hf]
  · refine draw_any_order _ _ (perm.flatMap_right _) tanks (demands_nonneg us sound) ?_
    intro x hx y hy
    obtain ⟨u, hu, hx⟩ := List.mem_flatMap.1 hx
    obtain ⟨f, hf, rfl⟩ := List.mem_map.1 hx
    obtain ⟨v, hv, hy⟩ := List.mem_flatMap.1 hy
    obtain ⟨g, hg, rfl⟩ := List.mem_map.1 hy
    exact share u hu f hf v hv g hg

/-! ## 질량 -/

private theorem craft_mass_eq (parts : List (Nat × ℝ)) (tanks : List (Tank ℝ))
    (once : (parts.map (·.1)).Nodup) (inside : ∀ t ∈ tanks, t.part ∈ parts.map (·.1)) :
    craftMass parts tanks =
      (parts.map (·.2)).sum + (tanks.map fun t => t.amount * t.density).sum := by
  have mass : ∀ p : Nat × ℝ, partMass tanks p.1 p.2 =
      p.2 + (tanks.map fun t => if t.part = p.1 then t.amount * t.density else 0).sum := by
    intro p
    unfold partMass
    rw [total_eq, sum_filter]
    simp
  unfold craftMass
  rw [total_eq, List.map_congr_left fun p _ => mass p, List.sum_map_add]
  congr 1
  clear mass
  induction tanks with
  | nil => simp
  | cons t tanks ih =>
    simp only [List.map_cons, List.sum_cons, List.sum_map_add]
    rw [ih fun u hu => inside u (List.mem_cons_of_mem _ hu)]
    congr 1
    have ht := inside t List.mem_cons_self
    clear ih inside
    induction parts with
    | nil => simp at ht
    | cons p parts ih =>
      rw [List.map_cons, List.nodup_cons] at once
      rw [List.map_cons, List.sum_cons]
      by_cases hp : t.part = p.1
      · have z : (parts.map fun q => if t.part = q.1 then t.amount * t.density else 0).sum = 0 := by
          refine List.sum_eq_zero fun x hx => ?_
          obtain ⟨q, hq, rfl⟩ := List.mem_map.1 hx
          refine ite_eq_right fun e => once.1 ?_
          rw [← hp, e]
          exact List.mem_map_of_mem hq
        rw [z]; simp [hp]
      · rw [ih once.2 ((List.mem_cons.1 ht).resolve_left hp)]; simp [hp]

private theorem fields_drawTank (s : Supply) (q : ℝ) (tanks : List (Tank ℝ)) (t : Tank ℝ) :
    (s.drawTank q tanks t).part = t.part ∧ (s.drawTank q tanks t).density = t.density := by
  unfold Supply.drawTank; split_ifs <;> exact ⟨rfl, rfl⟩

private theorem inside_draw (s : Supply) (q : ℝ) (parts : List (Nat × ℝ)) (tanks : List (Tank ℝ))
    (inside : ∀ t ∈ tanks, t.part ∈ parts.map (·.1)) :
    ∀ t ∈ s.draw q tanks, t.part ∈ parts.map (·.1) := by
  intro t ht
  obtain ⟨u, hu, rfl⟩ := List.mem_map.1 ht
  rw [(fields_drawTank s q tanks u).1]
  exact inside u hu

/-- 자원을 쓰면 기체의 질량은 받은 양 × 밀도만큼 준다. -/
theorem draw_lightens (s : Supply) (q : ℝ) (parts : List (Nat × ℝ)) (tanks : List (Tank ℝ))
    (once : (parts.map (·.1)).Nodup) (inside : ∀ t ∈ tanks, t.part ∈ parts.map (·.1)) (density : ℝ)
    (same : ∀ t ∈ tanks, s.uses t = true → t.density = density) :
    craftMass parts (s.draw q tanks) = craftMass parts tanks - s.received q tanks * density := by
  rw [craft_mass_eq parts tanks once inside,
    craft_mass_eq parts _ once (inside_draw s q parts tanks inside)]
  have e : (tanks.map fun t => t.amount * t.density - (s.drawTank q tanks t).amount * t.density).sum =
      s.received q tanks * density := by
    unfold Supply.received
    rw [total_eq, sum_filter, ← List.sum_map_mul_right]
    refine congrArg _ (List.map_congr_left fun t ht => ?_)
    by_cases hu : s.uses t = true
    · rw [ite_eq_left hu, same t ht hu]; ring
    · rw [ite_eq_right hu, draw_unused s q tanks t (by simpa using hu)]; ring
  rw [sum_sub] at e
  have f : ((s.draw q tanks).map fun t => t.amount * t.density).sum =
      (tanks.map fun t => (s.drawTank q tanks t).amount * t.density).sum := by
    rw [Supply.draw, List.map_map]
    exact congrArg _ (List.map_congr_left fun t _ => by
      simp only [Function.comp, (fields_drawTank s q tanks t).2])
  rw [f]
  linarith

private theorem gives_used (rest : ℝ) (before after : List (Propellant ℝ))
    (gives : List.Forall₂ Gives before after) :
    vesselMass rest before - vesselMass rest after =
      (List.zipWith (fun old new : Propellant ℝ => (old.stored - new.stored) * old.density)
        before after).sum := by
  unfold vesselMass
  rw [total_eq, total_eq]
  induction gives with
  | nil => simp
  | cons h _ ih =>
    obtain ⟨t, -, -, rfl⟩ := h
    simp only [List.map_cons, List.sum_cons, List.zipWith_cons_cons, ← ih, Propellant.after]
    ring

/-- 엔진의 한 프레임 뒤 기체의 질량은 엔진이 쓴 추진제의 질량만큼 준다. -/
theorem engine_lightens (u : FedEngine ℝ) (hu : u.IsSound) (parts : List (Nat × ℝ))
    (tanks : List (Tank ℝ)) (h : IsStocked tanks) (once : (parts.map (·.1)).Nodup)
    (inside : ∀ t ∈ tanks, t.part ∈ parts.map (·.1))
    (same : ∀ f ∈ u.feeds, ∀ t ∈ tanks, f.supply.uses t = true → t.density = f.density) :
    craftMass parts (u.after tanks) = craftMass parts tanks - (u.frame tanks).usedMass := by
  have gives := engine_gives u.engine u.input (u.feeds.map (Feed.propellant tanks)) u.state
    (fun p hp => by
      obtain ⟨f, hf, rfl⟩ := List.mem_map.1 hp
      exact hu.ratios f hf) (by rw [units_same]; exact hu.units)
  have used := gives_used 0 _ _ gives
  rw [engine_mass, sub_sub_cancel] at used
  rw [show (u.frame tanks).usedMass = _ from used]
  show craftMass parts (drawFeeds u.feeds (List.zipWith _ _ _) tanks) = _
  generalize (u.engine.frame u.input (u.feeds.map (Feed.propellant tanks)) u.state).propellants =
    after at gives
  obtain ⟨-, reserves, -, resources⟩ := hu
  clear used
  revert reserves resources gives same
  generalize u.feeds = feeds
  intro same gives reserves resources
  induction feeds generalizing after tanks with
  | nil => cases gives; simp [drawFeeds]
  | cons f feeds ih =>
    rw [List.map_cons] at gives
    obtain _ | ⟨⟨t, t0, t1, rfl⟩, gives⟩ := gives
    rename_i after
    have hp := List.pairwise_cons.1 resources
    have hc : (Feed.propellant tanks f).stored - ((Feed.propellant tanks f).after t).stored = t := by
      show f.supply.stored tanks - (f.supply.stored tanks - t) = t
      ring
    have ht : t ≤ f.supply.stored tanks := by
      rw [available_eq] at t1
      refine t1.trans (max_le (stored_nonneg _ _ h) ?_)
      have := reserves f List.mem_cons_self
      show f.supply.stored tanks - f.reserve ≤ _
      linarith
    have keep : feeds.map (Feed.propellant (f.supply.draw t tanks)) =
        feeds.map (Feed.propellant tanks) := List.map_congr_left fun g hg => by
      unfold Feed.propellant; rw [stored_other _ _ (hp.1 g hg)]
    have rest := ih (f.supply.draw t tanks) (draw_stocked _ _ t0 _ h)
      (inside_draw _ _ _ _ inside) after
      (fun g hg w hw uw => by
        obtain ⟨v, hv, rfl⟩ := List.mem_map.1 hw
        rw [uses_drawTank] at uw
        rw [(fields_drawTank _ _ _ v).2]
        exact same g (List.mem_cons_of_mem _ hg) v hv uw)
      (keep ▸ gives) (fun g hg => reserves g (List.mem_cons_of_mem _ hg)) hp.2
    rw [keep] at rest
    simp only [List.map_cons, List.zipWith_cons_cons, hc, drawFeeds_cons, List.sum_cons]
    rw [rest, draw_lightens _ _ _ _ once inside f.density fun w hw => same f List.mem_cons_self w hw,
      received_least _ _ t0 _ h, min_eq_left ht]
    show _ - t * f.density - _ = _ - (t * f.density + _)
    ring

/-! ## 배출 밸브 -/

private theorem num_hundred : @OfNat.ofNat ℝ 100 (wholeLiteral 100) = (100 : ℝ) := by
  show ((100 : ℕ) : ℝ) = 100
  norm_num

private theorem num_five : @OfNat.ofNat ℝ 5 (wholeLiteral 5) = (5 : ℝ) := by
  show ((5 : ℕ) : ℝ) = 5
  norm_num

private theorem vec_ext {a b : V3 ℝ} (hx : a.x = b.x) (hy : a.y = b.y) (hz : a.z = b.z) : a = b := by
  cases a; cases b; simp_all

private theorem smul_add_vec (c a : ℝ) (d f : V3 ℝ) : c • (a • d + f) = (c * a) • d + c • f :=
  vec_ext (by show c * (a * d.x + f.x) = c * a * d.x + c * f.x; ring)
    (by show c * (a * d.y + f.y) = c * a * d.y + c * f.y; ring)
    (by show c * (a * d.z + f.z) = c * a * d.z + c * f.z; ring)

private theorem smul_two (a b : ℝ) (d : V3 ℝ) : a • d + b • d = (a + b) • d :=
  vec_ext (by show a * d.x + b * d.x = (a + b) * d.x; ring)
    (by show a * d.y + b * d.y = (a + b) * d.y; ring)
    (by show a * d.z + b * d.z = (a + b) * d.z; ring)

private theorem smul_none (c : ℝ) (d : V3 ℝ) : c • (zeroVector : V3 ℝ) = (0 : ℝ) • d :=
  vec_ext (by show c * @OfNat.ofNat ℝ 0 (wholeLiteral 0) = 0 * d.x; rw [num_zero]; ring)
    (by show c * @OfNat.ofNat ℝ 0 (wholeLiteral 0) = 0 * d.y; rw [num_zero]; ring)
    (by show c * @OfNat.ofNat ℝ 0 (wholeLiteral 0) = 0 * d.z; rw [num_zero]; ring)

private theorem zero_vec (d : V3 ℝ) : (zeroVector : V3 ℝ) = (0 : ℝ) • d :=
  vec_ext (by show @OfNat.ofNat ℝ 0 (wholeLiteral 0) = 0 * d.x; rw [num_zero]; ring)
    (by show @OfNat.ofNat ℝ 0 (wholeLiteral 0) = 0 * d.y; rw [num_zero]; ring)
    (by show @OfNat.ofNat ℝ 0 (wholeLiteral 0) = 0 * d.z; rw [num_zero]; ring)

theorem stock_drainable_isp (r : DrainableResource ℝ) (h : r ∈ stockDrainables) : r.isp = 5 := by
  obtain ⟨k, -, rfl⟩ := List.mem_map.1 h
  exact num_five

private theorem supply_resource (v : DrainValve ℝ) (w : Plumbing) (r : DrainableResource ℝ) :
    (v.supply w r).resource = r.kind.name := by
  unfold DrainValve.supply
  split_ifs
  · rfl
  · cases r.kind.mode <;> rfl

private theorem uses_resource (v : DrainValve ℝ) (w : Plumbing) (r : DrainableResource ℝ)
    (t : Tank ℝ) (h : (v.supply w r).uses t = true) : t.resource = r.kind.name := by
  unfold Supply.uses at h
  simp only [Bool.and_eq_true, beq_iff_eq] at h
  rw [h.1.1, supply_resource]

private theorem parentCapacity_eq (v : DrainValve ℝ) (tanks : List (Tank ℝ))
    (r : DrainableResource ℝ) : v.parentCapacity tanks r =
      (tanks.map fun t => if t.part = v.parent ∧ t.resource = r.kind.name then t.capacity else 0).sum := by
  unfold DrainValve.parentCapacity
  rw [total_eq, sum_filter]
  simp

private theorem shape_drawTank (s : Supply) (q : ℝ) (tanks : List (Tank ℝ)) (t : Tank ℝ) :
    (s.drawTank q tanks t).resource = t.resource ∧
      (s.drawTank q tanks t).capacity = t.capacity := by
  unfold Supply.drawTank; split_ifs <;> exact ⟨rfl, rfl⟩

private theorem rate_eq (v : DrainValve ℝ) (tanks : List (Tank ℝ)) (r : DrainableResource ℝ) :
    v.rate tanks r = v.parentCapacity tanks r * v.percent / 100 := by
  unfold DrainValve.rate; rw [num_hundred]

private theorem rate_draw (v : DrainValve ℝ) (s : Supply) (q : ℝ) (tanks : List (Tank ℝ))
    (r : DrainableResource ℝ) : v.rate (s.draw q tanks) r = v.rate tanks r := by
  rw [rate_eq, rate_eq, parentCapacity_eq, parentCapacity_eq, Supply.draw, List.map_map]
  congr 3
  refine List.map_congr_left fun t _ => ?_
  simp only [Function.comp, (fields_drawTank s q tanks t).1, (shape_drawTank s q tanks t).1,
    (shape_drawTank s q tanks t).2]

/-- 탱크의 양과 용량이 0 이상이다. -/
def HasRoom (tanks : List (Tank ℝ)) : Prop := ∀ t ∈ tanks, 0 ≤ t.amount ∧ 0 ≤ t.capacity

private theorem HasRoom.stocked {tanks : List (Tank ℝ)} (h : HasRoom tanks) : IsStocked tanks :=
  fun t ht => (h t ht).1

private theorem draw_hasRoom (s : Supply) (q : ℝ) (hq : 0 ≤ q) (tanks : List (Tank ℝ))
    (h : HasRoom tanks) : HasRoom (s.draw q tanks) := by
  intro t ht
  refine ⟨draw_stocked s q hq tanks h.stocked t ht, ?_⟩
  obtain ⟨u, hu, rfl⟩ := List.mem_map.1 ht
  rw [(shape_drawTank s q tanks u).2]
  exact (h u hu).2

private theorem rate_nonneg (v : DrainValve ℝ) (hp : 0 ≤ v.percent) (tanks : List (Tank ℝ))
    (h : HasRoom tanks) (r : DrainableResource ℝ) : 0 ≤ v.rate tanks r := by
  rw [rate_eq, parentCapacity_eq]
  refine div_nonneg (mul_nonneg (List.sum_nonneg fun x hx => ?_) hp) (by norm_num)
  obtain ⟨t, ht, rfl⟩ := List.mem_map.1 hx
  split_ifs
  exacts [(h t ht).2, le_rfl]

private theorem request_on (v : DrainValve ℝ) (i : DrainInput ℝ) (on : i.isOn = true)
    (tanks : List (Tank ℝ)) (r : DrainableResource ℝ) :
    v.request i tanks r = v.rate tanks r * i.dt := by
  unfold DrainValve.request; rw [ite_eq_left on]

/-- 비추력이 모두 `isp`인 자원을 버린 프레임의 힘 × 프레임 길이는 `isp` × 표준 중력 × 줄어든 질량이다. -/
theorem drain_momentum (v : DrainValve ℝ) (w : Plumbing) (i : DrainInput ℝ) (isp : ℝ)
    (same : ∀ r ∈ v.chosen, r.isp = isp) (flies : i.isOnRails = false) (hd : 0 < i.dt)
    (parts : List (Nat × ℝ)) (tanks : List (Tank ℝ)) (once : (parts.map (·.1)).Nodup)
    (inside : ∀ t ∈ tanks, t.part ∈ parts.map (·.1))
    (dense : ∀ r ∈ v.chosen, ∀ t ∈ tanks, t.resource = r.kind.name → t.density = r.kind.density) :
    i.dt • (v.frame w i tanks).force =
      (isp * standardGravity * (craftMass parts tanks - craftMass parts (v.frame w i tanks).tanks)) •
        v.direction := by
  unfold DrainValve.frame
  revert same dense
  generalize v.chosen = rs
  intro same dense
  induction rs generalizing tanks with
  | nil =>
    show i.dt • (zeroVector : V3 ℝ) = _
    rw [smul_none _ v.direction]
    simp [DrainValve.frameFrom]
  | cons r rs ih =>
    have rest := ih ((v.supply w r).draw (v.request i tanks r) tanks) (inside_draw _ _ _ _ inside)
      (fun x hx => same x (List.mem_cons_of_mem _ hx)) (fun x hx t ht hn => by
        obtain ⟨u, hu, rfl⟩ := List.mem_map.1 ht
        rw [(shape_drawTank _ _ _ u).1] at hn
        rw [(fields_drawTank _ _ _ u).2]
        exact dense x (List.mem_cons_of_mem _ hx) u hu hn)
    have light := draw_lightens (v.supply w r) (v.request i tanks r) parts tanks once inside
      r.kind.density fun t ht hu =>
        dense r List.mem_cons_self t ht (uses_resource v w r t hu)
    simp only [DrainValve.frameFrom, flies, Bool.false_eq_true, ↓reduceIte]
    rw [smul_add_vec, rest, smul_two, light, same r List.mem_cons_self]
    congr 1
    field_simp
    ring

/-- 자원마다 탱크가 넉넉하면 밸브의 힘은 남은 양이나 프레임의 길이와 상관없다. -/
theorem drain_steady (v : DrainValve ℝ) (w : Plumbing) (i : DrainInput ℝ) (isp : ℝ)
    (same : ∀ r ∈ v.chosen, r.isp = isp) (on : i.isOn = true) (flies : i.isOnRails = false)
    (hd : 0 < i.dt) (hp : 0 ≤ v.percent) (once : (v.chosen.map (·.kind.name)).Nodup)
    (tanks : List (Tank ℝ)) (h : HasRoom tanks)
    (enough : ∀ r ∈ v.chosen, v.rate tanks r * i.dt ≤ (v.supply w r).stored tanks) :
    (v.frame w i tanks).force =
      (isp * standardGravity * (v.chosen.map fun r => v.rate tanks r * r.kind.density).sum) •
        v.direction := by
  unfold DrainValve.frame
  revert same once enough
  generalize v.chosen = rs
  intro same once enough
  induction rs generalizing tanks with
  | nil =>
    show (zeroVector : V3 ℝ) = _
    rw [zero_vec v.direction]
    simp
  | cons r rs ih =>
    rw [List.map_cons, List.nodup_cons] at once
    have hq := mul_nonneg (rate_nonneg v hp tanks h r) hd.le
    have apart : ∀ x ∈ rs, (v.supply w r).resource ≠ (v.supply w x).resource := fun x hx e => by
      rw [supply_resource, supply_resource] at e
      exact once.1 (e ▸ List.mem_map_of_mem (f := fun y : DrainableResource ℝ => y.kind.name) hx)
    have rest := ih ((v.supply w r).draw (v.rate tanks r * i.dt) tanks) (draw_hasRoom _ _ hq _ h)
      (fun x hx => same x (List.mem_cons_of_mem _ hx)) once.2 fun x hx => by
        rw [rate_draw, stored_other _ _ (apart x hx)]
        exact enough x (List.mem_cons_of_mem _ hx)
    simp only [rate_draw] at rest
    simp only [DrainValve.frameFrom, flies, Bool.false_eq_true, ↓reduceIte, request_on v i on]
    rw [rest, smul_two, received_least _ _ hq _ h.stocked,
      min_eq_left (enough r List.mem_cons_self), same r List.mem_cons_self, List.map_cons,
      List.sum_cons]
    congr 1
    field_simp

private theorem drain_keeps (v : DrainValve ℝ) (w : Plumbing) (i : DrainInput ℝ)
    (on : i.isOn = true) (hd : 0 ≤ i.dt) (hp : 0 ≤ v.percent) (rs : List (DrainableResource ℝ))
    (tanks : List (Tank ℝ)) (h : HasRoom tanks) :
    HasRoom (v.frameFrom w i rs tanks).tanks ∧
      (∀ x, v.rate (v.frameFrom w i rs tanks).tanks x = v.rate tanks x) ∧
      ∀ s : Supply, (∀ r ∈ rs, r.kind.name ≠ s.resource) →
        s.stored (v.frameFrom w i rs tanks).tanks = s.stored tanks := by
  induction rs generalizing tanks with
  | nil => exact ⟨h, fun _ => rfl, fun _ _ => rfl⟩
  | cons r rs ih =>
    have hq : 0 ≤ v.request i tanks r := by
      rw [request_on v i on]; exact mul_nonneg (rate_nonneg v hp tanks h r) hd
    obtain ⟨a, b, c⟩ := ih _ (draw_hasRoom (v.supply w r) _ hq _ h)
    refine ⟨a, fun x => (b x).trans (rate_draw v _ _ _ x), fun s hs => ?_⟩
    refine (c s fun x hx => hs x (List.mem_cons_of_mem _ hx)).trans (stored_other _ _ ?_ _ _)
    rw [supply_resource]; exact hs r List.mem_cons_self

private theorem drain_stored (v : DrainValve ℝ) (w : Plumbing) (i : DrainInput ℝ)
    (on : i.isOn = true) (hd : 0 ≤ i.dt) (hp : 0 ≤ v.percent) (rs : List (DrainableResource ℝ))
    (once : (rs.map (·.kind.name)).Nodup) (tanks : List (Tank ℝ)) (h : HasRoom tanks)
    (r : DrainableResource ℝ) (hr : r ∈ rs) :
    (v.supply w r).stored (v.frameFrom w i rs tanks).tanks =
      max 0 ((v.supply w r).stored tanks - v.rate tanks r * i.dt) := by
  induction rs generalizing tanks with
  | nil => simp at hr
  | cons x rs ih =>
    rw [List.map_cons, List.nodup_cons] at once
    have hq : 0 ≤ v.request i tanks x := by
      rw [request_on v i on]; exact mul_nonneg (rate_nonneg v hp tanks h x) hd
    have room := draw_hasRoom (v.supply w x) _ hq _ h
    rcases List.mem_cons.1 hr with rfl | hr
    · refine ((drain_keeps v w i on hd hp rs _ room).2.2 _ fun y hy e => ?_).trans ?_
      · rw [supply_resource] at e
        exact once.1 (e ▸ List.mem_map_of_mem (f := fun y : DrainableResource ℝ => y.kind.name) hy)
      · rw [stored_draw _ _ hq _ h.stocked, request_on v i on]
    · refine (ih once.2 _ room hr).trans ?_
      rw [rate_draw, stored_other]
      rw [supply_resource, supply_resource]
      exact fun e =>
        once.1 (e ▸ List.mem_map_of_mem (f := fun y : DrainableResource ℝ => y.kind.name) hr)

private theorem drain_over (v : DrainValve ℝ) (w : Plumbing) (hp : 0 ≤ v.percent)
    (once : (v.chosen.map (·.kind.name)).Nodup) (r : DrainableResource ℝ) (hr : r ∈ v.chosen)
    (inputs : List (DrainInput ℝ)) (on : ∀ i ∈ inputs, i.isOn = true ∧ 0 ≤ i.dt)
    (tanks : List (Tank ℝ)) (h : HasRoom tanks) :
    HasRoom (v.after w inputs tanks) ∧ (v.supply w r).stored (v.after w inputs tanks) =
      max 0 ((v.supply w r).stored tanks - v.rate tanks r * (inputs.map (·.dt)).sum) := by
  induction inputs generalizing tanks with
  | nil => exact ⟨h, by simp [DrainValve.after, stored_nonneg _ _ h.stocked]⟩
  | cons i inputs ih =>
    obtain ⟨hi, hd⟩ := on i List.mem_cons_self
    obtain ⟨room, rates, -⟩ := drain_keeps v w i hi hd hp v.chosen tanks h
    have rest := ih (fun x hx => on x (List.mem_cons_of_mem _ hx)) _ room
    refine ⟨rest.1, rest.2.trans ?_⟩
    have total0 : 0 ≤ v.rate tanks r * (inputs.map (·.dt)).sum :=
      mul_nonneg (rate_nonneg v hp tanks h r) (List.sum_nonneg fun x hx => by
        obtain ⟨j, hj, rfl⟩ := List.mem_map.1 hx
        exact (on j (List.mem_cons_of_mem _ hj)).2)
    rw [rates, drain_stored v w i hi hd hp v.chosen once tanks h r hr, List.map_cons,
      List.sum_cons, mul_add]
    rcases le_total ((v.supply w r).stored tanks - v.rate tanks r * i.dt) 0 with c | c
    · rw [max_eq_left c, max_eq_left (by linarith), max_eq_left (by linarith)]
    · rw [max_eq_right c, sub_sub]

/-- 켜진 밸브가 자원 `r`을 버릴 때 쓰는 탱크는 든 양 / 버리는 빠르기의 시간이 지났을 때, 그리고 그때부터만 모두 비어
있다. -/
theorem drain_empties_at (v : DrainValve ℝ) (w : Plumbing) (hp : 0 < v.percent)
    (once : (v.chosen.map (·.kind.name)).Nodup) (r : DrainableResource ℝ) (hr : r ∈ v.chosen)
    (inputs : List (DrainInput ℝ)) (on : ∀ i ∈ inputs, i.isOn = true ∧ 0 ≤ i.dt)
    (tanks : List (Tank ℝ)) (h : HasRoom tanks) (hc : 0 < v.parentCapacity tanks r) :
    (∀ t ∈ v.after w inputs tanks, (v.supply w r).uses t = true → t.amount = 0) ↔
      (v.supply w r).stored tanks / (v.parentCapacity tanks r * v.percent / 100) ≤
        (inputs.map (·.dt)).sum := by
  obtain ⟨room, left⟩ := drain_over v w hp.le once r hr inputs on tanks h
  have rate0 : 0 < v.parentCapacity tanks r * v.percent / 100 := by positivity
  rw [rate_eq] at left
  have none : (∀ t ∈ v.after w inputs tanks, (v.supply w r).uses t = true → t.amount = 0) ↔
      (v.supply w r).stored (v.after w inputs tanks) = 0 := by
    rw [stored_eq, sum_zero_iff _ fun x hx => ?_]
    · simp only [List.forall_mem_map, ite_eq_right_iff]
    · obtain ⟨t, ht, rfl⟩ := List.mem_map.1 hx
      split_ifs
      exacts [(room t ht).1, le_rfl]
  rw [none, left, max_eq_left_iff, sub_nonpos, div_le_iff₀ rate0, mul_comm]

/-- 밸브가 붙은 부품의 탱크만 쓰고 그 탱크가 가득 차 있었으면, 100 / 비율의 시간이 지났을 때 빈다. -/
theorem full_parent_empties_at (v : DrainValve ℝ) (w : Plumbing) (hp : 0 < v.percent)
    (once : (v.chosen.map (·.kind.name)).Nodup) (r : DrainableResource ℝ) (hr : r ∈ v.chosen)
    (inputs : List (DrainInput ℝ)) (on : ∀ i ∈ inputs, i.isOn = true ∧ 0 ≤ i.dt)
    (tanks : List (Tank ℝ)) (h : HasRoom tanks) (hc : 0 < v.parentCapacity tanks r)
    (alone : v.isParentOnly = true)
    (full : ∀ t ∈ tanks, t.part = v.parent → t.resource = r.kind.name →
      t.isLocked = false ∧ t.amount = t.capacity) :
    (∀ t ∈ v.after w inputs tanks, (v.supply w r).uses t = true → t.amount = 0) ↔
      100 / v.percent ≤ (inputs.map (·.dt)).sum := by
  rw [drain_empties_at v w hp once r hr inputs on tanks h hc]
  have all : (v.supply w r).stored tanks = v.parentCapacity tanks r := by
    rw [stored_eq, parentCapacity_eq]
    refine congrArg _ (List.map_congr_left fun t ht => ?_)
    simp only [Supply.uses, DrainValve.supply, alone, ↓reduceIte, FlowMode.supply,
      Bool.and_eq_true, beq_iff_eq, Bool.not_eq_true']
    by_cases e : t.part = v.parent ∧ t.resource = r.kind.name
    · obtain ⟨u, f⟩ := full t ht e.1 e.2
      rw [ite_eq_left ⟨⟨e.2, e.1⟩, u⟩, ite_eq_left e, f]
    · rw [ite_eq_right e, ite_eq_right fun a => e ⟨a.1.2, a.1.1⟩]
  rw [all, show v.parentCapacity tanks r / (v.parentCapacity tanks r * v.percent / 100) =
    100 / v.percent by field_simp]

end ResourceModel
