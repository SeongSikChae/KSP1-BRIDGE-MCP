module

public import Mathlib.Tactic
public import ResourceModel.Simulation
public import ResourceModel.Theorems

/-! 계산기의 모의 연소에 대한 정리. -/

@[expose] public section

namespace ResourceModel

open OrbitModel AeroModel PropulsionModel

/-! ## `ℝ`에서 본 연산 -/

private theorem num_zero : @OfNat.ofNat ℝ 0 (wholeLiteral 0) = (0 : ℝ) := Nat.cast_zero
private theorem lt_eq (a b : ℝ) : OrderedNum.lt a b = decide (a < b) := by
  rw [Bool.eq_iff_iff]; simp [OrderedNum.lt]
private theorem least_eq (a b : ℝ) : least a b = min a b := by
  unfold least
  rw [lt_eq]
  by_cases h : b < a
  · simp [h, h.le]
  · simp [h, not_lt.1 h]
private theorem total_eq (values : List ℝ) : total values = values.sum := by
  induction values with
  | nil => exact num_zero
  | cons a rest ih => rw [List.sum_cons, ← ih]; rfl
private theorem long_eq : (longBurn : ℝ) = 1000 := by
  show ((1000 : ℕ) : ℝ) = 1000; norm_num
private theorem longest_eq : (longestBurn : ℝ) = 100000 := by
  show ((100000 : ℕ) : ℝ) = 100000; norm_num

private theorem sum_split {β : Type} (f : β → ℝ) (p : β → Bool) (l : List β) :
    ((l.filter p).map f).sum + ((l.filter fun b => !p b).map f).sum = (l.map f).sum := by
  induction l with
  | nil => simp
  | cons b l ih =>
    cases h : p b <;> simp [h] <;> linarith

private theorem sum_le {β : Type} (f g : β → ℝ) (l : List β) (h : ∀ b ∈ l, f b ≤ g b) :
    (l.map f).sum ≤ (l.map g).sum := List.sum_le_sum h

private theorem all_eq {β : Type} (f g : β → ℝ) (l : List β) (h : ∀ b ∈ l, f b ≤ g b)
    (hs : (l.map g).sum ≤ (l.map f).sum) : ∀ b ∈ l, f b = g b := by
  induction l with
  | nil => simp
  | cons a l ih =>
    have ha := h a List.mem_cons_self
    have hl := sum_le f g l fun b hb => h b (List.mem_cons_of_mem _ hb)
    simp only [List.map_cons, List.sum_cons] at hs
    intro b hb
    rcases List.mem_cons.1 hb with rfl | hb
    · linarith
    · exact ih (fun b hb => h b (List.mem_cons_of_mem _ hb)) (by linarith) b hb

private theorem sum_nonpos (l : List ℝ) (h : ∀ x ∈ l, x ≤ 0) : l.sum ≤ 0 := by
  induction l with
  | nil => simp
  | cons a l ih =>
    rw [List.sum_cons]
    linarith [h a List.mem_cons_self, ih fun x hx => h x (List.mem_cons_of_mem _ hx)]

/-! ## 양만 줄어드는 탱크 -/

/-- 탱크마다 양만 줄어 `after`가 됐다. `kept`인 탱크는 그대로다. -/
def Lowered (kept : Tank ℝ → Prop) (tanks after : List (Tank ℝ)) : Prop :=
  ∃ change : Tank ℝ → Tank ℝ, after = tanks.map change ∧ ∀ t ∈ tanks,
    change t = { t with amount := (change t).amount } ∧ 0 ≤ (change t).amount ∧
      (change t).amount ≤ t.amount ∧ (kept t → change t = t)

private theorem lowered_refl (kept : Tank ℝ → Prop) (tanks : List (Tank ℝ)) (h : IsStocked tanks) :
    Lowered kept tanks tanks :=
  ⟨id, by simp, fun t ht => ⟨rfl, h t ht, le_refl _, fun _ => rfl⟩⟩

private theorem same_shape {a b : Tank ℝ} (h : b = { a with amount := b.amount }) (x : ℝ) :
    ({ b with amount := x } : Tank ℝ) = { a with amount := x } := by
  cases a; cases b; simp_all

private theorem lowered_trans {kept : Tank ℝ → Prop} {a b c : List (Tank ℝ)}
    (h : Lowered kept a b) (h' : Lowered kept b c) : Lowered kept a c := by
  obtain ⟨f, rfl, hf⟩ := h
  obtain ⟨g, rfl, hg⟩ := h'
  refine ⟨g ∘ f, by simp, fun t ht => ?_⟩
  obtain ⟨f1, f2, f3, f4⟩ := hf t ht
  obtain ⟨g1, g2, g3, g4⟩ := hg (f t) (List.mem_map_of_mem ht)
  refine ⟨?_, g2, g3.trans f3, fun hkt => ?_⟩
  · exact g1.trans (same_shape f1 _)
  · show g (f t) = t
    have e := f4 hkt
    rw [g4 (by rw [e]; exact hkt), e]

private theorem lowered_weaken {kept kept' : Tank ℝ → Prop} {a b : List (Tank ℝ)}
    (h : Lowered kept a b) (hk : ∀ t ∈ a, kept' t → kept t) : Lowered kept' a b := by
  obtain ⟨f, e, hf⟩ := h
  exact ⟨f, e, fun t ht => ⟨(hf t ht).1, (hf t ht).2.1, (hf t ht).2.2.1,
    fun h' => (hf t ht).2.2.2 (hk t ht h')⟩⟩

private theorem lowered_stocked {kept : Tank ℝ → Prop} {a b : List (Tank ℝ)}
    (h : Lowered kept a b) : IsStocked b := by
  obtain ⟨f, rfl, hf⟩ := h
  intro t ht
  obtain ⟨u, hu, rfl⟩ := List.mem_map.1 ht
  exact (hf u hu).2.1

private theorem lowered_mem {kept : Tank ℝ → Prop} {a b : List (Tank ℝ)} (h : Lowered kept a b)
    {t : Tank ℝ} (ht : t ∈ b) :
    ∃ u ∈ a, t = { u with amount := t.amount } ∧ t.amount ≤ u.amount := by
  obtain ⟨f, rfl, hf⟩ := h
  obtain ⟨u, hu, rfl⟩ := List.mem_map.1 ht
  exact ⟨u, hu, (hf u hu).1, (hf u hu).2.2.1⟩

private theorem draw_lowered (s : Supply) (q : ℝ) (hq : 0 ≤ q) (tanks : List (Tank ℝ))
    (h : IsStocked tanks) : Lowered (fun t => s.uses t = false) tanks (s.draw q tanks) := by
  refine ⟨s.drawTank q tanks, rfl, fun t ht => ⟨?_, (draw_between s q hq tanks h t ht).1,
    (draw_between s q hq tanks h t ht).2, draw_unused s q tanks t⟩⟩
  unfold Supply.drawTank
  split_ifs <;> rfl

private theorem stored_sum (s : Supply) (tanks : List (Tank ℝ)) :
    s.stored tanks = ((tanks.filter s.uses).map (·.amount)).sum := total_eq _

private theorem same_filled (p q : Tank ℝ → Bool) (tanks : List (Tank ℝ)) (h : IsStocked tanks)
    (e : ∀ t ∈ tanks, 0 < t.amount → p t = q t) :
    ((tanks.filter p).map (·.amount)).sum = ((tanks.filter q).map (·.amount)).sum := by
  induction tanks with
  | nil => rfl
  | cons t l ih =>
    have il := ih (fun t ht => h t (List.mem_cons_of_mem _ ht))
      fun t ht => e t (List.mem_cons_of_mem _ ht)
    rw [List.filter_cons, List.filter_cons]
    rcases (h t List.mem_cons_self).lt_or_eq with a | a
    · rw [e t List.mem_cons_self a]
      split_ifs
      · simp only [List.map_cons, List.sum_cons]; rw [il]
      · exact il
    · split_ifs <;> simpa [← a] using il

private theorem stored_nonneg' (s : Supply) (tanks : List (Tank ℝ)) (h : IsStocked tanks) :
    0 ≤ s.stored tanks := by
  rw [stored_sum]
  refine List.sum_nonneg fun x hx => ?_
  obtain ⟨t, ht, rfl⟩ := List.mem_map.1 hx
  exact h t (List.mem_filter.1 ht).1

private theorem stored_lowered {kept : Tank ℝ → Prop} (s : Supply) {a b : List (Tank ℝ)}
    (h : Lowered kept a b) : s.stored b ≤ s.stored a := by
  obtain ⟨f, rfl, hf⟩ := h
  rw [stored_sum, stored_sum]
  have key : ∀ l : List (Tank ℝ), (∀ t ∈ l, t ∈ a) →
      (((l.map f).filter s.uses).map (·.amount)).sum ≤ ((l.filter s.uses).map (·.amount)).sum := by
    intro l
    induction l with
    | nil => intro _; exact le_rfl
    | cons t l ih =>
      intro hl
      obtain ⟨e, -, le, -⟩ := hf t (hl t List.mem_cons_self)
      have hu : s.uses (f t) = s.uses t := by rw [e]; rfl
      have il := ih fun t ht => hl t (List.mem_cons_of_mem _ ht)
      rw [List.map_cons, List.filter_cons, List.filter_cons, hu]
      split_ifs
      · simp only [List.map_cons, List.sum_cons]; linarith
      · exact il
  exact key a fun _ h => h

private theorem stored_kept {kept : Tank ℝ → Prop} (s : Supply) {a b : List (Tank ℝ)}
    (h : Lowered kept a b) (hk : ∀ t ∈ a, 0 < t.amount → s.uses t = true → kept t) :
    s.stored b = s.stored a := by
  obtain ⟨f, rfl, hf⟩ := h
  rw [stored_sum, stored_sum]
  have key : ∀ l : List (Tank ℝ), (∀ t ∈ l, t ∈ a) →
      ((l.map f).filter s.uses).map (·.amount) = (l.filter s.uses).map (·.amount) := by
    intro l
    induction l with
    | nil => intro _; rfl
    | cons t l ih =>
      intro hl
      have ht := hl t List.mem_cons_self
      obtain ⟨e, low, high, k⟩ := hf t ht
      have hu : s.uses (f t) = s.uses t := by rw [e]; rfl
      have il := ih fun t ht => hl t (List.mem_cons_of_mem _ ht)
      rw [List.map_cons, List.filter_cons, List.filter_cons, hu]
      split_ifs with hc
      · rw [List.map_cons, List.map_cons, il]
        rcases lt_or_ge 0 t.amount with c | c
        · rw [k (hk t ht c hc)]
        · rw [show (f t).amount = t.amount by linarith]
      · exact il
  rw [key a fun _ h => h]

/-! ## 먼저 쓰는 탱크 -/

/-- `s`가 쓸 수 있는 탱크 가운데 `front`의 탱크를 나머지보다 먼저 쓴다. 빈 탱크는 보지 않는다. -/
def Supply.UsesFirst (s front : Supply) (tanks : List (Tank ℝ)) : Prop :=
  (∀ t ∈ tanks, 0 < t.amount → front.uses t = true → s.uses t = true) ∧
    ∀ t ∈ tanks, ∀ u ∈ tanks, 0 < t.amount → 0 < u.amount → front.uses t = true →
      s.uses u = true → front.uses u = false → s.rank u < s.rank t

private theorem usesFirst_self (s : Supply) (tanks : List (Tank ℝ)) : s.UsesFirst s tanks :=
  ⟨fun _ _ _ h => h, fun t _ u _ _ _ _ h h' => by rw [h] at h'; cases h'⟩

private theorem usesFirst_lowered {kept : Tank ℝ → Prop} {s front : Supply} {a b : List (Tank ℝ)}
    (h : Lowered kept a b) (hf : s.UsesFirst front a) : s.UsesFirst front b := by
  constructor
  · intro t ht a hu
    obtain ⟨t', ht', e, le⟩ := lowered_mem h ht
    rw [e] at hu ⊢; exact hf.1 t' ht' (a.trans_le le) hu
  · intro t ht u hu a a' h1 h2 h3
    obtain ⟨t', ht', e, le⟩ := lowered_mem h ht
    obtain ⟨u', hu', e', le'⟩ := lowered_mem h hu
    rw [e] at h1 ⊢; rw [e'] at h2 h3 ⊢
    exact hf.2 t' ht' u' hu' (a.trans_le le) (a'.trans_le le') h1 h2 h3

private theorem lowest_rank (s front : Supply) (tanks : List (Tank ℝ))
    (h : s.UsesFirst front tanks) : ∃ least : Int, ∀ t ∈ tanks, 0 < t.amount →
      front.uses t = (s.uses t && decide (least ≤ s.rank t)) := by
  suffices all : ∀ tanks : List (Tank ℝ), (∀ t ∈ tanks, front.uses t = true → s.uses t = true) →
      (∀ t ∈ tanks, ∀ u ∈ tanks, front.uses t = true → s.uses u = true → front.uses u = false →
        s.rank u < s.rank t) →
      ∃ least : Int, ∀ t ∈ tanks, front.uses t = (s.uses t && decide (least ≤ s.rank t)) by
    have filled : ∀ t ∈ tanks.filter fun t => decide (0 < t.amount), t ∈ tanks ∧ 0 < t.amount :=
      fun t ht => by simpa using ht
    obtain ⟨least, hl⟩ := all (tanks.filter fun t => decide (0 < t.amount))
      (fun t ht => h.1 t (filled t ht).1 (filled t ht).2)
      fun t ht u hu => h.2 t (filled t ht).1 u (filled u hu).1 (filled t ht).2 (filled u hu).2
    exact ⟨least, fun t ht a => hl t (List.mem_filter.2 ⟨ht, by simpa using a⟩)⟩
  intro tanks h1' h2'
  have h := And.intro h1' h2'
  have low : ∀ l : List (Tank ℝ), ∃ m : Int, (∀ t ∈ l, front.uses t = true → m ≤ s.rank t) ∧
      ((∃ t ∈ l, front.uses t = true ∧ m = s.rank t) ∨ ∀ t ∈ l, front.uses t = false) := by
    intro l
    induction l with
    | nil => exact ⟨0, by simp, .inr (by simp)⟩
    | cons a l ih =>
      obtain ⟨m, h1, h2⟩ := ih
      cases ha : front.uses a with
      | false =>
        refine ⟨m, ?_, ?_⟩
        · intro t ht hu
          rcases List.mem_cons.1 ht with rfl | ht
          · rw [ha] at hu; cases hu
          · exact h1 t ht hu
        · rcases h2 with ⟨t, ht, h⟩ | h2
          · exact .inl ⟨t, List.mem_cons_of_mem _ ht, h⟩
          · refine .inr fun t ht => ?_
            rcases List.mem_cons.1 ht with rfl | ht
            exacts [ha, h2 t ht]
      | true =>
        rcases h2 with ⟨t, ht, hu, e⟩ | h2
        · rcases le_total m (s.rank a) with c | c
          · refine ⟨m, fun x hx hu => ?_, .inl ⟨t, List.mem_cons_of_mem _ ht, hu, e⟩⟩
            rcases List.mem_cons.1 hx with rfl | hx
            exacts [c, h1 x hx hu]
          · refine ⟨s.rank a, fun x hx hu => ?_, .inl ⟨a, List.mem_cons_self, ha, rfl⟩⟩
            rcases List.mem_cons.1 hx with rfl | hx
            exacts [le_rfl, c.trans (h1 x hx hu)]
        · refine ⟨s.rank a, fun x hx hu => ?_, .inl ⟨a, List.mem_cons_self, ha, rfl⟩⟩
          rcases List.mem_cons.1 hx with rfl | hx
          · exact le_rfl
          · rw [h2 x hx] at hu; cases hu
  have high : ∀ l : List (Tank ℝ), ∃ m : Int, ∀ t ∈ l, s.rank t < m := by
    intro l
    induction l with
    | nil => exact ⟨0, by simp⟩
    | cons a l ih =>
      obtain ⟨m, hm⟩ := ih
      refine ⟨max m (s.rank a + 1), fun t ht => ?_⟩
      rcases List.mem_cons.1 ht with rfl | ht
      · exact lt_max_of_lt_right (by omega)
      · exact lt_max_of_lt_left (hm t ht)
  obtain ⟨m, h1, h2⟩ := low tanks
  rcases h2 with ⟨a, ha, hu, e⟩ | h2
  · refine ⟨m, fun t ht => ?_⟩
    cases hf : front.uses t with
    | true => simp [h.1 t ht hf, h1 t ht hf]
    | false =>
      cases hs : s.uses t with
      | false => simp
      | true =>
        have := h.2 a ha t ht hu hs hf
        simp; omega
  · obtain ⟨m, hm⟩ := high tanks
    refine ⟨m, fun t ht => ?_⟩
    have := hm t ht
    rw [h2 t ht]; simp; intro _; omega

private theorem heldFrom_front (s front : Supply) (tanks : List (Tank ℝ)) (least : Int)
    (hs : IsStocked tanks)
    (h : ∀ t ∈ tanks, 0 < t.amount → front.uses t = (s.uses t && decide (least ≤ s.rank t))) :
    s.heldFrom tanks least = front.stored tanks := by
  unfold Supply.heldFrom Supply.stored
  rw [total_eq, total_eq]
  exact same_filled _ _ tanks hs fun t ht a => (h t ht a).symm

private theorem front_le (s front : Supply) (tanks : List (Tank ℝ)) (h : IsStocked tanks)
    (hf : s.UsesFirst front tanks) : front.stored tanks ≤ s.stored tanks := by
  rw [stored_sum, stored_sum]
  have key : ∀ l : List (Tank ℝ), (∀ t ∈ l, t ∈ tanks) →
      ((l.filter front.uses).map (·.amount)).sum ≤ ((l.filter s.uses).map (·.amount)).sum := by
    intro l
    induction l with
    | nil => intro _; exact le_rfl
    | cons t l ih =>
      intro hl
      have ht := hl t List.mem_cons_self
      have il := ih fun t ht => hl t (List.mem_cons_of_mem _ ht)
      have h0 := h t ht
      rw [List.filter_cons, List.filter_cons]
      split_ifs with a b b
      · simp only [List.map_cons, List.sum_cons]; linarith
      · have : t.amount = 0 := le_antisymm (not_lt.1 fun c => b (hf.1 t ht c a)) h0
        simp only [List.map_cons, List.sum_cons, this]; linarith
      · simp only [List.map_cons, List.sum_cons]; linarith
      · exact il
  exact key tanks fun _ h => h

/-- 먼저 쓰는 탱크에 든 것보다 많이 요구하지 않으면 거기서만 줄고 나머지 탱크는 그대로다. -/
theorem draw_front (s front : Supply) (q : ℝ) (hq : 0 ≤ q) (tanks : List (Tank ℝ))
    (h : IsStocked tanks) (hf : s.UsesFirst front tanks) (enough : q ≤ front.stored tanks) :
    front.stored (s.draw q tanks) = front.stored tanks - q ∧
      Lowered (fun t => front.uses t = false) tanks (s.draw q tanks) := by
  have low := draw_lowered s q hq tanks h
  obtain ⟨least, hl⟩ := lowest_rank s front tanks hf
  have hl' : ∀ t ∈ s.draw q tanks, 0 < t.amount →
      front.uses t = (s.uses t && decide (least ≤ s.rank t)) := by
    intro t ht a
    obtain ⟨u, hu, e, le⟩ := lowered_mem low ht
    rw [e]; exact hl u hu (a.trans_le le)
  have after : front.stored (s.draw q tanks) = front.stored tanks - q := by
    rw [← heldFrom_front s front _ least (lowered_stocked low) hl',
      heldFrom_draw s q hq tanks h,
      heldFrom_front s front _ least h hl, max_eq_right (by linarith)]
  refine ⟨after, ?_⟩
  have whole : s.stored (s.draw q tanks) = s.stored tanks - q := by
    rw [stored_draw s q hq tanks h, max_eq_right]
    linarith [front_le s front tanks h hf]
  have low' := low
  obtain ⟨-, -, hc⟩ := low
  refine ⟨s.drawTank q tanks, rfl, fun t ht => ?_⟩
  have b := draw_between s q hq tanks h
  have fields : ∀ t, s.drawTank q tanks t = { t with amount := (s.drawTank q tanks t).amount } := by
    intro t; unfold Supply.drawTank; split_ifs <;> rfl
  refine ⟨fields t, (b t ht).1, (b t ht).2, fun hk => ?_⟩
  have uses : ∀ (r : Supply) t, r.uses (s.drawTank q tanks t) = r.uses t := by
    intro r t; rw [fields t]; rfl
  have sums : ∀ (p : Tank ℝ → Bool), (∀ t, p (s.drawTank q tanks t) = p t) →
      (((s.draw q tanks).filter p).map (·.amount)).sum =
        ((tanks.filter p).map fun t => (s.drawTank q tanks t).amount).sum := by
    intro p hp
    unfold Supply.draw
    rw [List.filter_map, List.map_map]
    have : (p ∘ s.drawTank q tanks) = p := funext hp
    rw [this]; rfl
  let p : Tank ℝ → Bool := fun t => s.uses t && !front.uses t
  have hp : ∀ t, p (s.drawTank q tanks t) = p t := fun t => by simp only [p, uses]
  have part : ∀ l : List (Tank ℝ), IsStocked l →
      (∀ t ∈ l, 0 < t.amount → front.uses t = true → s.uses t = true) →
      ((l.filter s.uses).map (·.amount)).sum =
        ((l.filter front.uses).map (·.amount)).sum + ((l.filter p).map (·.amount)).sum := by
    intro l
    induction l with
    | nil => intro _ _; simp
    | cons a l ih =>
      intro h0 hl
      have il := ih (fun t ht => h0 t (List.mem_cons_of_mem _ ht))
        fun t ht => hl t (List.mem_cons_of_mem _ ht)
      have ha := hl a List.mem_cons_self
      cases hs : s.uses a <;> cases hg : front.uses a
      · simp [hs, hg, p] at il ⊢; exact il
      · have : a.amount = 0 := le_antisymm
          (not_lt.1 fun c => by have := ha c hg; rw [hs] at this; cases this)
          (h0 a List.mem_cons_self)
        simp [hs, hg, p, this] at il ⊢; exact il
      · simp [hs, hg, p] at il ⊢; linarith
      · simp [hs, hg, p] at il ⊢; linarith
  have p0 := part tanks h hf.1
  have p1 := part (s.draw q tanks) (lowered_stocked low')
    (usesFirst_lowered (draw_lowered s q hq tanks h) hf).1
  rw [← stored_sum, ← stored_sum] at p0 p1
  rw [sums p hp] at p1
  cases hu : s.uses t with
  | false => exact draw_unused s q tanks t hu
  | true =>
    have same := all_eq (fun t => (s.drawTank q tanks t).amount) (·.amount) (tanks.filter p)
      (fun u hu => (b u (List.mem_filter.1 hu).1).2) (by linarith) t
      (List.mem_filter.2 ⟨ht, by simp [p, hu, hk]⟩)
    rw [fields t, same]

/-! ## 태운 질량 -/

/-- 탱크에 든 자원의 질량(t). -/
def fuelMass (tanks : List (Tank ℝ)) : ℝ := (tanks.map fun t => t.amount * t.density).sum

private theorem fuel_draw (s : Supply) (q density : ℝ) (tanks : List (Tank ℝ))
    (hd : ∀ t ∈ tanks, s.uses t = true → t.density = density) :
    fuelMass (s.draw q tanks) = fuelMass tanks - s.received q tanks * density := by
  unfold fuelMass Supply.received Supply.draw
  rw [total_eq]
  have key : ∀ l : List (Tank ℝ), (∀ t ∈ l, s.uses t = true → t.density = density) →
      ((l.map (s.drawTank q tanks)).map fun t => t.amount * t.density).sum =
        (l.map fun t => t.amount * t.density).sum -
          ((l.filter s.uses).map fun t => t.amount - (s.drawTank q tanks t).amount).sum *
            density := by
    intro l
    induction l with
    | nil => intro _; simp
    | cons a l ih =>
      intro hl
      have il := ih fun t ht => hl t (List.mem_cons_of_mem _ ht)
      have hdens : (s.drawTank q tanks a).density = a.density := by
        unfold Supply.drawTank; split_ifs <;> rfl
      cases hu : s.uses a with
      | true =>
        have := hl a List.mem_cons_self hu
        simp only [List.map_cons, List.sum_cons, List.filter_cons, hu, ite_true, il, hdens, this]
        ring
      | false =>
        have e := draw_unused s q tanks a hu
        simp only [List.map_cons, List.sum_cons, List.filter_cons, hu, il, e]
        simp only [Bool.false_eq_true, ite_false]
        ring
  exact key tanks hd

/-- 추진제마다 요구하는 양과 밀도가 음수가 아니고, 밀도가 쓰는 탱크의 것과 같다. -/
def IsSoundFeed (tanks : List (Tank ℝ)) (f : SimulatedFeed ℝ) : Prop :=
  0 ≤ f.rate ∧ 0 ≤ f.density ∧ ∀ t ∈ tanks, f.supply.uses t = true → t.density = f.density

private theorem sound_lowered {kept : Tank ℝ → Prop} {a b : List (Tank ℝ)} (h : Lowered kept a b)
    {f : SimulatedFeed ℝ} (hf : IsSoundFeed a f) : IsSoundFeed b f :=
  ⟨hf.1, hf.2.1, fun t ht hu => by
    obtain ⟨u, hu', e, le⟩ := lowered_mem h ht
    rw [e] at hu ⊢
    exact hf.2.2 u hu' hu⟩

private theorem draw_time_mass (number : Nat) (dt : ℝ) (hdt : 0 ≤ dt)
    (feeds : List (SimulatedFeed ℝ)) (tanks : List (Tank ℝ)) (h : IsStocked tanks)
    (hf : ∀ f ∈ feeds, IsSoundFeed tanks f) :
    0 ≤ (drawForTime number dt feeds tanks).usedMass ∧
      fuelMass (drawForTime number dt feeds tanks).tanks =
        fuelMass tanks - (drawForTime number dt feeds tanks).usedMass ∧
      Lowered (fun _ => False) tanks (drawForTime number dt feeds tanks).tanks := by
  induction feeds generalizing tanks with
  | nil =>
    refine ⟨(num_zero).ge, ?_, lowered_refl _ _ h⟩
    show fuelMass tanks = fuelMass tanks - _
    unfold drawForTime; rw [num_zero, sub_zero]
  | cons f rest ih =>
    obtain ⟨hr, hd, dense⟩ := hf f List.mem_cons_self
    have hq : 0 ≤ f.rate * dt := mul_nonneg hr hdt
    have low : Lowered (fun _ => False) tanks (f.supply.draw (f.rate * dt) tanks) :=
      lowered_weaken (draw_lowered f.supply _ hq tanks h) fun _ _ h => h.elim
    have fuel := fuel_draw f.supply (f.rate * dt) f.density tanks dense
    have got : 0 ≤ f.supply.received (f.rate * dt) tanks * f.density := by
      refine mul_nonneg ?_ hd
      rw [received_least f.supply _ hq tanks h]
      exact le_min hq (stored_nonneg' _ _ h)
    have next := ih (f.supply.draw (f.rate * dt) tanks) (lowered_stocked low)
      (fun g hg => sound_lowered low (hf g (List.mem_cons_of_mem _ hg)))
    unfold drawForTime
    dsimp only
    split_ifs
    · exact ⟨got, fuel, low⟩
    · refine ⟨add_nonneg got next.1, ?_, lowered_trans low next.2.2⟩
      rw [next.2.1, fuel]; ring

private theorem burn_mass (dt : ℝ) (hdt : 0 ≤ dt) (engines : List (SimulatedEngine ℝ))
    (tanks : List (Tank ℝ)) (h : IsStocked tanks)
    (hf : ∀ e ∈ engines, ∀ f ∈ e.feeds, IsSoundFeed tanks f) :
    0 ≤ (burnFromLast dt engines tanks).usedMass ∧
      fuelMass (burnFromLast dt engines tanks).tanks =
        fuelMass tanks - (burnFromLast dt engines tanks).usedMass ∧
      Lowered (fun _ => False) tanks (burnFromLast dt engines tanks).tanks := by
  induction engines with
  | nil =>
    refine ⟨(num_zero).ge, ?_, lowered_refl _ _ h⟩
    show fuelMass tanks = fuelMass tanks - _
    unfold burnFromLast; rw [num_zero, sub_zero]
  | cons e rest ih =>
    have later := ih fun g hg => hf g (List.mem_cons_of_mem _ hg)
    have own := draw_time_mass e.number dt hdt e.feeds (burnFromLast dt rest tanks).tanks
      (lowered_stocked later.2.2)
      (fun f hf' => sound_lowered later.2.2 (hf e List.mem_cons_self f hf'))
    unfold burnFromLast
    dsimp only
    refine ⟨add_nonneg later.1 own.1, ?_, lowered_trans later.2.2 own.2.2⟩
    rw [own.2.1, later.2.1]; ring

/-- 상태 `x`가 `s`에서 시작해 태운 만큼만 가벼워졌다. -/
private structure Lightened (s x : Burning ℝ) : Prop where
  engines : ∀ e ∈ x.engines, e ∈ s.engines
  low : Lowered (fun _ => False) s.tanks x.tanks
  mass : x.mass = s.mass - (fuelMass s.tanks - fuelMass x.tanks)
  least : x.mass ≤ s.mass
  falling : (s.mass :: x.segments.map (·.endMass)).Pairwise (· ≥ ·)
  last : ∀ g ∈ x.segments, x.mass ≤ g.endMass

private theorem lightened_next (s x : Burning ℝ) (bigStep : ℝ) (leaving : List Nat)
    (hf : ∀ e ∈ s.engines, ∀ f ∈ e.feeds, IsSoundFeed s.tanks f) (h : Lightened s x) :
    Lightened s (x.next bigStep leaving) := by
  have sound : ∀ e ∈ x.engines, ∀ f ∈ e.feeds, IsSoundFeed x.tanks f :=
    fun e he f hf' => sound_lowered h.low (hf e (h.engines e he) f hf')
  have b : 0 ≤ x.burn.usedMass ∧ fuelMass x.burn.tanks = fuelMass x.tanks - x.burn.usedMass ∧
      Lowered (fun _ => False) x.tanks x.burn.tanks := by
    unfold Burning.burn
    split_ifs with c
    · rw [lt_eq, num_zero] at c
      exact burn_mass _ (of_decide_eq_true c).le _ _ (lowered_stocked h.low) sound
    · refine ⟨num_zero.ge, ?_, lowered_refl _ _ (lowered_stocked h.low)⟩
      show fuelMass x.tanks = fuelMass x.tanks - _
      dsimp only
      rw [num_zero, sub_zero]
  have mass : (x.next bigStep leaving).mass = x.mass - x.burn.usedMass := rfl
  have tanks : (x.next bigStep leaving).tanks = x.burn.tanks := rfl
  have segs : (x.next bigStep leaving).segments = x.segments ∨
      (x.next bigStep leaving).segments = x.segments ++ [⟨x.engines, x.mass - x.burn.usedMass⟩] := by
    simp only [Burning.next]
    split_ifs
    · exact .inr rfl
    · exact .inl rfl
  refine ⟨fun e he => h.engines e ?_, tanks ▸ lowered_trans h.low b.2.2, ?_, ?_, ?_, ?_⟩
  · simp only [Burning.next] at he
    split_ifs at he
    · cases he
    · exact (List.mem_filter.1 he).1
  · rw [mass, tanks, b.2.1, h.mass]; ring
  · rw [mass]; linarith [h.least, b.1]
  · rcases segs with e | e
    · rw [e]; exact h.falling
    · rw [e, List.map_append, ← List.cons_append]
      refine List.pairwise_append.2 ⟨h.falling, by simp, fun a ha c hc => ?_⟩
      simp only [List.map_cons, List.map_nil, List.mem_singleton] at hc
      subst hc
      rcases List.mem_cons.1 ha with rfl | ha
      · show x.mass - x.burn.usedMass ≤ s.mass
        linarith [h.least, b.1]
      · obtain ⟨g, hg, rfl⟩ := List.mem_map.1 ha
        show x.mass - x.burn.usedMass ≤ g.endMass
        linarith [h.last g hg, b.1]
  · intro g hg
    rw [mass]
    rcases segs with e | e
    · rw [e] at hg; linarith [h.last g hg, b.1]
    · rw [e] at hg
      rcases List.mem_append.1 hg with hg | hg
      · linarith [h.last g hg, b.1]
      · rw [List.mem_singleton.1 hg]

private theorem lightened_run (s x : Burning ℝ) (bigStep : ℝ) (leaving : List Nat) (rounds : Nat)
    (hf : ∀ e ∈ s.engines, ∀ f ∈ e.feeds, IsSoundFeed s.tanks f) (h : Lightened s x) :
    Lightened s (x.run bigStep leaving rounds) := by
  induction rounds generalizing x with
  | zero => exact h
  | succ rounds ih =>
    unfold Burning.run
    split_ifs
    · exact h
    · exact ih _ (lightened_next s x bigStep leaving hf h)

private theorem dropped_low (parts : List (StagedPart ℝ)) (leaving : List (SimulatedEngine ℝ))
    (stage : Int) (tanks : List (Tank ℝ)) (h : IsStocked tanks) :
    Lowered (fun _ => False) tanks (emptyDropped parts leaving stage tanks) := by
  refine ⟨_, rfl, fun t ht => ?_⟩
  dsimp only
  split_ifs
  · exact ⟨rfl, num_zero.ge, by rw [num_zero]; exact h t ht, False.elim⟩
  · exact ⟨rfl, h t ht, le_rfl, False.elim⟩

/-- 계산기의 끝 질량은 시작 질량에서 탱크가 잃은 자원의 질량을 뺀 것이고, 구간의 끝 질량은 시작 질량부터 늘지 않는다. -/
theorem simulated_mass (c : SimulatedCraft ℝ) (setting : SimulationSetting ℝ) (stage : Int)
    (spent : List Nat) (tanks : List (Tank ℝ)) (h : IsStocked tanks)
    (hf : ∀ e ∈ c.enginesIn stage, ∀ f ∈ e.feeds, IsSoundFeed tanks f) :
    let r := c.simulate setting stage spent tanks
    r.endMass = r.startMass - (fuelMass r.loaded - fuelMass r.tanks) ∧
      Lowered (fun _ => False) r.loaded r.tanks ∧
      (r.startMass :: r.segments.map (·.endMass)).Pairwise (· ≥ ·) ∧
      ∀ g ∈ r.segments, r.endMass ≤ g.endMass := by
  dsimp only
  unfold SimulatedCraft.simulate
  dsimp only
  split_ifs
  · exact ⟨by simp, lowered_refl _ _ h, by simp, by simp⟩
  · let s := c.ignite setting stage spent tanks
    have low : Lowered (fun _ => False) tanks s.tanks := dropped_low _ _ _ _ h
    have sound : ∀ e ∈ s.engines, ∀ f ∈ e.feeds, IsSoundFeed s.tanks f := fun e he f hf' =>
      sound_lowered low (hf e (List.mem_filter.1 he).1 f hf')
    have start : Lightened s s := ⟨fun _ h => h, lowered_refl _ _ (lowered_stocked low),
      by ring, le_rfl, by simp [s, SimulatedCraft.ignite], by simp [s, SimulatedCraft.ignite]⟩
    have r := lightened_run s _ setting.bigStep ((firstToDrop s.engines).map (·.number))
      setting.rounds sound (lightened_next s s setting.bigStep
        ((firstToDrop s.engines).map (·.number)) sound start)
    exact ⟨r.mass, r.low, r.falling, r.last⟩

/-! ## 모자라는 엔진이 없는 연소 -/

/-- 엔진들이 받는 추진제. -/
def feedsOf (engines : List (SimulatedEngine ℝ)) : List (SimulatedFeed ℝ) := engines.flatMap (·.feeds)

/-- 엔진들이 1초에 쓰는 추진제의 질량(t/s). -/
def massFlow (engines : List (SimulatedEngine ℝ)) : ℝ :=
  ((feedsOf engines).map fun f => f.rate * f.density).sum

section Steady

variable {κ : Type} [DecidableEq κ]

/-- 묶음이 `k`인 추진제를 1초에 요구하는 양의 합. -/
private def load (key : SimulatedFeed ℝ → κ) (feeds : List (SimulatedFeed ℝ)) (k : κ) : ℝ :=
  ((feeds.filter fun f => decide (key f = k)).map (·.rate)).sum

private theorem load_cons (key : SimulatedFeed ℝ → κ) (f : SimulatedFeed ℝ)
    (feeds : List (SimulatedFeed ℝ)) (k : κ) :
    load key (f :: feeds) k = (if key f = k then f.rate else 0) + load key feeds k := by
  unfold load
  by_cases h : key f = k <;> simp [h]

private theorem load_append (key : SimulatedFeed ℝ → κ) (a b : List (SimulatedFeed ℝ)) (k : κ) :
    load key (a ++ b) k = load key a k + load key b k := by
  unfold load; simp

private theorem load_nonneg (key : SimulatedFeed ℝ → κ) (feeds : List (SimulatedFeed ℝ)) (k : κ)
    (h : ∀ f ∈ feeds, 0 < f.rate) : 0 ≤ load key feeds k := by
  unfold load
  refine List.sum_nonneg fun x hx => ?_
  obtain ⟨f, hf, rfl⟩ := List.mem_map.1 hx
  exact (h f (List.mem_filter.1 hf).1).le

private theorem rate_le_load (key : SimulatedFeed ℝ → κ) (feeds : List (SimulatedFeed ℝ))
    (h : ∀ f ∈ feeds, 0 < f.rate) (f : SimulatedFeed ℝ) (hf : f ∈ feeds) :
    f.rate ≤ load key feeds (key f) := by
  unfold load
  refine List.single_le_sum (fun x hx => ?_) _ (List.mem_map.2 ⟨f, by simp [hf], rfl⟩)
  obtain ⟨g, hg, rfl⟩ := List.mem_map.1 hx
  exact (h g (List.mem_filter.1 hg).1).le

/-- 추진제마다 묶음 `front (key f)`의 탱크를 먼저 쓰고, 묶음이 다른 추진제의 비지 않은 탱크는 쓰지 않는다. -/
private structure Grouped (all : List (SimulatedFeed ℝ)) (tanks : List (Tank ℝ))
    (key : SimulatedFeed ℝ → κ) (front : κ → Supply) : Prop where
  rate : ∀ f ∈ all, 0 < f.rate
  first : ∀ f ∈ all, f.supply.UsesFirst (front (key f)) tanks
  apart : ∀ f ∈ all, ∀ g ∈ all, key g ≠ key f → ∀ t ∈ tanks, 0 < t.amount →
    (front (key g)).uses t = true → f.supply.uses t = false

omit [DecidableEq κ] in
private theorem grouped_lowered {kept : Tank ℝ → Prop} {all : List (SimulatedFeed ℝ)}
    {a b : List (Tank ℝ)} {key : SimulatedFeed ℝ → κ} {front : κ → Supply} (h : Lowered kept a b)
    (g : Grouped all a key front) : Grouped all b key front :=
  ⟨g.rate, fun f hf => usesFirst_lowered h (g.first f hf), fun f hf k hk ne t ht a hu => by
    obtain ⟨u, hu', e, le⟩ := lowered_mem h ht
    rw [e] at hu ⊢
    exact g.apart f hf k hk ne u hu' (a.trans_le le) hu⟩

private theorem draw_time_full (all : List (SimulatedFeed ℝ)) (key : SimulatedFeed ℝ → κ)
    (front : κ → Supply) (number : Nat) (dt : ℝ) (hdt : 0 ≤ dt) (feeds : List (SimulatedFeed ℝ))
    (sub : ∀ f ∈ feeds, f ∈ all) (tanks : List (Tank ℝ)) (h : IsStocked tanks)
    (g : Grouped all tanks key front)
    (enough : ∀ f ∈ all, load key feeds (key f) * dt ≤ (front (key f)).stored tanks) :
    (drawForTime number dt feeds tanks).usedMass =
        (feeds.map fun f => f.rate * f.density).sum * dt ∧
      (drawForTime number dt feeds tanks).short = [] ∧
      Lowered (fun t => ∀ f ∈ all, (front (key f)).uses t = false) tanks
        (drawForTime number dt feeds tanks).tanks ∧
      ∀ f ∈ all, (front (key f)).stored (drawForTime number dt feeds tanks).tanks =
        (front (key f)).stored tanks - load key feeds (key f) * dt := by
  induction feeds generalizing tanks with
  | nil =>
    refine ⟨?_, rfl, lowered_refl _ _ h, fun f _ => ?_⟩
    · unfold drawForTime; dsimp only; rw [num_zero]; simp
    · show (front (key f)).stored tanks = _
      simp [load]
  | cons f rest ih =>
    have hf := sub f List.mem_cons_self
    have hrest := fun x hx => sub x (List.mem_cons_of_mem _ hx)
    have r0 : ∀ k, 0 ≤ load key rest k := fun k =>
      load_nonneg key rest k fun x hx => g.rate x (hrest x hx)
    have hq : 0 ≤ f.rate * dt := mul_nonneg (g.rate f hf).le hdt
    have q_le : f.rate * dt ≤ (front (key f)).stored tanks := by
      have := enough f hf
      rw [load_cons, ite_eq_left rfl] at this
      nlinarith [mul_nonneg (r0 (key f)) hdt]
    have q_le' := q_le.trans (front_le f.supply _ tanks h (g.first f hf))
    obtain ⟨after, low⟩ := draw_front f.supply (front (key f)) _ hq tanks h (g.first f hf) q_le
    have low' : Lowered (fun t => ∀ f ∈ all, (front (key f)).uses t = false) tanks
        (f.supply.draw (f.rate * dt) tanks) := lowered_weaken low fun t _ hk => hk f hf
    have others : ∀ x ∈ all, (front (key x)).stored (f.supply.draw (f.rate * dt) tanks) =
        (front (key x)).stored tanks - (if key f = key x then f.rate else 0) * dt := by
      intro x hx
      by_cases e : key f = key x
      · rw [ite_eq_left e, ← e]; exact after
      · rw [ite_eq_right e, zero_mul, sub_zero]
        exact stored_kept _ (draw_lowered f.supply _ hq tanks h) fun t ht a hu =>
          g.apart f hf x hx (Ne.symm e) t ht a hu
    have next := ih hrest (f.supply.draw (f.rate * dt) tanks) (lowered_stocked low)
      (grouped_lowered low g) (fun x hx => by
        have := enough x hx
        rw [load_cons, add_mul] at this
        rw [others x hx]; linarith)
    have got : f.supply.received (f.rate * dt) tanks = f.rate * dt := by
      rw [received_least f.supply _ hq tanks h, min_eq_left q_le']
    have fed : OrderedNum.lt (f.supply.stored tanks) (f.rate * dt) = false := by
      rw [lt_eq]; simp [q_le']
    unfold drawForTime
    dsimp only
    rw [fed]
    simp only [Bool.false_eq_true, ite_false]
    refine ⟨?_, next.2.1, lowered_trans low' next.2.2.1, fun x hx => ?_⟩
    · rw [next.1, got, List.map_cons, List.sum_cons]; ring
    · rw [next.2.2.2 x hx, others x hx, load_cons]; ring

private theorem burn_full (all : List (SimulatedFeed ℝ)) (key : SimulatedFeed ℝ → κ)
    (front : κ → Supply) (dt : ℝ) (hdt : 0 ≤ dt) (engines : List (SimulatedEngine ℝ))
    (sub : ∀ f ∈ feedsOf engines, f ∈ all) (tanks : List (Tank ℝ)) (h : IsStocked tanks)
    (g : Grouped all tanks key front)
    (enough : ∀ f ∈ all, load key (feedsOf engines) (key f) * dt ≤ (front (key f)).stored tanks) :
    (burnFromLast dt engines tanks).usedMass = massFlow engines * dt ∧
      (burnFromLast dt engines tanks).short = [] ∧
      Lowered (fun t => ∀ f ∈ all, (front (key f)).uses t = false) tanks
        (burnFromLast dt engines tanks).tanks ∧
      ∀ f ∈ all, (front (key f)).stored (burnFromLast dt engines tanks).tanks =
        (front (key f)).stored tanks - load key (feedsOf engines) (key f) * dt := by
  induction engines with
  | nil =>
    refine ⟨?_, rfl, lowered_refl _ _ h, fun f _ => ?_⟩
    · unfold burnFromLast massFlow; dsimp only; rw [num_zero]; simp [feedsOf]
    · show (front (key f)).stored tanks = _
      simp [load, feedsOf]
  | cons e rest ih =>
    have split : feedsOf (e :: rest) = e.feeds ++ feedsOf rest := rfl
    have own_sub : ∀ f ∈ e.feeds, f ∈ all := fun f hf => sub f (by
      rw [split]; exact List.mem_append_left _ hf)
    have rest_sub : ∀ f ∈ feedsOf rest, f ∈ all := fun f hf => sub f (by
      rw [split]; exact List.mem_append_right _ hf)
    have e0 : ∀ k, 0 ≤ load key e.feeds k := fun k =>
      load_nonneg key e.feeds k fun x hx => g.rate x (own_sub x hx)
    have later := ih rest_sub fun f hf => by
      have := enough f hf
      rw [split, load_append, add_mul] at this
      nlinarith [mul_nonneg (e0 (key f)) hdt]
    have own := draw_time_full all key front e.number dt hdt e.feeds own_sub
      (burnFromLast dt rest tanks).tanks (lowered_stocked later.2.2.1)
      (grouped_lowered later.2.2.1 g) fun f hf => by
        have := enough f hf
        rw [split, load_append, add_mul] at this
        rw [later.2.2.2 f hf]; linarith
    unfold burnFromLast
    dsimp only
    refine ⟨?_, by rw [own.2.1, later.2.1]; rfl, lowered_trans later.2.2.1 own.2.2.1,
      fun f hf => ?_⟩
    · rw [own.1, later.1]
      unfold massFlow
      rw [split, List.map_append, List.sum_append]; ring
    · rw [own.2.2.2 f hf, later.2.2.2 f hf, split, load_append]; ring

/-! ## 나아가는 시간 -/

private theorem fold_least {β : Type} (value : β → Option ℝ) (l : List β) (limit : ℝ)
    (step : β → ℝ → ℝ)
    (hs : ∀ b best, step b best = match value b with | some v => min best v | none => best) :
    (l.foldr step limit ≤ limit) ∧
      (∀ b ∈ l, ∀ v, value b = some v → l.foldr step limit ≤ v) ∧
      ∀ m, m ≤ limit → (∀ b ∈ l, ∀ v, value b = some v → m ≤ v) → m ≤ l.foldr step limit := by
  induction l with
  | nil => exact ⟨le_rfl, by simp, fun m h _ => h⟩
  | cons a l ih =>
    obtain ⟨h1, h2, h3⟩ := ih
    rw [List.foldr_cons, hs]
    cases hv : value a with
    | none =>
      refine ⟨h1, fun b hb v e => ?_, fun m hm h => h3 m hm fun b hb =>
        h b (List.mem_cons_of_mem _ hb)⟩
      rcases List.mem_cons.1 hb with rfl | hb
      · rw [hv] at e; cases e
      · exact h2 b hb v e
    | some w =>
      refine ⟨(min_le_left _ _).trans h1, fun b hb v e => ?_, fun m hm h => le_min
        (h3 m hm fun b hb => h b (List.mem_cons_of_mem _ hb)) (h a List.mem_cons_self w hv)⟩
      rcases List.mem_cons.1 hb with rfl | hb
      · rw [hv] at e; cases e; exact min_le_right _ _
      · exact (min_le_left _ _).trans (h2 b hb v e)

private theorem within_bounds (e : SimulatedEngine ℝ) (tanks : List (Tank ℝ)) (limit : ℝ) :
    (e.timeWithin tanks limit ≤ limit) ∧
      (∀ f ∈ e.feeds, 0 < f.rate → e.timeWithin tanks limit ≤ f.supply.stored tanks / f.rate) ∧
      ∀ m, m ≤ limit → (∀ f ∈ e.feeds, 0 < f.rate → m ≤ f.supply.stored tanks / f.rate) →
        m ≤ e.timeWithin tanks limit := by
  have h := fold_least (fun f : SimulatedFeed ℝ =>
    if 0 < f.rate then some (f.supply.stored tanks / f.rate) else none) e.feeds limit
    (fun f best =>
      if OrderedNum.lt 0 f.rate then least best (f.supply.stored tanks / f.rate) else best)
    (fun f best => by
      rw [lt_eq, least_eq]
      by_cases c : 0 < f.rate <;> simp [c])
  have e' : e.timeWithin tanks limit = e.feeds.foldr (fun f best =>
      if OrderedNum.lt 0 f.rate then least best (f.supply.stored tanks / f.rate) else best)
      limit := by
    unfold SimulatedEngine.timeWithin
    simp only [num_zero]
  rw [e']
  exact ⟨h.1, fun f hf c => h.2.1 f hf _ (ite_eq_left c), fun m hm k => h.2.2 m hm fun f hf v hv => by
    split_ifs at hv with c
    cases hv; exact k f hf c⟩

/-- 추진제만 볼 때 나아가는 시간. -/
private noncomputable def byFuel (s : Burning ℝ) : ℝ :=
  s.engines.foldr (fun e best => e.timeWithin s.tanks best) s.step

private theorem fuel_bounds (s : Burning ℝ) (h : ∀ f ∈ feedsOf s.engines, 0 < f.rate) :
    byFuel s ≤ s.step ∧
      (∀ f ∈ feedsOf s.engines, byFuel s ≤ f.supply.stored s.tanks / f.rate) ∧
      ∀ m, m ≤ s.step → (∀ f ∈ feedsOf s.engines, m ≤ f.supply.stored s.tanks / f.rate) →
        m ≤ byFuel s := by
  unfold byFuel
  have key : ∀ l : List (SimulatedEngine ℝ), (∀ f ∈ feedsOf l, 0 < f.rate) →
      l.foldr (fun e best => e.timeWithin s.tanks best) s.step ≤ s.step ∧
      (∀ f ∈ feedsOf l, l.foldr (fun e best => e.timeWithin s.tanks best) s.step ≤
        f.supply.stored s.tanks / f.rate) ∧
      ∀ m, m ≤ s.step → (∀ f ∈ feedsOf l, m ≤ f.supply.stored s.tanks / f.rate) →
        m ≤ l.foldr (fun e best => e.timeWithin s.tanks best) s.step := by
    intro l
    induction l with
    | nil => intro _; exact ⟨le_rfl, by simp [feedsOf], fun m h _ => h⟩
    | cons e l ih =>
      intro hl
      have split : feedsOf (e :: l) = e.feeds ++ feedsOf l := rfl
      rw [split] at hl ⊢
      obtain ⟨h1, h2, h3⟩ := ih fun f hf => hl f (List.mem_append_right _ hf)
      rw [List.foldr_cons]
      obtain ⟨w1, w2, w3⟩ := within_bounds e s.tanks
        (l.foldr (fun e best => e.timeWithin s.tanks best) s.step)
      refine ⟨w1.trans h1, fun f hf => ?_, fun m hm k => w3 m (h3 m hm fun f hf =>
        k f (List.mem_append_right _ hf)) fun f hf _ => k f (List.mem_append_left _ hf)⟩
      rcases List.mem_append.1 hf with hf' | hf'
      · exact w2 f hf' (hl f hf)
      · exact w1.trans (h2 f hf')
  exact key s.engines h

/-- 엔진 하나가 `dropFlow`에 보태는 양. -/
private noncomputable def dropShare (e : SimulatedEngine ℝ) : ℝ := flowFor e.current.thrust e.current.isp * e.limit

private theorem dropFlow_eq (s : Burning ℝ) : s.dropFlow =
    ((s.engines.filter fun e => s.dropTanks.any fun d => e.reaches d.part).map dropShare).sum :=
  total_eq _

private def dropMass (s : Burning ℝ) : ℝ := s.emptiedMass + (s.dropTanks.map (·.fuelMass)).sum

private theorem advance_eq (s : Burning ℝ) : s.advance =
    if s.dropTanks = [] ∨ s.dropFlow ≤ 0 then byFuel s
    else min (byFuel s) (dropMass s / s.dropFlow - s.time) := by
  unfold Burning.advance
  dsimp only
  rw [lt_eq, num_zero, least_eq, total_eq]
  simp [byFuel, dropMass, List.isEmpty_iff]

private theorem advance_ge (s : Burning ℝ) (h : ∀ f ∈ feedsOf s.engines, 0 < f.rate) (m : ℝ)
    (hm : m ≤ s.step) (hf : ∀ f ∈ feedsOf s.engines, m ≤ f.supply.stored s.tanks / f.rate)
    (hd : s.dropFlow * (s.time + m) ≤ dropMass s) : m ≤ s.advance := by
  have b := (fuel_bounds s h).2.2 m hm hf
  rw [advance_eq]
  split_ifs with c
  · exact b
  · push Not at c
    refine le_min b ?_
    have : s.time + m ≤ dropMass s / s.dropFlow := by
      rw [le_div_iff₀ c.2]; linarith
    linarith

private theorem advance_le (s : Burning ℝ) (h : ∀ f ∈ feedsOf s.engines, 0 < f.rate) :
    s.advance ≤ s.step ∧ ∀ f ∈ feedsOf s.engines, s.advance ≤ f.supply.stored s.tanks / f.rate := by
  have b := fuel_bounds s h
  rw [advance_eq]
  split_ifs
  · exact ⟨b.1, b.2.1⟩
  · exact ⟨(min_le_left _ _).trans b.1, fun f hf => (min_le_left _ _).trans (b.2.1 f hf)⟩

private theorem advance_le_drop (s : Burning ℝ) (h1 : s.dropTanks ≠ []) (h2 : 0 < s.dropFlow) :
    s.advance ≤ dropMass s / s.dropFlow - s.time := by
  rw [advance_eq, ite_eq_right (by push Not; exact ⟨h1, h2⟩)]
  exact min_le_right _ _

private theorem last_iff (e : SimulatedEngine ℝ) (tanks : List (Tank ℝ)) (step : ℝ) :
    e.isLastIn tanks step = true ↔ ∃ f ∈ e.feeds, f.supply.stored tanks ≤ f.rate * step := by
  unfold SimulatedEngine.isLastIn
  simp [lt_eq]

/-! ## 같은 엔진들이 이어서 타는 동안 -/

/-- 모의를 시작할 때 갖추는 것. -/
structure Burning.IsReady (s : Burning ℝ) : Prop where
  stocked : IsStocked s.tanks
  rate : ∀ f ∈ feedsOf s.engines, 0 < f.rate
  flow : ∀ e ∈ s.engines, 0 ≤ flowFor e.current.thrust e.current.isp * e.limit

/-- `s`에서 시작해 `T`초 동안 모자라는 엔진이 없다. -/
private structure Plan (s : Burning ℝ) (leaving : List Nat) (key : SimulatedFeed ℝ → κ)
    (front : κ → Supply) (T : ℝ) : Prop where
  ready : s.IsReady
  grouped : Grouped (feedsOf s.engines) s.tanks key front
  leaves : ∃ e ∈ s.engines, e.number ∈ leaving
  enough : ∀ f ∈ feedsOf s.engines,
    load key (feedsOf s.engines) (key f) * T ≤ (front (key f)).stored s.tanks
  drops : s.dropFlow * T ≤ (s.dropTanks.map (·.fuelMass)).sum
  time : s.time = 0
  emptied : s.emptiedMass = 0
  segments : s.segments = []
  spent : ∀ e ∈ s.engines, e.number ∉ s.spent
  step : 0 < s.step
  most : T ≤ longestBurn

/-- `s`의 엔진들이 모두 그대로 타고 있다. -/
private structure Going (s : Burning ℝ) (key : SimulatedFeed ℝ → κ) (front : κ → Supply)
    (x : Burning ℝ) : Prop where
  engines : x.engines = s.engines
  segments : x.segments = []
  spent : ∀ e ∈ s.engines, e.number ∉ x.spent
  low : Lowered (fun t => ∀ f ∈ feedsOf s.engines, (front (key f)).uses t = false) s.tanks x.tanks
  stored : ∀ f ∈ feedsOf s.engines, (front (key f)).stored x.tanks =
    (front (key f)).stored s.tanks - load key (feedsOf s.engines) (key f) * x.time
  mass : x.mass = s.mass - massFlow s.engines * x.time
  drops : ∀ d ∈ x.dropTanks, d ∈ s.dropTanks
  gone : ∀ d ∈ s.dropTanks, d ∈ x.dropTanks ∨ d.isEmpty x.tanks = true
  dropMass : dropMass x = dropMass s
  time : 0 ≤ x.time
  step : s.step ≤ x.step

omit [DecidableEq κ] in
private theorem flow_le (s x : Burning ℝ) (ready : s.IsReady) (he : x.engines = s.engines)
    (hd : ∀ d ∈ x.dropTanks, d ∈ s.dropTanks) : 0 ≤ x.dropFlow ∧ x.dropFlow ≤ s.dropFlow := by
  rw [dropFlow_eq, dropFlow_eq, he]
  have key : ∀ l : List (SimulatedEngine ℝ), (∀ e ∈ l, 0 ≤ dropShare e) →
      0 ≤ ((l.filter fun e => x.dropTanks.any fun d => e.reaches d.part).map dropShare).sum ∧
      ((l.filter fun e => x.dropTanks.any fun d => e.reaches d.part).map dropShare).sum ≤
        ((l.filter fun e => s.dropTanks.any fun d => e.reaches d.part).map dropShare).sum := by
    intro l
    induction l with
    | nil => intro _; simp
    | cons e l ih =>
      intro hl
      have he := hl e List.mem_cons_self
      obtain ⟨a, b⟩ := ih fun e he => hl e (List.mem_cons_of_mem _ he)
      rw [List.filter_cons, List.filter_cons]
      split_ifs with c1 c2 c2
      · simp only [List.map_cons, List.sum_cons]; constructor <;> linarith
      · obtain ⟨d, h1, h2⟩ := List.any_eq_true.1 c1
        exact absurd (List.any_eq_true.2 ⟨d, hd d h1, h2⟩) c2
      · simp only [List.map_cons, List.sum_cons]; constructor <;> linarith
      · exact ⟨a, b⟩
  exact key s.engines ready.flow

private theorem last_tank_map (change : Tank ℝ → Tank ℝ) (tanks : List (Tank ℝ)) (part : Nat)
    (h : ∀ t ∈ tanks, (change t).part = t.part) :
    ((tanks.map change).filter fun t => t.part == part).getLast? =
      ((tanks.filter fun t => t.part == part).getLast?).map change := by
  have : (tanks.map change).filter (fun t => t.part == part) =
      (tanks.filter fun t => t.part == part).map change := by
    rw [List.filter_map]
    congr 1
    exact List.filter_congr fun t ht => by simp [h t ht]
  rw [this, List.getLast?_map]

private theorem empty_iff (d : DropTank ℝ) (tanks : List (Tank ℝ)) :
    d.isEmpty tanks = true ↔ ∃ t, (tanks.filter fun t => t.part == d.part).getLast? = some t ∧
      d.resources.contains t.resource = true ∧ t.amount ≤ 0 := by
  unfold DropTank.isEmpty
  cases h : (tanks.filter fun t => t.part == d.part).getLast? with
  | none => simp
  | some t => simp [lt_eq, num_zero]

private theorem empty_lowered {kept : Tank ℝ → Prop} {a b : List (Tank ℝ)} (h : Lowered kept a b)
    (d : DropTank ℝ) (he : d.isEmpty a = true) : d.isEmpty b = true := by
  obtain ⟨f, rfl, hf⟩ := h
  rw [empty_iff] at he ⊢
  obtain ⟨t, h1, h2, h3⟩ := he
  have ht : t ∈ a := (List.mem_filter.1 (List.mem_of_getLast? h1)).1
  refine ⟨f t, ?_, ?_, (hf t ht).2.2.1.trans h3⟩
  · rw [last_tank_map f a d.part fun t ht => by rw [(hf t ht).1], h1]; rfl
  · rw [(hf t ht).1]; exact h2

private theorem firstDrop_some (engines : List (SimulatedEngine ℝ)) (h : engines ≠ []) :
    ∃ e ∈ engines, e.number ∈ (firstToDrop engines).map (·.number) := by
  have high : ∀ l : List (SimulatedEngine ℝ), l ≠ [] → ∃ e ∈ l, ∀ x ∈ l, x.dropsAt ≤ e.dropsAt := by
    intro l
    induction l with
    | nil => intro h; exact absurd rfl h
    | cons a l ih =>
      intro _
      by_cases hl : l = []
      · subst hl; exact ⟨a, by simp, by simp⟩
      · obtain ⟨e, he, hm⟩ := ih hl
        rcases le_total a.dropsAt e.dropsAt with c | c
        · refine ⟨e, List.mem_cons_of_mem _ he, fun x hx => ?_⟩
          rcases List.mem_cons.1 hx with rfl | hx
          exacts [c, hm x hx]
        · refine ⟨a, List.mem_cons_self, fun x hx => ?_⟩
          rcases List.mem_cons.1 hx with rfl | hx
          exacts [le_rfl, (hm x hx).trans c]
  obtain ⟨e, he, hm⟩ := high engines h
  exact ⟨e, he, List.mem_map.2 ⟨e, List.mem_filter.2 ⟨he, by simpa using hm⟩, rfl⟩⟩

variable {s x : Burning ℝ} {leaving : List Nat} {key : SimulatedFeed ℝ → κ} {front : κ → Supply}
  {T bigStep : ℝ}

private theorem going_start (p : Plan s leaving key front T) : Going s key front s :=
  ⟨rfl, p.segments, p.spent, lowered_refl _ _ p.ready.stocked, fun f _ => by rw [p.time]; ring,
    by rw [p.time]; ring, fun _ h => h, fun _ h => .inl h, rfl, p.time.ge, le_rfl⟩

private theorem going_left (p : Plan s leaving key front T) (g : Going s key front x)
    (f : SimulatedFeed ℝ) (hf : f ∈ feedsOf s.engines) :
    load key (feedsOf s.engines) (key f) * (T - x.time) ≤ (front (key f)).stored x.tanks := by
  rw [g.stored f hf]; linarith [p.enough f hf]

private theorem going_own (p : Plan s leaving key front T) (g : Going s key front x)
    (hT : x.time ≤ T) (f : SimulatedFeed ℝ) (hf : f ∈ feedsOf s.engines) :
    f.rate * (T - x.time) ≤ f.supply.stored x.tanks := by
  have a := going_left p g f hf
  have b := rate_le_load key (feedsOf s.engines) p.ready.rate f hf
  have c := front_le f.supply _ x.tanks (lowered_stocked g.low)
    (usesFirst_lowered g.low (p.grouped.first f hf))
  nlinarith [mul_le_mul_of_nonneg_right b (sub_nonneg.2 hT)]

private theorem going_advance (p : Plan s leaving key front T) (g : Going s key front x)
    (hT : x.time < T) : min x.step (T - x.time) ≤ x.advance ∧ x.advance ≤ x.step := by
  have rate : ∀ f ∈ feedsOf x.engines, 0 < f.rate := by rw [g.engines]; exact p.ready.rate
  refine ⟨advance_ge x rate _ (min_le_left _ _) (fun f hf => ?_) ?_, (advance_le x rate).1⟩
  · rw [g.engines] at hf
    refine (min_le_right _ _).trans ?_
    rw [le_div_iff₀ (p.ready.rate f hf)]
    linarith [going_own p g hT.le f hf]
  · have b := flow_le s x p.ready g.engines g.drops
    have m : x.time + min x.step (T - x.time) ≤ T := by linarith [min_le_right x.step (T - x.time)]
    rw [g.dropMass]
    unfold dropMass
    rw [p.emptied, zero_add]
    refine le_trans ?_ p.drops
    nlinarith [mul_le_mul_of_nonneg_left m b.1, mul_le_mul_of_nonneg_right b.2
      (g.time.trans hT.le)]

/-- `dt`초를 나아간 뒤. 구간을 끝내는지와 엔진이 남는지는 따로 본다. -/
private theorem going_burn (p : Plan s leaving key front T) (g : Going s key front x)
    (h0 : 0 < x.advance) (hT : x.time + x.advance ≤ T) :
    x.burn.short = [] ∧
      (x.next bigStep leaving).time = x.time + x.advance ∧
      (x.next bigStep leaving).mass =
        s.mass - massFlow s.engines * (x.time + x.advance) ∧
      Lowered (fun t => ∀ f ∈ feedsOf s.engines, (front (key f)).uses t = false) x.tanks
        x.burn.tanks ∧
      ∀ f ∈ feedsOf s.engines, (front (key f)).stored x.burn.tanks =
        (front (key f)).stored s.tanks -
          load key (feedsOf s.engines) (key f) * (x.time + x.advance) := by
  have e : x.burn = burnFromLast x.advance x.engines x.tanks := by
    unfold Burning.burn
    rw [lt_eq, num_zero]; simp [h0]
  have b := burn_full (feedsOf s.engines) key front x.advance h0.le x.engines
    (by rw [g.engines]; exact fun _ h => h) x.tanks (lowered_stocked g.low)
    (grouped_lowered g.low p.grouped) (fun f hf => by
      rw [g.engines]
      refine le_trans ?_ (going_left p g f hf)
      exact mul_le_mul_of_nonneg_left (by linarith) (load_nonneg _ _ _ p.ready.rate))
  rw [← e, g.engines] at b
  refine ⟨b.2.1, rfl, ?_, b.2.2.1, fun f hf => ?_⟩
  · show x.mass - x.burn.usedMass = _
    rw [b.1, g.mass]; ring
  · rw [b.2.2.2 f hf, g.stored f hf]; ring

private theorem going_next (p : Plan s leaving key front T) (g : Going s key front x)
    (hT : x.step < T - x.time) (hd : x.hasDropped = false) :
    Going s key front (x.next bigStep leaving) ∧
      (x.next bigStep leaving).time = x.time + x.step := by
  have pos := p.step.trans_le g.step
  have a : x.advance = x.step := by
    have := going_advance p g (by linarith)
    rw [min_eq_left hT.le] at this
    exact le_antisymm this.2 this.1
  obtain ⟨short, time, mass, low, stored⟩ := going_burn (bigStep := bigStep) p g
    (by rw [a]; exact pos) (by rw [a]; linarith)
  have none : ∀ e ∈ x.engines, e.isLastIn x.tanks x.step = false := by
    intro e he
    rw [Bool.eq_false_iff]
    intro c
    obtain ⟨f, hf, le⟩ := (last_iff e x.tanks x.step).1 c
    have hf' : f ∈ feedsOf s.engines := by
      rw [← g.engines]; exact List.mem_flatMap.2 ⟨e, he, hf⟩
    have := going_own p g (by linarith) f hf'
    nlinarith [mul_lt_mul_of_pos_left hT (p.ready.rate f hf')]
  have ended : x.ended leaving = [] := by
    unfold Burning.ended
    rw [lt_eq, num_zero, short, List.append_nil, List.filter_eq_nil_iff.2 (by simpa using none)]
    simp [a, pos]
  have spent : (x.next bigStep leaving).spent = x.spent := by
    show x.ended leaving ++ x.spent = _
    rw [ended]; rfl
  obtain ⟨e0, h0, l0⟩ := p.leaves
  have some : leaving.all x.spent.contains = false := by
    rw [Bool.eq_false_iff]
    intro c
    have := List.all_eq_true.1 c _ l0
    exact g.spent e0 h0 (by simpa using this)
  have engines : (x.next bigStep leaving).engines = s.engines := by
    show (if x.hasDropped || leaving.all (x.ended leaving ++ x.spent).contains then []
      else x.engines.filter fun e => !(x.ended leaving ++ x.spent).contains e.number) = _
    rw [hd, ended, List.nil_append, some]
    simp only [Bool.or_false, Bool.false_eq_true, ite_false]
    rw [g.engines]
    refine List.filter_eq_self.2 fun e he => ?_
    simpa using g.spent e he
  have segments : (x.next bigStep leaving).segments = [] := by
    show (if !(x.ended leaving).isEmpty || OrderedNum.lt x.advance x.step || x.hasDropped then
      x.segments ++ [⟨x.engines, x.mass - x.burn.usedMass⟩] else x.segments) = _
    rw [ended, hd, a, lt_eq]
    simp [g.segments]
  refine ⟨⟨engines, segments, by rw [spent]; exact g.spent, lowered_trans g.low low, fun f hf => ?_,
    ?_, fun d hd => g.drops d (List.mem_filter.1 hd).1, fun d hd => ?_, ?_, ?_, ?_⟩, by rw [time, a]⟩
  · rw [time]; exact stored f hf
  · rw [time]; exact mass
  · rcases g.gone d hd with h | h
    · cases c : d.isEmpty x.burn.tanks with
      | true => exact .inr c
      | false => exact .inl (List.mem_filter.2 ⟨h, by simp [c]⟩)
    · exact .inr (empty_lowered low d h)
  · rw [← g.dropMass]
    show x.emptiedMass + total _ + (x.keptDrops.map (·.fuelMass)).sum = _
    rw [total_eq]
    unfold dropMass Burning.keptDrops
    linarith [sum_split (fun d : DropTank ℝ => d.fuelMass)
      (fun d => d.isEmpty x.burn.tanks) x.dropTanks]
  · rw [time, a]; linarith [g.time]
  · show s.step ≤ if OrderedNum.lt longBurn (x.time + x.advance) && OrderedNum.lt x.step bigStep
      then bigStep else x.step
    split_ifs with c
    · rw [Bool.and_eq_true, lt_eq x.step] at c
      exact g.step.trans (of_decide_eq_true c.2).le
    · exact g.step

private theorem run_next (bigStep : ℝ) (leaving : List Nat) (x : Burning ℝ) (h : x.engines ≠ [])
    (ht : x.time < longestBurn) (n : Nat) :
    x.run bigStep leaving (n + 1) = (x.next bigStep leaving).run bigStep leaving n := by
  rw [Burning.run, lt_eq]
  simp [h, ht]

private theorem run_done (bigStep : ℝ) (leaving : List Nat) (x : Burning ℝ) (h : x.engines = [])
    (n : Nat) : x.run bigStep leaving n = x := by
  cases n with
  | zero => rfl
  | succ n => rw [Burning.run]; simp [h]

/-- 남은 시간이 간격 하나 안에 들 때까지 나아간다. -/
private theorem going_glide (p : Plan s leaving key front T) (h0 : 0 < T)
    (inv : Burning ℝ → Prop) (start : inv s)
    (hd : ∀ x, Going s key front x → inv x → x.step < T - x.time → x.hasDropped = false)
    (keep : ∀ x, Going s key front x → inv x → x.step < T - x.time →
      inv (x.next bigStep leaving)) :
    ∃ x j, Going s key front x ∧ inv x ∧ x.time < T ∧ T - x.time ≤ x.step ∧
      ∀ n, s.run bigStep leaving (j + n) = x.run bigStep leaving n := by
  have some : ∀ x, Going s key front x → x.engines ≠ [] := by
    intro x g c
    obtain ⟨e, he, -⟩ := p.leaves
    rw [← g.engines, c] at he; cases he
  have walk : ∀ (m : Nat) (x : Burning ℝ), Going s key front x → inv x → x.time < T →
      T - x.time ≤ m * s.step →
      ∃ y j, Going s key front y ∧ inv y ∧ y.time < T ∧ T - y.time ≤ y.step ∧
        ∀ n, x.run bigStep leaving (j + n) = y.run bigStep leaving n := by
    intro m
    induction m with
    | zero => intro x _ _ h1 h2; simp at h2; linarith
    | succ m ih =>
      intro x g i h1 h2
      by_cases c : T - x.time ≤ x.step
      · exact ⟨x, 0, g, i, h1, c, fun n => by rw [Nat.zero_add]⟩
      · push Not at c
        obtain ⟨g', t'⟩ := going_next (bigStep := bigStep) p g c (hd x g i c)
        obtain ⟨y, j, h⟩ := ih _ g' (keep x g i c) (by rw [t']; linarith) (by
          rw [t']; push_cast at h2; linarith [g.step])
        refine ⟨y, j + 1, h.1, h.2.1, h.2.2.1, h.2.2.2.1, fun n => ?_⟩
        rw [show j + 1 + n = (j + n) + 1 by omega,
          run_next bigStep leaving x (some x g) (h1.trans_le p.most), h.2.2.2.2 n]
  obtain ⟨m, hm⟩ := exists_nat_ge (T / s.step)
  exact walk m s (going_start p) start (by rw [p.time]; exact h0) (by
    rw [div_le_iff₀ p.step] at hm; rw [p.time]; linarith)

/-- 남은 시간만큼 나아가 `T`에 이른다. -/
private theorem going_end (p : Plan s leaving key front T) (g : Going s key front x)
    (hT : x.time < T) (last : T - x.time ≤ x.step) (ha : x.advance ≤ T - x.time) :
    x.advance = T - x.time ∧ (x.next bigStep leaving).time = T ∧
      (x.next bigStep leaving).mass = s.mass - massFlow s.engines * T ∧
      Lowered (fun t => ∀ f ∈ feedsOf s.engines, (front (key f)).uses t = false) s.tanks
        (x.next bigStep leaving).tanks ∧
      (∀ f ∈ feedsOf s.engines, (front (key f)).stored (x.next bigStep leaving).tanks =
        (front (key f)).stored s.tanks - load key (feedsOf s.engines) (key f) * T) ∧
      ((∀ n ∈ leaving, ∃ e ∈ s.engines, e.number = n) →
        (x.hasDropped = true ∨ ∀ e ∈ s.engines, e.isLastIn x.tanks x.step = true) →
        (x.next bigStep leaving).engines = [] ∧
          (x.next bigStep leaving).segments = [⟨s.engines, s.mass - massFlow s.engines * T⟩]) := by
  have a : x.advance = T - x.time := by
    have := (going_advance p g hT).1
    rw [min_eq_right last] at this
    exact le_antisymm ha this
  have pos : 0 < x.advance := by rw [a]; linarith
  obtain ⟨-, time, mass, low, stored⟩ := going_burn (bigStep := bigStep) p g pos (by rw [a]; linarith)
  have whole : x.time + x.advance = T := by rw [a]; ring
  rw [whole] at time mass stored
  refine ⟨a, time, mass, lowered_trans g.low low, stored, fun within fin => ?_⟩
  have ended : (∀ e ∈ s.engines, e.isLastIn x.tanks x.step = true) →
      ∀ e ∈ s.engines, e.number ∈ x.ended leaving := by
    intro h e he
    unfold Burning.ended
    rw [lt_eq, num_zero]
    simp only [pos, decide_true, ite_true]
    refine List.mem_append_left _ (List.mem_map.2 ⟨e, List.mem_filter.2 ⟨?_, h e he⟩, rfl⟩)
    rw [g.engines]; exact he
  constructor
  · show (if x.hasDropped || leaving.all (x.ended leaving ++ x.spent).contains then []
      else x.engines.filter fun e => !(x.ended leaving ++ x.spent).contains e.number) = _
    rcases fin with h | h
    · simp [h]
    · have : leaving.all (x.ended leaving ++ x.spent).contains = true := by
        refine List.all_eq_true.2 fun n hn => ?_
        obtain ⟨e, he, rfl⟩ := within n hn
        simpa using Or.inl (ended h e he)
      simp [this]
  · show (if !(x.ended leaving).isEmpty || OrderedNum.lt x.advance x.step || x.hasDropped then
      x.segments ++ [⟨x.engines, (x.next bigStep leaving).mass⟩] else x.segments) = _
    rw [mass, g.segments, g.engines]
    have : (!(x.ended leaving).isEmpty || OrderedNum.lt x.advance x.step || x.hasDropped) = true := by
      rcases fin with h | h
      · simp [h]
      · obtain ⟨e, he, -⟩ := p.leaves
        have := ended h e he
        have : (x.ended leaving).isEmpty = false := by
          rw [Bool.eq_false_iff]; intro c
          rw [List.isEmpty_iff.1 c] at this; cases this
        simp [this]
    simp [this]

private theorem front_dry {kept : Tank ℝ → Prop} {y : List (Tank ℝ)} (low : Lowered kept s.tanks y)
    (r : Supply) (on : ∀ t ∈ s.tanks, 0 < t.amount → r.uses t = true → ∃ d ∈ s.dropTanks,
      (s.tanks.filter fun u => u.part == d.part).getLast? = some t)
    (dry : ∀ d ∈ s.dropTanks, d.isEmpty y = true) : r.stored y ≤ 0 := by
  obtain ⟨f, rfl, hf⟩ := low
  rw [stored_sum]
  refine sum_nonpos _ fun a ha => ?_
  obtain ⟨u, hu, rfl⟩ := List.mem_map.1 ha
  obtain ⟨hu, uses⟩ := List.mem_filter.1 hu
  obtain ⟨t, ht, rfl⟩ := List.mem_map.1 hu
  have e := (hf t ht).1
  rcases le_or_gt t.amount 0 with c | c
  · exact (hf t ht).2.2.1.trans c
  obtain ⟨d, hd, hl⟩ := on t ht c (by rw [e] at uses; exact uses)
  obtain ⟨v, h1, -, h3⟩ := (empty_iff d _).1 (dry d hd)
  rw [last_tank_map f s.tanks d.part fun t ht => by rw [(hf t ht).1], hl] at h1
  cases h1; exact h3

private theorem load_pos (p : Plan s leaving key front T) (f : SimulatedFeed ℝ)
    (hf : f ∈ feedsOf s.engines) : 0 < load key (feedsOf s.engines) (key f) :=
  (p.ready.rate f hf).trans_le (rate_le_load key _ p.ready.rate f hf)

private theorem still_drops (p : Plan s leaving key front T) (g : Going s key front x)
    (hT : x.step < T - x.time)
    (on : s.dropTanks = [] ∨ ∃ f ∈ feedsOf s.engines, ∀ t ∈ s.tanks, 0 < t.amount →
      (front (key f)).uses t = true → ∃ d ∈ s.dropTanks,
        (s.tanks.filter fun u => u.part == d.part).getLast? = some t) :
    x.hasDropped = false := by
  have pos := p.step.trans_le g.step
  rw [Bool.eq_false_iff]
  intro c
  unfold Burning.hasDropped at c
  rw [Bool.and_eq_true, List.isEmpty_iff] at c
  rcases on with on | ⟨f, hf, on⟩
  · have : x.dropTanks = [] := List.eq_nil_iff_forall_not_mem.2 fun d hd => by
      have := g.drops d hd; rw [on] at this; cases this
    simp [this] at c
  · have a := going_advance p g (by linarith)
    rw [min_eq_left hT.le] at a
    have a' : x.advance = x.step := le_antisymm a.2 a.1
    obtain ⟨-, -, -, low, stored⟩ := going_burn (bigStep := (0 : ℝ)) p g (by rw [a']; exact pos)
      (by rw [a']; linarith)
    have dry := front_dry (lowered_trans g.low low) (front (key f)) on fun d hd => by
      rcases g.gone d hd with h | h
      · have := List.filter_eq_nil_iff.1 c.2 d h
        simpa using this
      · exact empty_lowered low d h
    rw [stored f hf, a'] at dry
    nlinarith [p.enough f hf, load_pos p f hf, mul_pos (load_pos p f hf)
      (sub_pos.2 (by linarith : x.time + x.step < T))]

end Steady

/-! ## 계산기의 스테이지 하나 -/

private theorem simulate_eq (c : SimulatedCraft ℝ) (setting : SimulationSetting ℝ) (stage : Int)
    (spent : List Nat) (tanks : List (Tank ℝ)) (starts : c.startsNothingIn stage = false)
    (some : (c.ignite setting stage spent tanks).engines ≠ []) :
    let s := c.ignite setting stage spent tanks
    let last := s.run setting.bigStep ((firstToDrop s.engines).map (·.number)) (setting.rounds + 1)
    let r := c.simulate setting stage spent tanks
    r.startMass = s.mass ∧ r.endMass = last.mass ∧ r.time = last.time ∧
      r.segments = last.segments ∧ r.loaded = s.tanks ∧ r.tanks = last.tanks ∧
      r.unfinished = last.engines := by
  have lit : (c.enginesIn stage).any (·.isLitIn stage) = true := by
    obtain ⟨e, he⟩ := List.exists_mem_of_ne_nil _ some
    obtain ⟨h1, h2⟩ := List.mem_filter.1 he
    simp only [Bool.and_eq_true] at h2
    exact List.any_eq_true.2 ⟨e, h1, h2.1.1.1⟩
  dsimp only
  rw [run_next _ _ _ some (by
    show (@OfNat.ofNat ℝ 0 (wholeLiteral 0)) < _
    rw [num_zero, longest_eq]; norm_num)]
  unfold SimulatedCraft.simulate
  dsimp only
  rw [starts, lit]
  simp only [Bool.not_true, Bool.or_false, Bool.false_eq_true, ite_false]
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩ <;> trivial

/-- 스테이지의 연소가 `engines`가 모두 `T`초 동안 이어서 탄 것과 같다. -/
def SimulatedStage.BurnsFor (r : SimulatedStage ℝ) (engines : List (SimulatedEngine ℝ)) (T : ℝ) :
    Prop :=
  r.time = T ∧ r.unfinished = [] ∧ r.endMass = r.startMass - massFlow engines * T ∧
    ∀ view : SimulatedEngine ℝ → CalculatorEngine ℝ, r.deltaV view =
      stageDeltaV r.startMass [⟨engines.map view, r.startMass - massFlow engines * T⟩]

/-- 두 추진제가 함께 쓰는 탱크가 없다. 빈 탱크는 보지 않는다. -/
def ApartFeeds (tanks : List (Tank ℝ)) (f g : SimulatedFeed ℝ) : Prop :=
  ∀ t ∈ tanks, 0 < t.amount → f.supply.uses t = true → g.supply.uses t = false

/-- 엔진이 혼자 `T`초 탄다. 탱크 `tanks`에서 추진제마다 `T`초 넘게 가고 그 가운데 하나는 꼭 `T`초 간다. -/
def SimulatedEngine.Lasts (e : SimulatedEngine ℝ) (tanks : List (Tank ℝ)) (T : ℝ) : Prop :=
  (∀ f ∈ e.feeds, f.rate * T ≤ f.supply.stored tanks) ∧
    ∃ f ∈ e.feeds, f.supply.stored tanks = f.rate * T

/-- 자원 `r`의 비지 않은 탱크가 모두 다음에 떨어질 탱크이고, 부품마다 마지막 자원이다. -/
def Burning.EndsWith (s : Burning ℝ) (r : Supply) : Prop :=
  ∀ t ∈ s.tanks, 0 < t.amount → r.uses t = true → ∃ d ∈ s.dropTanks,
    (s.tanks.filter fun u => u.part == d.part).getLast? = some t

/-- 다음에 떨어질 탱크가 엔진들이 `T`초 동안 쓰는 것보다 먼저 비지 않는다. -/
def Burning.DropsLast (s : Burning ℝ) (T : ℝ) : Prop :=
  s.dropFlow * T ≤ (s.dropTanks.map (·.fuelMass)).sum ∧
    (s.dropTanks = [] ∨ ∃ f ∈ feedsOf s.engines, s.EndsWith f.supply)

/-- 엔진이 하나이거나, `T`초에 다 타는 엔진마다 추진제가 둘 이하이고 마지막에 적힌 것이 `T`초에 떨어진다. 그렇지 않은
기체에서 게임의 계산기는 뒤에 적힌 추진제를 이 모델보다 더 뺄 수 있다. -/
def Burning.EndsOnLastFeed (s : Burning ℝ) (T : ℝ) : Prop :=
  s.engines.length = 1 ∨ ∀ e ∈ s.engines, e.Lasts s.tanks T →
    e.feeds.length ≤ 2 ∧ ∃ f, e.feeds.getLast? = some f ∧ f.supply.stored s.tanks = f.rate * T

private theorem ignite_step (c : SimulatedCraft ℝ) (setting : SimulationSetting ℝ) (stage : Int)
    (spent : List Nat) (tanks : List (Tank ℝ)) (h1 : 0 < setting.step) (h2 : 0 < setting.bigStep) :
    0 < (c.ignite setting stage spent tanks).step := by
  show 0 < if _ then setting.bigStep else setting.step
  split_ifs
  exacts [h2, h1]

private theorem ignite_spent (c : SimulatedCraft ℝ) (setting : SimulationSetting ℝ) (stage : Int)
    (spent : List Nat) (tanks : List (Tank ℝ)) :
    ∀ e ∈ (c.ignite setting stage spent tanks).engines,
      e.number ∉ (c.ignite setting stage spent tanks).spent := by
  intro e he
  have := (List.mem_filter.1 he).2
  simp only [Bool.and_eq_true, Bool.not_eq_true'] at this
  show e.number ∉ spent
  simpa using this.1.1.2

private theorem leaving_within (engines : List (SimulatedEngine ℝ)) :
    ∀ n ∈ (firstToDrop engines).map (·.number), ∃ e ∈ engines, e.number = n := by
  intro n hn
  obtain ⟨e, he, rfl⟩ := List.mem_map.1 hn
  exact ⟨e, (List.mem_filter.1 he).1, rfl⟩

private theorem done_burns (c : SimulatedCraft ℝ) (setting : SimulationSetting ℝ) (stage : Int)
    (spent : List Nat) (tanks : List (Tank ℝ)) (T : ℝ)
    (starts : c.startsNothingIn stage = false)
    (some : (c.ignite setting stage spent tanks).engines ≠ [])
    (last : Burning ℝ) (engines : last.engines = [])
    (time : last.time = T)
    (mass : last.mass = (c.ignite setting stage spent tanks).mass -
      massFlow (c.ignite setting stage spent tanks).engines * T)
    (segments : last.segments = [⟨(c.ignite setting stage spent tanks).engines,
      (c.ignite setting stage spent tanks).mass -
        massFlow (c.ignite setting stage spent tanks).engines * T⟩])
    (run : (c.ignite setting stage spent tanks).run setting.bigStep
      ((firstToDrop (c.ignite setting stage spent tanks).engines).map (·.number))
        (setting.rounds + 1) = last) :
    (c.simulate setting stage spent tanks).BurnsFor
      (c.ignite setting stage spent tanks).engines T ∧
    (c.simulate setting stage spent tanks).tanks = last.tanks := by
  obtain ⟨r1, r2, r3, r4, -, r6, r7⟩ := simulate_eq c setting stage spent tanks starts some
  rw [run] at r2 r3 r4 r6 r7
  refine ⟨⟨r3.trans time, r7.trans engines, by rw [r2, mass, r1], fun view => ?_⟩, r6⟩
  unfold SimulatedStage.deltaV
  rw [r4, segments, r1]; rfl

private theorem load_apart [DecidableEq Supply] (feeds : List (SimulatedFeed ℝ))
    (tanks : List (Tank ℝ)) (apart : feeds.Pairwise (ApartFeeds tanks)) (f : SimulatedFeed ℝ)
    (hf : f ∈ feeds) (some : ∃ t ∈ tanks, 0 < t.amount ∧ f.supply.uses t = true) :
    load (·.supply) feeds f.supply = f.rate := by
  obtain ⟨t, ht, a, hu⟩ := some
  induction feeds with
  | nil => cases hf
  | cons g rest ih =>
    obtain ⟨h1, h2⟩ := List.pairwise_cons.1 apart
    rw [load_cons]
    rcases List.mem_cons.1 hf with rfl | hf
    · have : load (·.supply) rest f.supply = 0 := by
        unfold load
        rw [List.filter_eq_nil_iff.2 fun x hx => ?_]
        · simp
        · simp only [decide_eq_true_eq]
          intro e
          have := h1 x hx t ht a hu
          rw [e, hu] at this; cases this
      simp [this]
    · have ne : g.supply ≠ f.supply := by
        intro e
        have := h1 f hf t ht a (by rw [e]; exact hu)
        rw [hu] at this; cases this
      simp [ne, ih h2 hf]

private theorem stored_some (r : Supply) (tanks : List (Tank ℝ)) (h : 0 < r.stored tanks) :
    ∃ t ∈ tanks, 0 < t.amount ∧ r.uses t = true := by
  by_contra c
  push Not at c
  rw [stored_sum] at h
  refine absurd h (not_lt.2 (sum_nonpos _ fun a ha => ?_))
  obtain ⟨t, ht, rfl⟩ := List.mem_map.1 ha
  obtain ⟨ht, hu⟩ := List.mem_filter.1 ht
  exact not_lt.1 fun a => c t ht a hu

private theorem apart_plan [DecidableEq Supply] (s : Burning ℝ) (leaving : List Nat) (T : ℝ)
    (h0 : 0 < T) (ready : s.IsReady) (leaves : ∃ e ∈ s.engines, e.number ∈ leaving)
    (apart : (feedsOf s.engines).Pairwise (ApartFeeds s.tanks))
    (enough : ∀ f ∈ feedsOf s.engines, f.rate * T ≤ f.supply.stored s.tanks)
    (drops : s.DropsLast T) (time : s.time = 0) (emptied : s.emptiedMass = 0)
    (segments : s.segments = []) (spent : ∀ e ∈ s.engines, e.number ∉ s.spent)
    (step : 0 < s.step) (most : T ≤ longestBurn) :
    Plan s leaving (·.supply) id T := by
  have some : ∀ f ∈ feedsOf s.engines, ∃ t ∈ s.tanks, 0 < t.amount ∧ f.supply.uses t = true :=
    fun f hf =>
    stored_some _ _ ((mul_pos (ready.rate f hf) h0).trans_le (enough f hf))
  have each : ∀ f ∈ feedsOf s.engines, ∀ g ∈ feedsOf s.engines, g.supply ≠ f.supply →
      ∀ t ∈ s.tanks, 0 < t.amount → g.supply.uses t = true → f.supply.uses t = false := by
    have sym : ∀ l : List (SimulatedFeed ℝ), l.Pairwise (ApartFeeds s.tanks) →
        ∀ f ∈ l, ∀ g ∈ l, g.supply ≠ f.supply → ApartFeeds s.tanks g f := by
      intro l
      induction l with
      | nil => intro _ f hf; cases hf
      | cons a l ih =>
        intro hl f hf g hg ne
        obtain ⟨h1, h2⟩ := List.pairwise_cons.1 hl
        rcases List.mem_cons.1 hf with rfl | hf' <;> rcases List.mem_cons.1 hg with rfl | hg'
        · exact absurd rfl ne
        · intro t ht a hu
          cases c : f.supply.uses t with
          | false => rfl
          | true => rw [h1 g hg' t ht a c] at hu; cases hu
        · exact h1 f hf'
        · exact ih h2 f hf' g hg' ne
    exact sym _ apart
  exact ⟨ready, ⟨ready.rate, fun f _ => usesFirst_self _ _, each⟩, leaves,
    fun f hf => by rw [load_apart _ s.tanks apart f hf (some f hf)]; exact enough f hf,
    drops.1, time, emptied, segments, spent, step, most⟩

private theorem mem_feedsOf {engines : List (SimulatedEngine ℝ)} {e : SimulatedEngine ℝ}
    {f : SimulatedFeed ℝ} (he : e ∈ engines) (hf : f ∈ e.feeds) : f ∈ feedsOf engines :=
  List.mem_flatMap.2 ⟨e, he, hf⟩

private theorem own_left [DecidableEq Supply] {s x : Burning ℝ} {leaving : List Nat} {T : ℝ}
    (p : Plan s leaving (·.supply) id T) (g : Going s (·.supply) id x)
    (apart : (feedsOf s.engines).Pairwise (ApartFeeds s.tanks)) (h0 : 0 < T)
    (f : SimulatedFeed ℝ) (hf : f ∈ feedsOf s.engines) :
    f.supply.stored x.tanks = f.supply.stored s.tanks - f.rate * x.time := by
  have := g.stored f hf
  have l := load_pos p f hf
  rw [load_apart _ s.tanks apart f hf (stored_some _ _ ((mul_pos l h0).trans_le (p.enough f hf)))]
    at this
  exact this

/-- 탱크를 함께 쓰지 않는 엔진들이 모두 `T`초 동안 타고 마지막에 적힌 추진제로 끝나면, 계산기의 연소는 간격과
상관없이 이어지는 연소와 같다. -/
theorem burns_together (c : SimulatedCraft ℝ) (setting : SimulationSetting ℝ) (stage : Int)
    (spent : List Nat) (tanks : List (Tank ℝ)) (T : ℝ) (h1 : 0 < setting.step)
    (h2 : 0 < setting.bigStep) (starts : c.startsNothingIn stage = false) (h0 : 0 < T)
    (most : T ≤ longestBurn)
    (some : (c.ignite setting stage spent tanks).engines ≠ [])
    (ready : (c.ignite setting stage spent tanks).IsReady)
    (apart : (feedsOf (c.ignite setting stage spent tanks).engines).Pairwise
      (ApartFeeds (c.ignite setting stage spent tanks).tanks))
    (lasts : ∀ e ∈ (c.ignite setting stage spent tanks).engines,
      e.Lasts (c.ignite setting stage spent tanks).tanks T)
    (_closes : (c.ignite setting stage spent tanks).EndsOnLastFeed T)
    (drops : (c.ignite setting stage spent tanks).DropsLast T) :
    ∃ least, ∀ rounds, least ≤ rounds →
      (c.simulate { setting with rounds := rounds } stage spent tanks).BurnsFor
        (c.ignite setting stage spent tanks).engines T := by
  classical
  let s := c.ignite setting stage spent tanks
  let leaving := (firstToDrop s.engines).map (·.number)
  have p : Plan s leaving (·.supply) id T := apart_plan s leaving T h0 ready
    (firstDrop_some _ some) apart (fun f hf => by
      obtain ⟨e, he, hf⟩ := List.mem_flatMap.1 hf
      exact (lasts e he).1 f hf) drops num_zero num_zero rfl
    (ignite_spent c setting stage spent tanks) (ignite_step c setting stage spent tanks h1 h2) most
  obtain ⟨x, j, g, -, hT, last, run⟩ := going_glide (bigStep := setting.bigStep) p h0
    (fun _ => True) trivial (fun x g _ h => still_drops p g h drops.2) (fun _ _ _ _ => trivial)
  have own : ∀ e ∈ s.engines, ∃ f ∈ e.feeds, f.supply.stored x.tanks = f.rate * (T - x.time) := by
    intro e he
    obtain ⟨-, f, hf, le⟩ := lasts e he
    refine ⟨f, hf, ?_⟩
    rw [own_left p g apart h0 f (mem_feedsOf he hf), le]; ring
  have adv : x.advance ≤ T - x.time := by
    obtain ⟨e, he⟩ := List.exists_mem_of_ne_nil _ some
    obtain ⟨f, hf, le⟩ := own e he
    have hf' := mem_feedsOf he hf
    have := (advance_le x (by rw [g.engines]; exact p.ready.rate)).2 f (by rw [g.engines]; exact hf')
    rwa [le, mul_div_cancel_left₀ _ (p.ready.rate f hf').ne'] at this
  obtain ⟨-, time, mass, -, -, fin⟩ := going_end (bigStep := setting.bigStep) p g hT last adv
  obtain ⟨engines, segments⟩ := fin (leaving_within _) (.inr fun e he => by
    obtain ⟨f, hf, le⟩ := own e he
    refine (last_iff e x.tanks x.step).2 ⟨f, hf, ?_⟩
    rw [le]
    exact mul_le_mul_of_nonneg_left last (p.ready.rate f (mem_feedsOf he hf)).le)
  have someX : x.engines ≠ [] := by rw [g.engines]; exact some
  refine ⟨j, fun rounds hr => (done_burns c { setting with rounds := rounds } stage spent tanks T
    starts some _ engines time mass segments ?_).1⟩
  show s.run setting.bigStep leaving (rounds + 1) = _
  rw [show rounds + 1 = j + ((rounds - j) + 1) by omega, run,
    run_next _ _ x someX (hT.trans_le most), run_done _ _ _ engines]

/-- 탱크를 함께 쓰지 않는 엔진들이 다 타는 때가 모두 같은 간격에 들고 맨 먼저 다 타는 엔진이 마지막에 적힌 추진제로
끝나면, 계산기의 연소는 그 엔진과 함께 끝난다. 엔진마다 남는 추진제는 간격 하나에 쓰는 것보다 적다. -/
theorem ends_with_first (c : SimulatedCraft ℝ) (setting : SimulationSetting ℝ) (stage : Int)
    (spent : List Nat) (tanks : List (Tank ℝ)) (T : ℝ) (h1 : 0 < setting.step)
    (h2 : 0 < setting.bigStep) (starts : c.startsNothingIn stage = false) (h0 : 0 < T)
    (most : T ≤ longestBurn)
    (ready : (c.ignite setting stage spent tanks).IsReady)
    (apart : (feedsOf (c.ignite setting stage spent tanks).engines).Pairwise
      (ApartFeeds (c.ignite setting stage spent tanks).tanks))
    (life : SimulatedEngine ℝ → ℝ)
    (lasts : ∀ e ∈ (c.ignite setting stage spent tanks).engines,
      e.Lasts (c.ignite setting stage spent tanks).tanks (life e))
    (first : ∃ e ∈ (c.ignite setting stage spent tanks).engines, life e = T)
    (k : Nat) (after : k * (c.ignite setting stage spent tanks).step < T)
    (within : ∀ e ∈ (c.ignite setting stage spent tanks).engines,
      T ≤ life e ∧ life e ≤ (k + 1) * (c.ignite setting stage spent tanks).step)
    (short : k * (c.ignite setting stage spent tanks).step ≤ longBurn)
    (_closes : (c.ignite setting stage spent tanks).EndsOnLastFeed T)
    (drops : (c.ignite setting stage spent tanks).DropsLast T) :
    ∃ least, ∀ rounds, least ≤ rounds →
      let r := c.simulate { setting with rounds := rounds } stage spent tanks
      r.BurnsFor (c.ignite setting stage spent tanks).engines T ∧
        ∀ e ∈ (c.ignite setting stage spent tanks).engines, ∃ f ∈ e.feeds,
          f.supply.stored r.tanks = f.rate * (life e - T) ∧
            f.supply.stored r.tanks < f.rate * (c.ignite setting stage spent tanks).step := by
  classical
  let s := c.ignite setting stage spent tanks
  let leaving := (firstToDrop s.engines).map (·.number)
  obtain ⟨e0, he0, life0⟩ := first
  have some : s.engines ≠ [] := by intro h; rw [h] at he0; cases he0
  have pos : 0 < s.step := ignite_step c setting stage spent tanks h1 h2
  have p : Plan s leaving (·.supply) id T := apart_plan s leaving T h0 ready
    (firstDrop_some _ some) apart (fun f hf => by
      obtain ⟨e, he, hf'⟩ := List.mem_flatMap.1 hf
      exact (mul_le_mul_of_nonneg_left (within e he).1 (ready.rate f hf).le).trans
        ((lasts e he).1 f hf')) drops num_zero num_zero rfl
    (ignite_spent c setting stage spent tanks) pos most
  have upper : T ≤ (k + 1) * s.step := (within e0 he0).1.trans (within e0 he0).2
  obtain ⟨x, j, g, ⟨step, i, time, hi⟩, hT, last, run⟩ := going_glide (bigStep := setting.bigStep)
    p h0 (fun x => x.step = s.step ∧ ∃ i : Nat, x.time = i * s.step ∧ i ≤ k)
    ⟨rfl, 0, by rw [p.time]; simp, Nat.zero_le _⟩ (fun x g _ h => still_drops p g h drops.2)
    (fun x g inv h => by
      obtain ⟨step, i, time, hi⟩ := inv
      have t := (going_next (bigStep := setting.bigStep) p g h (still_drops p g h drops.2)).2
      have next : (x.next setting.bigStep leaving).time = ((i + 1 : Nat) : ℝ) * s.step := by
        rw [t, step, time]; push_cast; ring
      have hi' : i + 1 ≤ k := by
        have : ((i : ℝ) + 1) * s.step < (k + 1) * s.step := by
          rw [step, time] at h; linarith
        have := lt_of_mul_lt_mul_right this pos.le
        have : i < k := by exact_mod_cast (by linarith : (i : ℝ) < k)
        exact this
      have small : (x.next setting.bigStep leaving).time ≤ longBurn := by
        rw [next]
        exact (mul_le_mul_of_nonneg_right (by exact_mod_cast hi') pos.le).trans short
      refine ⟨?_, i + 1, next, hi'⟩
      show (if OrderedNum.lt longBurn (x.next setting.bigStep leaving).time &&
        OrderedNum.lt x.step setting.bigStep then setting.bigStep else x.step) = _
      rw [lt_eq longBurn, decide_eq_false (not_lt.2 small)]
      simpa using step)
  have hk : i = k := by
    have : (k : ℝ) * s.step < (i + 1) * s.step := by rw [step, time] at last; linarith
    have := lt_of_mul_lt_mul_right this pos.le
    have : k < i + 1 := by exact_mod_cast this
    omega
  subst hk
  have own : ∀ e ∈ s.engines, ∃ f ∈ e.feeds, f.supply.stored s.tanks = f.rate * life e ∧
      f.supply.stored x.tanks = f.rate * (life e - x.time) := by
    intro e he
    obtain ⟨-, f, hf, le⟩ := lasts e he
    refine ⟨f, hf, le, ?_⟩
    rw [own_left p g apart h0 f (mem_feedsOf he hf), le]; ring
  have adv : x.advance ≤ T - x.time := by
    obtain ⟨f, hf, -, le⟩ := own e0 he0
    have hf' := mem_feedsOf he0 hf
    have := (advance_le x (by rw [g.engines]; exact p.ready.rate)).2 f (by rw [g.engines]; exact hf')
    rwa [le, mul_div_cancel_left₀ _ (p.ready.rate f hf').ne', life0] at this
  obtain ⟨-, time', mass, -, stored, fin⟩ :=
    going_end (bigStep := setting.bigStep) p g hT last adv
  obtain ⟨engines, segments⟩ := fin (leaving_within _) (.inr fun e he => by
    obtain ⟨f, hf, -, le⟩ := own e he
    refine (last_iff e x.tanks x.step).2 ⟨f, hf, ?_⟩
    rw [le]
    refine mul_le_mul_of_nonneg_left ?_ (p.ready.rate f (mem_feedsOf he hf)).le
    rw [step, time]
    linarith [(within e he).2])
  have someX : x.engines ≠ [] := by rw [g.engines]; exact some
  refine ⟨j, fun rounds hr => ?_⟩
  obtain ⟨burns, left⟩ := done_burns c { setting with rounds := rounds } stage spent tanks T
    starts some _ engines time' mass segments (by
      show s.run setting.bigStep leaving (rounds + 1) = _
      rw [show rounds + 1 = j + ((rounds - j) + 1) by omega, run,
        run_next _ _ x someX (hT.trans_le most), run_done _ _ _ engines])
  refine ⟨burns, fun e he => ?_⟩
  obtain ⟨f, hf, le, -⟩ := own e he
  have hf' := mem_feedsOf he hf
  have rate := p.ready.rate f hf'
  have l := stored f hf'
  rw [load_apart _ s.tanks apart f hf' (stored_some _ _ (by
    rw [le]; exact mul_pos rate (h0.trans_le (within e he).1)))] at l
  have amount : f.supply.stored (c.simulate { setting with rounds := rounds } stage spent tanks).tanks
      = f.rate * (life e - T) := by
    rw [left]
    refine l.trans ?_
    show f.supply.stored s.tanks - _ = _
    rw [le]; ring
  refine ⟨f, hf, amount, ?_⟩
  rw [amount]
  exact mul_lt_mul_of_pos_left (by linarith [(within e he).2, after]) rate

/-- 다음에 떨어질 탱크다. -/
def Burning.isDropPart (s : Burning ℝ) (part : Nat) : Bool := s.dropTanks.any fun d => d.part == part

/-- 엔진들이 자원 `resource`를 1초에 요구하는 양. -/
def demandOf (engines : List (SimulatedEngine ℝ)) (resource : String) : ℝ :=
  (((feedsOf engines).filter fun f => decide (f.supply.resource = resource)).map (·.rate)).sum

/-- 다음에 떨어질 부품마다 마지막 자원이 `resource`이고 엔진들이 그것을 쓴다. -/
def Burning.EndsIn (s : Burning ℝ) (resource : String) : Prop :=
  ∀ d ∈ s.dropTanks, d.resources.contains resource = true ∧
    ∃ t, (s.tanks.filter fun u => u.part == d.part).getLast? = some t ∧ t.resource = resource ∧
      t.isLocked = false ∧ ∀ u ∈ s.tanks, u.part = d.part → u.resource = resource → u = t

private theorem resource_apart (part : Nat → Bool) (f g : SimulatedFeed ℝ)
    (ne : g.supply.resource ≠ f.supply.resource) (t : Tank ℝ)
    (h : (⟨g.supply.resource, part, true⟩ : Supply).uses t = true) : f.supply.uses t = false := by
  unfold Supply.uses at h ⊢
  simp only [Bool.and_eq_true, beq_iff_eq] at h
  have : (t.resource == f.supply.resource) = false := by
    rw [h.1.1]; simpa using ne
  simp [this]

/-- 엔진 하나가 다음에 떨어질 탱크를 가장 먼저 쓰고 `T`초에 그 탱크가 모두 비면, 계산기의 연소는 간격과 상관없이
이어지는 연소와 같다. -/
theorem drops_first (c : SimulatedCraft ℝ) (setting : SimulationSetting ℝ) (stage : Int)
    (spent : List Nat) (tanks : List (Tank ℝ)) (T : ℝ) (h1 : 0 < setting.step)
    (h2 : 0 < setting.bigStep) (starts : c.startsNothingIn stage = false) (h0 : 0 < T)
    (most : T ≤ longestBurn)
    (one : (c.ignite setting stage spent tanks).engines.length = 1)
    (ready : (c.ignite setting stage spent tanks).IsReady)
    (first : ∀ f ∈ feedsOf (c.ignite setting stage spent tanks).engines, f.supply.UsesFirst
      ⟨f.supply.resource, (c.ignite setting stage spent tanks).isDropPart, true⟩
        (c.ignite setting stage spent tanks).tanks)
    (amounts : ∀ f ∈ feedsOf (c.ignite setting stage spent tanks).engines,
      (⟨f.supply.resource, (c.ignite setting stage spent tanks).isDropPart, true⟩ : Supply).stored
          (c.ignite setting stage spent tanks).tanks =
        demandOf (c.ignite setting stage spent tanks).engines f.supply.resource * T)
    (reach : ∀ e ∈ (c.ignite setting stage spent tanks).engines,
      ∀ d ∈ (c.ignite setting stage spent tanks).dropTanks, e.reaches d.part = true)
    (flow : 0 < (c.ignite setting stage spent tanks).dropFlow)
    (dropMass : (c.ignite setting stage spent tanks).dropFlow * T =
      ((c.ignite setting stage spent tanks).dropTanks.map (·.fuelMass)).sum)
    (ends : ∃ f ∈ feedsOf (c.ignite setting stage spent tanks).engines,
      (c.ignite setting stage spent tanks).EndsIn f.supply.resource) :
    ∃ least, ∀ rounds, least ≤ rounds →
      (c.simulate { setting with rounds := rounds } stage spent tanks).BurnsFor
        (c.ignite setting stage spent tanks).engines T := by
  let s := c.ignite setting stage spent tanks
  have some : s.engines ≠ [] := List.ne_nil_of_length_pos (one ▸ Nat.one_pos)
  let leaving := (firstToDrop s.engines).map (·.number)
  let key : SimulatedFeed ℝ → String := fun f => f.supply.resource
  let front : String → Supply := fun r => ⟨r, s.isDropPart, true⟩
  have p : Plan s leaving key front T := ⟨ready,
    ⟨ready.rate, first, fun f _ g _ ne t _ _ hu => resource_apart s.isDropPart f g ne t hu⟩,
    firstDrop_some _ some, fun f hf => (amounts f hf).ge, dropMass.le, num_zero, num_zero, rfl,
    ignite_spent c setting stage spent tanks, ignite_step c setting stage spent tanks h1 h2, most⟩
  obtain ⟨f0, hf0, ends⟩ := ends
  have on : ∀ t ∈ s.tanks, 0 < t.amount → (front (key f0)).uses t = true → ∃ d ∈ s.dropTanks,
      (s.tanks.filter fun u => u.part == d.part).getLast? = Option.some t := by
    intro t ht _ hu
    simp only [front, Supply.uses, Bool.and_eq_true, beq_iff_eq] at hu
    obtain ⟨d, hd, e⟩ := List.any_eq_true.1 hu.1.2
    obtain ⟨-, u, h1, -, -, h4⟩ := ends d hd
    rw [h4 t ht (by simpa using (beq_iff_eq.1 e).symm) hu.1.1]
    exact ⟨d, hd, h1⟩
  obtain ⟨x, j, g, -, hT, last, run⟩ := going_glide (bigStep := setting.bigStep) p h0
    (fun _ => True) trivial (fun x g _ h => still_drops p g h (.inr ⟨f0, hf0, on⟩))
    (fun _ _ _ _ => trivial)
  have someDrop : x.dropTanks ≠ [] := by
    intro c
    have dry := front_dry g.low (front (key f0)) on fun d hd => by
      rcases g.gone d hd with h | h
      · rw [c] at h; cases h
      · exact h
    have := going_left p g f0 hf0
    nlinarith [mul_pos (load_pos p f0 hf0) (sub_pos.2 hT)]
  have flows : ∀ y : Burning ℝ, y.engines = s.engines → y.dropTanks ≠ [] →
      (∀ d ∈ y.dropTanks, d ∈ s.dropTanks) → y.dropFlow = (s.engines.map dropShare).sum := by
    intro y he hne hsub
    rw [dropFlow_eq, he, List.filter_eq_self.2 fun e he => ?_]
    obtain ⟨d, hd⟩ := List.exists_mem_of_ne_nil _ hne
    exact List.any_eq_true.2 ⟨d, hd, reach e he d (hsub d hd)⟩
  have someDropS : s.dropTanks ≠ [] := by
    intro c
    obtain ⟨d, hd⟩ := List.exists_mem_of_ne_nil _ someDrop
    have := g.drops d hd
    rw [c] at this; cases this
  have same : x.dropFlow = s.dropFlow := (flows x g.engines someDrop g.drops).trans
    (flows s rfl someDropS fun _ h => h).symm
  have adv : x.advance ≤ T - x.time := by
    have := advance_le_drop x someDrop (by rw [same]; exact flow)
    rw [same, g.dropMass] at this
    unfold ResourceModel.dropMass at this
    rwa [p.emptied, zero_add, ← dropMass, mul_div_cancel_left₀ _ flow.ne'] at this
  obtain ⟨-, time, mass, low, stored, fin⟩ :=
    going_end (bigStep := setting.bigStep) p g hT last adv
  have dropped : x.hasDropped = true := by
    unfold Burning.hasDropped
    rw [Bool.and_eq_true]
    refine ⟨by simpa using someDrop, ?_⟩
    rw [List.isEmpty_iff]
    refine List.filter_eq_nil_iff.2 fun d hd => ?_
    have hds := g.drops d hd
    obtain ⟨res, t, h1, h2, h3, -⟩ := ends d hds
    have dry : (front (key f0)).stored (x.next setting.bigStep leaving).tanks = 0 := by
      rw [stored f0 hf0]
      exact sub_eq_zero.2 (amounts f0 hf0)
    have low' : Lowered _ s.tanks x.burn.tanks := low
    obtain ⟨change, e, hc⟩ := low'
    have ht := List.mem_of_getLast? h1
    obtain ⟨ht, part⟩ := List.mem_filter.1 ht
    have uses : (front (key f0)).uses (change t) = true := by
      rw [(hc t ht).1]
      simp only [front, key, Supply.uses, Bool.and_eq_true, beq_iff_eq]
      exact ⟨⟨h2, List.any_eq_true.2 ⟨d, hds, by simpa using (beq_iff_eq.1 part).symm⟩⟩, by simp [h3]⟩
    have zero : (change t).amount ≤ 0 := by
      have := List.single_le_sum (l := (((x.next setting.bigStep leaving).tanks.filter
        (front (key f0)).uses).map (·.amount))) (fun a ha => by
          obtain ⟨u, hu, rfl⟩ := List.mem_map.1 ha
          exact lowered_stocked low u (List.mem_filter.1 hu).1) (change t).amount
        (List.mem_map.2 ⟨change t, List.mem_filter.2 ⟨by
          show change t ∈ x.burn.tanks
          rw [e]; exact List.mem_map_of_mem ht, uses⟩, rfl⟩)
      rw [← stored_sum, dry] at this
      exact this
    have : d.isEmpty x.burn.tanks = true := (empty_iff d _).2 ⟨change t, by
      rw [e, last_tank_map change s.tanks d.part fun t ht => by rw [(hc t ht).1], h1]; rfl, by
        rw [(hc t ht).1]; show d.resources.contains t.resource = true; rw [h2]; exact res, zero⟩
    simp [this]
  obtain ⟨engines, segments⟩ := fin (leaving_within _) (.inl dropped)
  have someX : x.engines ≠ [] := by rw [g.engines]; exact some
  refine ⟨j, fun rounds hr => (done_burns c { setting with rounds := rounds } stage spent tanks T
    starts some _ engines time mass segments ?_).1⟩
  show s.run setting.bigStep leaving (rounds + 1) = _
  rw [show rounds + 1 = j + ((rounds - j) + 1) by omega, run,
    run_next _ _ x someX (hT.trans_le most), run_done _ _ _ engines]

private theorem load_supply [DecidableEq Supply] (feeds : List (SimulatedFeed ℝ))
    (names : (feeds.map (·.supply.resource)).Nodup) (f : SimulatedFeed ℝ) (hf : f ∈ feeds) :
    load (·.supply) feeds f.supply = f.rate := by
  induction feeds with
  | nil => cases hf
  | cons g rest ih =>
    rw [List.map_cons, List.nodup_cons] at names
    rw [load_cons]
    rcases List.mem_cons.1 hf with rfl | hf
    · have : load (·.supply) rest f.supply = 0 := by
        unfold load
        rw [List.filter_eq_nil_iff.2 fun x hx => ?_]
        · simp
        · simp only [decide_eq_true_eq]
          intro e
          exact names.1 (List.mem_map.2 ⟨x, hx, congrArg (·.resource) e⟩)
      simp [this]
    · have ne : g.supply ≠ f.supply := fun e =>
        names.1 (List.mem_map.2 ⟨f, hf, congrArg (·.resource) e.symm⟩)
      simp [ne, ih names.2 hf]

/-- 추진제가 쓸 수 있는 탱크 가운데 다음에 떨어질 탱크가 아닌 것. -/
def Burning.restOf (s : Burning ℝ) (r : Supply) : Supply :=
  ⟨r.resource, fun part => r.reaches part && !s.isDropPart part, true⟩

/-- 엔진 하나가 다음에 떨어질 탱크보다 나머지 탱크를 먼저 쓰면, 계산기의 연소는 떨어질 탱크에 든 추진제를 다 쓸 만큼의
시간이 지났을 때 끝나고 떨어질 탱크는 하나도 줄지 않는다. -/
theorem drops_last (c : SimulatedCraft ℝ) (setting : SimulationSetting ℝ) (stage : Int)
    (spent : List Nat) (tanks : List (Tank ℝ)) (e : SimulatedEngine ℝ) (T : ℝ)
    (h1 : 0 < setting.step) (h2 : 0 < setting.bigStep) (starts : c.startsNothingIn stage = false)
    (h0 : 0 < T) (most : T < longestBurn)
    (one : (c.ignite setting stage spent tanks).engines = [e])
    (ready : (c.ignite setting stage spent tanks).IsReady)
    (names : (e.feeds.map (·.supply.resource)).Nodup)
    (last : ∀ f ∈ e.feeds, f.supply.UsesFirst
      ((c.ignite setting stage spent tanks).restOf f.supply)
        (c.ignite setting stage spent tanks).tanks)
    (enough : ∀ f ∈ e.feeds, f.rate * T ≤
      ((c.ignite setting stage spent tanks).restOf f.supply).stored
        (c.ignite setting stage spent tanks).tanks)
    (flow : 0 < (c.ignite setting stage spent tanks).dropFlow)
    (dropMass : (c.ignite setting stage spent tanks).dropFlow * T =
      ((c.ignite setting stage spent tanks).dropTanks.map (·.fuelMass)).sum)
    (filled : ∀ d ∈ (c.ignite setting stage spent tanks).dropTanks, ∃ t,
      ((c.ignite setting stage spent tanks).tanks.filter fun u => u.part == d.part).getLast? =
        some t ∧ 0 < t.amount) :
    ∃ least, ∀ rounds, least ≤ rounds →
      let r := c.simulate { setting with rounds := rounds } stage spent tanks
      r.time = T ∧ r.unfinished = [] ∧ r.endMass = r.startMass - massFlow [e] * T ∧
        ∀ t ∈ r.loaded, (c.ignite setting stage spent tanks).isDropPart t.part = true →
          t ∈ r.tanks := by
  classical
  let s := c.ignite setting stage spent tanks
  let leaving := (firstToDrop s.engines).map (·.number)
  let key : SimulatedFeed ℝ → Supply := (·.supply)
  let front : Supply → Supply := s.restOf
  have one' : s.engines = [e] := one
  have some : s.engines ≠ [] := by rw [one']; simp
  have feeds : feedsOf s.engines = e.feeds := by rw [one']; simp [feedsOf]
  have p : Plan s leaving key front T := ⟨ready,
    ⟨ready.rate, fun f hf => last f (feeds ▸ hf),
      fun f hf g hg ne t _ _ hu => resource_apart _ f g (fun same => ne (congrArg (·.supply)
        (List.inj_on_of_nodup_map names (feeds ▸ hg) (feeds ▸ hf) same))) t hu⟩,
    firstDrop_some _ some, fun f hf => by
      rw [feeds] at hf ⊢
      rw [load_supply e.feeds names f hf]
      exact enough f hf, dropMass.le, num_zero, num_zero, rfl,
    ignite_spent c setting stage spent tanks, ignite_step c setting stage spent tanks h1 h2, most.le⟩
  have intact : ∀ y : List (Tank ℝ),
      Lowered (fun t => ∀ f ∈ feedsOf s.engines, (front (key f)).uses t = false) s.tanks y →
      (∀ t ∈ s.tanks, s.isDropPart t.part = true → t ∈ y) ∧
        ∀ d ∈ s.dropTanks, d.isEmpty y = false := by
    rintro y ⟨change, rfl, hc⟩
    have still : ∀ t ∈ s.tanks, s.isDropPart t.part = true → change t = t := fun t ht hd =>
      (hc t ht).2.2.2 fun f _ => by simp [front, Burning.restOf, Supply.uses, hd]
    refine ⟨fun t ht hd => List.mem_map.2 ⟨t, ht, still t ht hd⟩, fun d hd => ?_⟩
    rw [Bool.eq_false_iff]
    intro h
    obtain ⟨v, a1, -, a3⟩ := (empty_iff d _).1 h
    obtain ⟨t, b1, b2⟩ := filled d hd
    rw [last_tank_map change s.tanks d.part fun t ht => by rw [(hc t ht).1]] at a1
    rw [show (s.tanks.filter fun u => u.part == d.part).getLast? = Option.some t from b1] at a1
    obtain ⟨ht, part⟩ := List.mem_filter.1 (List.mem_of_getLast? b1)
    have := still t ht (List.any_eq_true.2 ⟨d, hd, by simpa using (beq_iff_eq.1 part).symm⟩)
    simp only [Option.map_some, Option.some.injEq, this] at a1
    subst a1
    linarith
  have keeps : ∀ x, Going s key front x → x.dropTanks = s.dropTanks →
      ∀ y, Lowered (fun t => ∀ f ∈ feedsOf s.engines, (front (key f)).uses t = false) s.tanks y →
      y = x.burn.tanks → x.keptDrops = s.dropTanks := by
    intro x _ hd y low e
    unfold Burning.keptDrops
    rw [hd, ← e]
    exact List.filter_eq_self.2 fun d hd => by rw [(intact y low).2 d hd]; rfl
  have someDrop : s.dropTanks ≠ [] := by
    intro c
    have : s.dropFlow = 0 := by rw [dropFlow_eq, c]; simp
    exact flow.ne' this
  have stays : ∀ x, Going s key front x → x.dropTanks = s.dropTanks → x.step < T - x.time →
      x.keptDrops = s.dropTanks := by
    intro x g hd h
    have a := going_advance p g (by linarith [p.step.trans_le g.step])
    rw [min_eq_left h.le] at a
    have a' : x.advance = x.step := le_antisymm a.2 a.1
    have b := going_burn (bigStep := setting.bigStep) p g
      (by rw [a']; exact p.step.trans_le g.step) (by rw [a']; linarith)
    exact keeps x g hd _ (lowered_trans g.low b.2.2.2.1) rfl
  have notYet : ∀ x : Burning ℝ, x.keptDrops = s.dropTanks → x.hasDropped = false := by
    intro x h
    unfold Burning.hasDropped
    rw [h]
    simp [someDrop]
  obtain ⟨x, j, g, hd, hT, near, run⟩ := going_glide (bigStep := setting.bigStep) p h0
    (fun x => x.dropTanks = s.dropTanks) rfl
    (fun x g hd h => notYet x (stays x g hd h)) (fun x g hd h => stays x g hd h)
  have flowOf : ∀ y : Burning ℝ, y.engines = s.engines → y.dropTanks = s.dropTanks →
      y.dropFlow = s.dropFlow := by
    intro y he hd
    rw [dropFlow_eq, dropFlow_eq, he, hd]
  have limit : ResourceModel.dropMass s / s.dropFlow = T := by
    unfold ResourceModel.dropMass
    rw [p.emptied, zero_add, ← dropMass, mul_div_cancel_left₀ _ flow.ne']
  have adv : x.advance ≤ T - x.time := by
    have := advance_le_drop x (by rw [hd]; exact someDrop)
      (by rw [flowOf x g.engines hd]; exact flow)
    rwa [flowOf x g.engines hd, g.dropMass, limit] at this
  obtain ⟨-, time, mass, low, -, -⟩ :=
    going_end (bigStep := setting.bigStep) p g hT near adv
  have kept : x.keptDrops = s.dropTanks := keeps x g hd _ low rfl
  let y := x.next setting.bigStep leaving
  have someX : x.engines ≠ [] := by rw [g.engines]; exact some
  have finish : ∃ m, ∀ n, m ≤ n → (y.run setting.bigStep leaving n).engines = [] ∧
      (y.run setting.bigStep leaving n).time = T ∧
      (y.run setting.bigStep leaving n).mass = s.mass - massFlow s.engines * T ∧
      (y.run setting.bigStep leaving n).tanks = y.tanks := by
    by_cases h : y.engines = []
    · exact ⟨0, fun n _ => by rw [run_done _ _ _ h]; exact ⟨h, time, mass, rfl⟩⟩
    · have engines : y.engines = s.engines := by
        have form : y.engines = if x.hasDropped || leaving.all (x.ended leaving ++ x.spent).contains
          then [] else x.engines.filter fun e => !(x.ended leaving ++ x.spent).contains e.number := rfl
        rw [g.engines, one'] at form
        rw [form] at h ⊢
        rw [one']
        split_ifs at h ⊢ with c
        · exact absurd rfl h
        · rw [List.filter_cons] at h ⊢
          split_ifs at h ⊢ with c'
          · rfl
          · exact absurd rfl h
      have drops : y.dropTanks = s.dropTanks := kept
      have none : (x.dropTanks.filter fun d => d.isEmpty x.burn.tanks) = [] :=
        List.filter_eq_nil_iff.2 fun d hd' => by
          have : d.isEmpty x.burn.tanks = false := (intact _ low).2 d (hd ▸ hd')
          simp [this]
      have whole : ResourceModel.dropMass y = ResourceModel.dropMass s := by
        rw [← g.dropMass]
        unfold ResourceModel.dropMass
        rw [drops, hd]
        have : y.emptiedMass = x.emptiedMass + total
            ((x.dropTanks.filter fun d => d.isEmpty x.burn.tanks).map (·.fuelMass)) := rfl
        rw [this, none, total_eq]; simp
      have stepY : 0 ≤ y.step := by
        show 0 ≤ if _ then setting.bigStep else x.step
        split_ifs
        exacts [h2.le, (p.step.trans_le g.step).le]
      have rateY : ∀ f ∈ feedsOf y.engines, 0 < f.rate := by rw [engines]; exact p.ready.rate
      have still : y.advance = 0 := by
        refine le_antisymm ?_ ?_
        · have := advance_le_drop y (by rw [drops]; exact someDrop)
            (by rw [flowOf y engines drops]; exact flow)
          rw [flowOf y engines drops, whole, limit] at this
          have t : y.time = T := time
          linarith
        · refine advance_ge y rateY 0 stepY (fun f hf => div_nonneg
            (stored_nonneg' _ _ (lowered_stocked low)) (rateY f hf).le) ?_
          have t : y.time = T := time
          rw [flowOf y engines drops, whole, t, add_zero]
          rw [div_eq_iff flow.ne'] at limit
          linarith
      have burn : y.burn = ⟨0, [], y.tanks⟩ := by
        unfold Burning.burn
        rw [lt_eq, still, num_zero]; simp
      have ended : y.ended leaving = leaving := by
        unfold Burning.ended
        rw [lt_eq, still, num_zero]; simp
      have done : (y.next setting.bigStep leaving).engines = [] := by
        show (if y.hasDropped || leaving.all (y.ended leaving ++ y.spent).contains then []
          else y.engines.filter fun e => !(y.ended leaving ++ y.spent).contains e.number) = _
        have : leaving.all (y.ended leaving ++ y.spent).contains = true := by
          rw [ended]
          exact List.all_eq_true.2 fun n hn => by simpa using Or.inl hn
        simp [this]
      refine ⟨1, fun n hn => ?_⟩
      obtain ⟨n, rfl⟩ := Nat.exists_eq_add_of_le hn
      rw [Nat.add_comm, run_next _ _ y h (by rw [show y.time = T from time]; exact most),
        run_done _ _ _ done]
      refine ⟨done, ?_, ?_, ?_⟩
      · show y.time + y.advance = T
        rw [still, add_zero]; exact time
      · show y.mass - y.burn.usedMass = _
        have none : y.burn.usedMass = 0 := by rw [burn]
        rw [none, sub_zero]; exact mass
      · show y.burn.tanks = _
        rw [burn]
  obtain ⟨m, finish⟩ := finish
  refine ⟨j + m, fun rounds hr => ?_⟩
  obtain ⟨r1, r2, r3, -, r5, r6, r7⟩ :=
    simulate_eq c { setting with rounds := rounds } stage spent tanks starts some
  have run' : s.run setting.bigStep leaving (rounds + 1) =
      y.run setting.bigStep leaving (rounds - j) := by
    rw [show rounds + 1 = j + ((rounds - j) + 1) by omega, run,
      run_next _ _ x someX (hT.trans most)]
  obtain ⟨f1, f2, f3, f4⟩ := finish (rounds - j) (by omega)
  rw [← run'] at f1 f2 f3 f4
  refine ⟨r3.trans f2, r7.trans f1, ?_, fun t ht hd => ?_⟩
  · rw [r2, r1, ← one]; exact f3
  · rw [r5] at ht
    rw [r6]
    show t ∈ (s.run setting.bigStep leaving (rounds + 1)).tanks
    rw [f4]
    exact (intact _ low).1 t ht hd

end ResourceModel
