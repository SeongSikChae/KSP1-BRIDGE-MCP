module

public import Mathlib.Tactic
public import PropulsionModel.Real
public import StructureModel.Frame
public import StructureModel.Swing

/-! 다른 증명이 가져다 쓰는 정리. 요구사항 ID 이름의 정리는 `StructureRequirements`에 있다. -/

@[expose] public section

namespace StructureModel

open OrbitModel AeroModel PropulsionModel

/-! ## `ℝ`에서 본 연산 -/

private theorem num_zero : @OfNat.ofNat ℝ 0 (wholeLiteral 0) = (0 : ℝ) := Nat.cast_zero
private theorem num_whole (n : ℕ) [n.AtLeastTwo] :
    @OfNat.ofNat ℝ n (wholeLiteral n) = (OfNat.ofNat n : ℝ) := rfl
private theorem lt_eq (a b : ℝ) : OrderedNum.lt a b = decide (a < b) := by
  rw [Bool.eq_iff_iff]; simp [OrderedNum.lt]
private theorem total_eq (values : List ℝ) : total values = values.sum := by
  induction values with
  | nil => exact num_zero
  | cons x rest ih => simp only [total, List.foldr_cons, List.sum_cons] at ih ⊢
                      rw [ih]

/-! ## 접합을 더 단단하게 할 때 -/

/-- `a`는 `b`보다 단단하지 않다. -/
def Hold.IsNoFirmerThan (a b : Hold ℝ) : Prop :=
  match a, b with
  | _, .fixed => True
  | .fixed, .spring _ => False
  | .spring soft, .spring firm => soft ≤ firm

/-- 용수철이면 강성이 0보다 크다. -/
def Hold.IsSound (h : Hold ℝ) : Prop :=
  match h with
  | .fixed => True
  | .spring stiffness => 0 < stiffness

/-- 어느 접합이나 굽힘에 버티는 강성이 0보다 크다. -/
theorem joint_bend_sound (j : Joint) (hc : 0 < j.contacts) : (j.bend : Hold ℝ).IsSound := by
  have h : (0 : ℝ) < j.turnStiffness := by
    have h8 : @OfScientific.ofScientific ℝ decimalLiteral 8 true 1 = (8 : ℝ) / ((10 ^ 1 : ℕ) : ℝ) :=
      rfl
    have h1 : (0 : ℝ) < Num.ofNat j.size + @OfNat.ofNat ℝ 1 (wholeLiteral 1) :=
      add_pos_of_nonneg_of_pos (Nat.cast_nonneg j.size) (by
        rw [show @OfNat.ofNat ℝ 1 (wholeLiteral 1) = (1 : ℝ) from Nat.cast_one]; exact one_pos)
    unfold Joint.turnStiffness Joint.sizeFactor
    simp only [num_whole]
    cases j.attach
    · simp only; positivity
    · simp only [h8]; positivity
  unfold Joint.bend
  split_ifs
  · trivial
  · exact mul_pos (Nat.cast_pos.mpr hc) h

private theorem give_nonneg {h : Hold ℝ} (hs : h.IsSound) {x : ℝ} (hx : 0 ≤ x) : 0 ≤ h.give x := by
  cases h with
  | fixed => exact num_zero.ge
  | spring k => exact div_nonneg hx (le_of_lt hs)

private theorem give_firmer {a b : Hold ℝ} (ha : a.IsSound) (h : a.IsNoFirmerThan b) {x : ℝ}
    (hx : 0 ≤ x) : b.give x ≤ a.give x := by
  cases b with
  | fixed => exact num_zero.le.trans (give_nonneg ha hx)
  | spring firm =>
    cases a with
    | fixed => exact h.elim
    | spring soft => exact div_le_div_of_nonneg_left hx ha h

/-- 줄이 바깥쪽으로 이어진다: 어느 접합에서도 그 바깥 부품들의 질량 중심이 접합보다 안쪽에 있지 않다. -/
def IsOutward : List (Link ℝ) → Prop
  | [] => True
  | l :: rest => (∀ q ∈ l :: rest, l.jointAt ≤ q.center) ∧ IsOutward rest

/-- `b`는 접합만 `a`보다 무르지 않은 것으로 바꾼 줄이다. -/
def IsStiffened : List (Link ℝ) → List (Link ℝ) → Prop :=
  List.Forall₂ fun a b => b = { a with hold := b.hold } ∧ a.hold.IsNoFirmerThan b.hold

private theorem momentAt_eq (place : ℝ) (links : List (Link ℝ)) :
    momentAt place links = (links.map fun l => l.force * (l.center - place) + l.torque).sum :=
  total_eq _

private theorem momentAt_nonneg {place : ℝ} {links : List (Link ℝ)}
    (hp : ∀ q ∈ links, place ≤ q.center) (hf : ∀ q ∈ links, 0 ≤ q.force ∧ 0 ≤ q.torque) :
    0 ≤ momentAt place links := by
  rw [momentAt_eq]
  refine List.sum_nonneg fun x hx => ?_
  obtain ⟨q, hq, rfl⟩ := List.mem_map.1 hx
  exact add_nonneg (mul_nonneg (hf q hq).1 (sub_nonneg.2 (hp q hq))) (hf q hq).2

private theorem momentAt_stiffened {place : ℝ} {a b : List (Link ℝ)} (h : IsStiffened a b) :
    momentAt place b = momentAt place a := by
  rw [momentAt_eq, momentAt_eq]
  induction h with
  | nil => rfl
  | cons h _ ih => rw [List.map_cons, List.map_cons, List.sum_cons, List.sum_cons, ih, h.1]

/-- 안쪽에서 `tilt`만큼 기운 줄의 끝의 기울기. -/
private noncomputable def tipFrom (tilt : ℝ) : List (Link ℝ) → ℝ
  | [] => tilt
  | l :: rest => tipFrom (tilt + l.hold.give (momentAt l.jointAt (l :: rest))) rest

private theorem tipFrom_eq (links : List (Link ℝ)) : ∀ tilt offset : ℝ,
    ((bendFrom tilt offset links).getLast?.map Bent.tilt).getD tilt = tipFrom tilt links := by
  induction links with
  | nil => intro _ _; rfl
  | cons l rest ih =>
    intro tilt offset
    cases rest with
    | nil => rfl
    | cons q rest =>
      have h := ih (tilt + l.hold.give (momentAt l.jointAt (l :: q :: rest)))
        (offset + l.hold.give (momentAt l.jointAt (l :: q :: rest)) * l.jointAt)
      simp only [bendFrom, tipFrom, List.getLast?_cons_cons] at h ⊢
      rw [← h]
      cases hg : (List.getLast? (_ :: bendFrom _ _ rest)) with
      | none => simp at hg
      | some x => rfl

private theorem tipTilt_eq (links : List (Link ℝ)) : tipTilt links = tipFrom 0 links := by
  have h := tipFrom_eq links 0 0
  unfold tipTilt bend
  rw [num_zero]
  exact h

private theorem tipFrom_le {a b : List (Link ℝ)} (h : IsStiffened a b) :
    ∀ {s t : ℝ}, 0 ≤ s → s ≤ t → IsOutward a → (∀ q ∈ a, q.hold.IsSound) →
      (∀ q ∈ b, q.hold.IsSound) → (∀ q ∈ a, 0 ≤ q.force ∧ 0 ≤ q.torque) →
      0 ≤ tipFrom s b ∧ tipFrom s b ≤ tipFrom t a := by
  induction h with
  | nil => intro s t h0 hst _ _ _ _; exact ⟨h0, hst⟩
  | @cons x y xs ys hxy hrest ih =>
    intro s t h0 hst ho ha hb hf
    have hm : momentAt y.jointAt (y :: ys) = momentAt x.jointAt (x :: xs) := by
      rw [show y.jointAt = x.jointAt from by rw [hxy.1]]
      exact momentAt_stiffened (List.Forall₂.cons hxy hrest)
    have h1 : 0 ≤ momentAt x.jointAt (x :: xs) := momentAt_nonneg ho.1 hf
    have h2 := give_nonneg (hb y (List.mem_cons_self ..)) h1
    have h3 := give_firmer (ha x (List.mem_cons_self ..)) hxy.2 h1
    simp only [tipFrom, hm]
    exact ih (add_nonneg h0 h2) (add_le_add hst h3) ho.2
      (fun q hq => ha q (List.mem_cons_of_mem _ hq)) (fun q hq => hb q (List.mem_cons_of_mem _ hq))
      fun q hq => hf q (List.mem_cons_of_mem _ hq)

/-- 줄이 한쪽으로만 하중을 받으면, 접합들을 더 단단하게 해도 끝의 기울기가 늘지 않는다. -/
theorem stiffer_tilts_less {soft firm : List (Link ℝ)} (h : IsStiffened soft firm)
    (ho : IsOutward soft) (hs : ∀ l ∈ soft, l.hold.IsSound) (hf : ∀ l ∈ firm, l.hold.IsSound)
    (hl : ∀ l ∈ soft, 0 ≤ l.force ∧ 0 ≤ l.torque) :
    0 ≤ tipTilt firm ∧ tipTilt firm ≤ tipTilt soft := by
  rw [tipTilt_eq, tipTilt_eq]
  exact tipFrom_le h le_rfl le_rfl ho hs hf hl

/-! ## 접합을 더할 때 -/

/-- 접합의 용수철 강성이 모두 0보다 크다. -/
def TiesSound (ties : List Tie) : Prop := ∀ t ∈ ties, t.bend.IsSound

private noncomputable def resistance (ties : List Tie) (moves trial : ℕ → Move) : ℝ :=
  (ties.map fun t => t.resist moves trial).sum

private theorem resist_spread {t : Tie} (h : t.bend.IsSound) (m n : ℕ → Move) :
    2 * t.resist m n ≤ t.resist m m + t.resist n n ∧ 0 ≤ t.resist m m := by
  obtain ⟨one, other, point, hold⟩ := t
  cases hold with
  | fixed => simp [Tie.resist]
  | spring k =>
    have hk : 0 < k := h
    simp only [Tie.resist]
    constructor
    · nlinarith [mul_nonneg hk.le (sq_nonneg ((m other).turn - (m one).turn -
        ((n other).turn - (n one).turn)))]
    · nlinarith [mul_nonneg hk.le (sq_nonneg ((m other).turn - (m one).turn))]

private theorem resistance_spread {ties : List Tie} (h : TiesSound ties) (m n : ℕ → Move) :
    2 * resistance ties m n ≤ resistance ties m m + resistance ties n n ∧
      0 ≤ resistance ties m m := by
  induction ties with
  | nil => simp [resistance]
  | cons t rest ih =>
    have h1 := resist_spread (h t (List.mem_cons_self ..)) m n
    have h2 := ih fun q hq => h q (List.mem_cons_of_mem _ hq)
    simp only [resistance, List.map_cons, List.sum_cons] at h2 ⊢
    constructor <;> linarith [h1.1, h1.2, h2.1, h2.2]

/-- 접합을 더해도 같은 하중에서 하중이 미는 쪽으로 움직인 만큼은 늘지 않는다. -/
theorem added_ties_yield_less {ties added : List Tie} {held : ℕ → Prop} {centers : ℕ → Planar}
    {pushes : List Push} {before after : ℕ → Move} (hs : TiesSound (ties ++ added))
    (hb : Rests ties held centers pushes before)
    (ha : Rests (ties ++ added) held centers pushes after) :
    0 ≤ yielding pushes after ∧ yielding pushes after ≤ yielding pushes before := by
  have fits : Fits ties held centers after :=
    ⟨ha.1.1, fun t ht => ha.1.2 t (List.mem_append_left _ ht)⟩
  have e1 := hb.2 before hb.1
  have e2 := hb.2 after fits
  have e3 := ha.2 after ha.1
  rw [total_eq] at e1 e2 e3
  rw [List.map_append, List.sum_append] at e3
  have s1 := resistance_spread (fun t ht => hs t (List.mem_append_left _ ht)) before after
  have s2 := (resistance_spread (fun t ht => hs t (List.mem_append_left _ ht)) after after).2
  have s3 := (resistance_spread (fun t ht => hs t (List.mem_append_right _ ht)) after after).2
  unfold resistance at s1 s2 s3
  constructor <;> linarith [s1.1]

/-! ## 두 덩어리의 흔들림 -/

private theorem cos_deriv (w t : ℝ) :
    HasDerivAt (fun u => Real.cos (w * u)) (-Real.sin (w * t) * w) t := by
  simpa using ((hasDerivAt_id' t).const_mul w).cos

private theorem sin_deriv (w t : ℝ) :
    HasDerivAt (fun u => Real.sin (w * u)) (Real.cos (w * t) * w) t := by
  simpa using ((hasDerivAt_id' t).const_mul w).sin

/-- 되돌리는 세기가 꺾인 만큼에 비례하는 흔들림은 사인 곡선이다. -/
private theorem harmonic {w : ℝ} (hw : 0 < w) {f g : ℝ → ℝ} (h1 : ∀ t, HasDerivAt f (g t) t)
    (h2 : ∀ t, HasDerivAt g (-(w ^ 2 * f t)) t) (t : ℝ) :
    f t = f 0 * Real.cos (w * t) + g 0 / w * Real.sin (w * t) := by
  let p : ℝ → ℝ := fun t => f 0 * Real.cos (w * t) + g 0 / w * Real.sin (w * t)
  let q : ℝ → ℝ := fun t => -(f 0 * w * Real.sin (w * t)) + g 0 * Real.cos (w * t)
  have hp : ∀ t, HasDerivAt p (q t) t := fun t => by
    convert ((cos_deriv w t).const_mul (f 0)).add ((sin_deriv w t).const_mul (g 0 / w)) using 1
    simp only [q]; field_simp
  have hq : ∀ t, HasDerivAt q (-(w ^ 2 * p t)) t := fun t => by
    convert ((sin_deriv w t).const_mul (f 0 * w)).neg.add
      ((cos_deriv w t).const_mul (g 0)) using 1
    simp only [p]; field_simp; ring
  let e : ℝ → ℝ := fun t => w ^ 2 * (f t - p t) ^ 2 + (g t - q t) ^ 2
  have he : ∀ t, HasDerivAt e 0 t := fun t => by
    convert ((((h1 t).sub (hp t)).pow 2).const_mul (w ^ 2)).add (((h2 t).sub (hq t)).pow 2) using 1
    simp only [Pi.sub_apply]; push_cast; ring
  have h0 : e t = e 0 :=
    is_const_of_deriv_eq_zero (fun t => (he t).differentiableAt) (fun t => (he t).deriv) t 0
  have hz : e 0 = 0 := by simp [e, p, q]
  have h3 : w ^ 2 * (f t - p t) ^ 2 + (g t - q t) ^ 2 = 0 := h0.trans hz
  have h4 : (f t - p t) ^ 2 = 0 := by
    have := sq_nonneg (g t - q t)
    have := mul_nonneg (sq_nonneg w) (sq_nonneg (f t - p t))
    have : w ^ 2 * (f t - p t) ^ 2 = 0 := by linarith
    exact (mul_eq_zero.1 this).resolve_left (pow_ne_zero 2 hw.ne')
  exact sub_eq_zero.1 (pow_eq_zero_iff two_ne_zero |>.1 h4)

private theorem harmonic_period {w : ℝ} (hw : 0 < w) {f g : ℝ → ℝ}
    (h1 : ∀ t, HasDerivAt f (g t) t) (h2 : ∀ t, HasDerivAt g (-(w ^ 2 * f t)) t)
    (hf : ∃ t, f t ≠ 0) : IsPeriodOf (2 * Real.pi / w) f := by
  have form := harmonic hw h1 h2
  refine ⟨by positivity, fun t => ?_, fun s hs hlt hper => ?_⟩
  · rw [form (t + _), form t, show w * (t + 2 * Real.pi / w) = w * t + 2 * Real.pi by field_simp,
      Real.cos_add_two_pi, Real.sin_add_two_pi]
  · have hg : g s = g 0 := by
      have shifted : HasDerivAt (fun u => f (u + s)) (g s) 0 := by
        have := h1 (0 + s)
        simpa using this.comp_add_const 0 s
      rw [show (fun u => f (u + s)) = f from funext hper] at shifted
      exact shifted.unique (h1 0)
    have hfs : f s = f 0 := by simpa using hper 0
    have formg : g s = -(f 0 * w * Real.sin (w * s)) + g 0 * Real.cos (w * s) := by
      have hd : HasDerivAt f (-(f 0 * w * Real.sin (w * s)) + g 0 * Real.cos (w * s)) s := by
        rw [show f = fun t => f 0 * Real.cos (w * t) + g 0 / w * Real.sin (w * t) from funext form]
        convert ((cos_deriv w s).const_mul (f 0)).add ((sin_deriv w s).const_mul (g 0 / w)) using 1
        simp only [mul_zero, Real.cos_zero, Real.sin_zero]
        field_simp
        ring
      exact (h1 s).unique hd
    have a1 := form s
    rw [hfs] at a1
    rw [hg] at formg
    have hcos : Real.cos (w * s) < 1 := by
      have b1 : 0 < w * s := mul_pos hw hs
      have b2 : w * s < 2 * Real.pi := by rw [lt_div_iff₀ hw] at hlt; linarith
      refine lt_of_le_of_ne (Real.cos_le_one _) fun h => ?_
      exact b1.ne' ((Real.cos_eq_one_iff_of_lt_of_lt (by linarith [Real.pi_pos]) b2).1 h)
    have hz : (w ^ 2 * f 0 ^ 2 + g 0 ^ 2) * (1 - Real.cos (w * s)) = 0 := by
      have a2 : w * f 0 = f 0 * w * Real.cos (w * s) + g 0 * Real.sin (w * s) := by
        field_simp at a1
        linear_combination a1
      linear_combination (w * f 0) * a2 + g 0 * formg
    have hs0 : w ^ 2 * f 0 ^ 2 + g 0 ^ 2 = 0 :=
      (mul_eq_zero.1 hz).resolve_right (sub_pos.2 hcos).ne'
    have hf0 : f 0 = 0 := by
      have := sq_nonneg (g 0)
      have := mul_nonneg (sq_nonneg w) (sq_nonneg (f 0))
      have : w ^ 2 * f 0 ^ 2 = 0 := by linarith
      exact pow_eq_zero_iff two_ne_zero |>.1 ((mul_eq_zero.1 this).resolve_left (pow_ne_zero 2 hw.ne'))
    have hg0 : g 0 = 0 := by
      rw [hf0] at hs0
      exact pow_eq_zero_iff two_ne_zero |>.1 (by simpa using hs0)
    obtain ⟨t, ht⟩ := hf
    exact ht (by rw [form t, hf0, hg0]; simp)

/-- 유효 관성이 `effective`인 흔들림의 주기. -/
private theorem spring_period {stiffness effective : ℝ} (hk : 0 < stiffness) (he : 0 < effective)
    {f g : ℝ → ℝ} (h1 : ∀ t, HasDerivAt f (g t) t)
    (h2 : ∀ t, HasDerivAt g (-(stiffness * f t) / effective) t) (hf : ∃ t, f t ≠ 0) :
    IsPeriodOf (2 * Real.pi * Real.sqrt (effective / stiffness)) f := by
  have hw : 0 < Real.sqrt (stiffness / effective) := Real.sqrt_pos.2 (div_pos hk he)
  have h := harmonic_period hw h1 (fun t => by
    convert h2 t using 1
    rw [Real.sq_sqrt (div_pos hk he).le]; ring) hf
  convert h using 1
  rw [div_eq_mul_inv (2 * Real.pi), ← Real.sqrt_inv, inv_div]

/-- 두 덩어리의 줄에 쓰는 값의 범위. -/
structure Link.IsSound (l : Link ℝ) : Prop where
  mass : 0 < l.mass
  inertia : 0 < l.inertia

/-- 붙들린 접합에 달린 덩어리의 유효 관성. -/
def heldInertia (l : Link ℝ) : ℝ := l.mass * (l.center - l.jointAt) ^ 2 + l.inertia

private theorem heldInertia_pos {l : Link ℝ} (h : l.IsSound) : 0 < heldInertia l :=
  add_pos_of_nonneg_of_pos (mul_nonneg h.mass.le (sq_nonneg _)) h.inertia

private theorem swing_held {l : Link ℝ} (hl : l.IsSound) {stiffness : ℝ} (hk : 0 < stiffness)
    {drop tilt : ℝ → ℝ} (h : IsHeldSwing l stiffness drop tilt) (hf : ∃ t, tilt t ≠ 0) :
    IsPeriodOf (2 * Real.pi * Real.sqrt (heldInertia l / stiffness)) tilt := by
  obtain ⟨joined, reaction, dropRate, tiltRate, hm⟩ := h
  have hr : ∀ t, dropRate t = -(tiltRate t * (l.jointAt - l.center)) := fun t => by
    have hd : HasDerivAt drop (-(tiltRate t * (l.jointAt - l.center))) t := by
      rw [show drop = fun u => -(tilt u * (l.jointAt - l.center)) from
        funext fun u => by linarith [joined u]]
      exact ((hm t).2.2.1.mul_const _).neg
    exact (hm t).1.unique hd
  refine spring_period hk (heldInertia_pos hl) (fun t => (hm t).2.2.1) (fun t => ?_) hf
  have hd : HasDerivAt dropRate (-(((l.jointAt - l.center) * reaction t - stiffness * tilt t) /
      l.inertia * (l.jointAt - l.center))) t := by
    rw [show dropRate = fun u => -(tiltRate u * (l.jointAt - l.center)) from funext hr]
    exact ((hm t).2.2.2.mul_const _).neg
  have e := (hm t).2.1.unique hd
  have pm := hl.mass.ne'
  have pi := hl.inertia.ne'
  have pe := (heldInertia_pos hl).ne'
  convert (hm t).2.2.2 using 1
  unfold heldInertia at pe ⊢
  rw [div_eq_div_iff pe pi]
  field_simp at e
  linear_combination -(l.jointAt - l.center) * e

private theorem period_value (links : List (Link ℝ)) {strain motion : ℝ} (shape : List (Bent ℝ))
    (hs : 0 < strain) (hm : (List.zipWith (fun l b => l.mass * b.drop * b.drop +
      l.inertia * b.tilt * b.tilt) links shape).sum = motion) :
    shapePeriod links strain shape = some (2 * Real.pi * Real.sqrt (motion / strain)) := by
  simp only [shapePeriod, total_eq, hm, num_zero, lt_eq, hs, decide_true, ite_true]
  rfl

private theorem held_estimate {l : Link ℝ} {stiffness : ℝ} (hk : 0 < stiffness)
    (hm : momentAt l.jointAt [l] ≠ 0) :
    heldPeriod [{ l with hold := .spring stiffness }] =
      some (2 * Real.pi * Real.sqrt (heldInertia l / stiffness)) := by
  have hm' : momentAt l.jointAt [{ l with hold := .spring stiffness }] = momentAt l.jointAt [l] := by
    simp [momentAt_eq]
  have hp : 0 < momentAt l.jointAt [l] / stiffness * momentAt l.jointAt [l] := by
    rw [div_mul_eq_mul_div]; exact div_pos (mul_self_pos.2 hm) hk
  have hs : strainOf (bend [{ l with hold := .spring stiffness }]) =
      momentAt l.jointAt [l] / stiffness * momentAt l.jointAt [l] := by
    simp [strainOf, bend, bendFrom, total_eq, hm', Hold.give]
  unfold heldPeriod
  simp only [hs]
  rw [period_value _ _ hp rfl]
  congr 3
  simp only [bend, bendFrom, Hold.give, hm', num_zero, List.zipWith_cons_cons, List.zipWith_nil_left,
    List.sum_cons, List.sum_nil, heldInertia]
  field_simp
  ring

/-- 서로에게만 이어진 두 덩어리가 접합에서 꺾일 때의 유효 관성. -/
noncomputable def freeInertia (a b : Link ℝ) : ℝ :=
  let reduced := a.mass * b.mass / (a.mass + b.mass)
  (a.inertia * b.inertia + reduced * ((b.jointAt - a.center) ^ 2 * b.inertia +
    (b.jointAt - b.center) ^ 2 * a.inertia)) /
    (a.inertia + b.inertia + reduced * (b.center - a.center) ^ 2)

private theorem freeInertia_pos {a b : Link ℝ} (ha : a.IsSound) (hb : b.IsSound) :
    0 < freeInertia a b := by
  have h1 := ha.mass; have h2 := hb.mass; have h3 := ha.inertia; have h4 := hb.inertia
  unfold freeInertia
  positivity

private theorem swing_free {a b : Link ℝ} (ha : a.IsSound) (hb : b.IsSound) {stiffness : ℝ}
    (hk : 0 < stiffness) {dropA tiltA dropB tiltB : ℝ → ℝ}
    (h : IsFreeSwing a b stiffness dropA tiltA dropB tiltB) (hf : ∃ t, tiltB t - tiltA t ≠ 0) :
    IsPeriodOf (2 * Real.pi * Real.sqrt (freeInertia a b / stiffness))
      fun t => tiltB t - tiltA t := by
  obtain ⟨joined, reaction, ⟨dropRateB, tiltRateB, hB⟩, ⟨dropRateA, tiltRateA, hA⟩⟩ := h
  have hr : ∀ t, dropRateB t + tiltRateB t * (b.jointAt - b.center) =
      dropRateA t + tiltRateA t * (b.jointAt - a.center) := fun t => by
    have h1 := (hB t).1.add ((hB t).2.2.1.mul_const (b.jointAt - b.center))
    have h2 := (hA t).1.add ((hA t).2.2.1.mul_const (b.jointAt - a.center))
    exact h1.unique (h2.congr_of_eventuallyEq (Filter.Eventually.of_forall joined))
  refine spring_period hk (freeInertia_pos ha hb) (fun t => (hB t).2.2.1.sub (hA t).2.2.1)
    (fun t => ?_) hf
  have h1 := (hB t).2.1.add ((hB t).2.2.2.mul_const (b.jointAt - b.center))
  have h2 := (hA t).2.1.add ((hA t).2.2.2.mul_const (b.jointAt - a.center))
  have e := h1.unique (h2.congr_of_eventuallyEq (Filter.Eventually.of_forall hr))
  convert (hB t).2.2.2.sub (hA t).2.2.2 using 1
  have pa := ha.mass; have pb := hb.mass; have qa := ha.inertia; have qb := hb.inertia
  have hd : 0 < (a.mass + b.mass) * (a.inertia * b.inertia) + a.mass * b.mass *
      ((b.jointAt - a.center) ^ 2 * b.inertia + (b.jointAt - b.center) ^ 2 * a.inertia) := by
    positivity
  have hj : 0 < (a.mass + b.mass) * (a.inertia + b.inertia) + a.mass * b.mass *
      (b.center - a.center) ^ 2 := by positivity
  have hi : freeInertia a b = ((a.mass + b.mass) * (a.inertia * b.inertia) + a.mass * b.mass *
      ((b.jointAt - a.center) ^ 2 * b.inertia + (b.jointAt - b.center) ^ 2 * a.inertia)) /
      ((a.mass + b.mass) * (a.inertia + b.inertia) + a.mass * b.mass *
        (b.center - a.center) ^ 2) := by
    have hm : 0 < a.mass + b.mass := add_pos pa pb
    have hk : 0 < a.inertia + b.inertia + a.mass * b.mass / (a.mass + b.mass) *
        (b.center - a.center) ^ 2 := by positivity
    unfold freeInertia
    rw [div_eq_div_iff hk.ne' hj.ne']
    field_simp
  have es : reaction t * ((a.mass + b.mass) * (a.inertia * b.inertia) + a.mass * b.mass *
      ((b.jointAt - a.center) ^ 2 * b.inertia + (b.jointAt - b.center) ^ 2 * a.inertia)) =
      stiffness * (tiltB t - tiltA t) * (a.mass * b.mass) *
        ((b.jointAt - b.center) * a.inertia + (b.jointAt - a.center) * b.inertia) := by
    field_simp at e
    linear_combination e
  rw [hi, div_div_eq_mul_div, div_sub_div _ _ qb.ne' qa.ne', div_eq_div_iff hd.ne' (by positivity)]
  linear_combination -((b.jointAt - b.center) * a.inertia + (b.jointAt - a.center) * b.inertia) * es

private theorem free_motion {ma mb ia ib ca cb x kink : ℝ} (pa : 0 < ma) (pb : 0 < mb)
    (qa : 0 < ia) (qb : 0 < ib) :
    let center := (ma * ca + mb * cb) / (ma + mb)
    let around := ma * (ca - center) * (ca - center) + ia + (mb * (cb - center) * (cb - center) + ib)
    let drop := kink * cb - kink * x
    let shift := mb * drop / (ma + mb)
    let spin := (mb * drop * (cb - center) + ib * kink) / around
    ma * (0 - (shift + spin * (ca - center))) * (0 - (shift + spin * (ca - center))) +
        ia * (0 - spin) * (0 - spin) +
      (mb * (drop - (shift + spin * (cb - center))) * (drop - (shift + spin * (cb - center))) +
        ib * (kink - spin) * (kink - spin)) =
      kink ^ 2 * ((ia * ib + ma * mb / (ma + mb) * ((x - ca) ^ 2 * ib + (x - cb) ^ 2 * ia)) /
        (ia + ib + ma * mb / (ma + mb) * (cb - ca) ^ 2)) := by
  intro center around drop shift spin
  have hm : 0 < ma + mb := add_pos pa pb
  have hj : 0 < (ma + mb) * (ia + ib) + ma * mb * (cb - ca) ^ 2 := by positivity
  have h1 : ca - center = -(mb * (cb - ca) / (ma + mb)) := by simp only [center]; field_simp; ring
  have h2 : cb - center = ma * (cb - ca) / (ma + mb) := by simp only [center]; field_simp; ring
  have h3 : around = ((ma + mb) * (ia + ib) + ma * mb * (cb - ca) ^ 2) / (ma + mb) := by
    simp only [around, h1, h2]; field_simp; ring
  have h4 : ia + ib + ma * mb / (ma + mb) * (cb - ca) ^ 2 =
      ((ma + mb) * (ia + ib) + ma * mb * (cb - ca) ^ 2) / (ma + mb) := by field_simp
  have h5 : spin = (ma * mb * drop * (cb - ca) + (ma + mb) * ib * kink) /
      ((ma + mb) * (ia + ib) + ma * mb * (cb - ca) ^ 2) := by
    simp only [spin, h2, h3]; field_simp
  rw [h1, h2, h4, h5]
  simp only [shift, drop]
  field_simp
  ring

/-- 붙들리지 않은 두 덩어리의 접합이 꺾이면, 어림한 주기는 유효 관성과 강성으로 정한 값이다. -/
private theorem free_estimate {a b : Link ℝ} (ha : a.IsSound) (hb : b.IsSound) {stiffness : ℝ}
    (hk : 0 < stiffness)
    (hm : ∃ x ∈ bend (afloat [a, { b with hold := .spring stiffness }]), x.kink ≠ 0) :
    freePeriod [a, { b with hold := .spring stiffness }] =
      some (2 * Real.pi * Real.sqrt (freeInertia a b / stiffness)) := by
  obtain ⟨moment, hs⟩ : ∃ moment, bend (afloat [a, { b with hold := .spring stiffness }]) =
      [⟨momentAt a.jointAt (afloat [a, { b with hold := .spring stiffness }]), 0, 0, 0⟩,
        ⟨moment, moment / stiffness, moment / stiffness,
          moment / stiffness * b.center - moment / stiffness * b.jointAt⟩] := by
    refine ⟨momentAt b.jointAt (afloat [a, { b with hold := .spring stiffness }]).tail, ?_⟩
    simp only [bend, afloat, List.map_cons, List.map_nil, bendFrom, Hold.give, num_zero, zero_add,
      zero_mul, sub_self]
    rfl
  rw [hs] at hm
  have hn : moment ≠ 0 := by
    rintro rfl
    simp at hm
  have hp : 0 < moment / stiffness * moment := by
    rw [div_mul_eq_mul_div]; exact div_pos (mul_self_pos.2 hn) hk
  unfold freePeriod
  rw [hs]
  have hst : strainOf [(⟨momentAt a.jointAt (afloat [a, { b with hold := .spring stiffness }]), 0,
      0, 0⟩ : Bent ℝ), ⟨moment, moment / stiffness, moment / stiffness,
        moment / stiffness * b.center - moment / stiffness * b.jointAt⟩] =
      moment / stiffness * moment := by
    simp [strainOf, total_eq]
  simp only [hst]
  rw [period_value _ _ hp rfl]
  congr 3
  have key := free_motion (ca := a.center) (cb := b.center) (x := b.jointAt)
    (kink := moment / stiffness) ha.mass hb.mass ha.inertia hb.inertia
  simp only [recentered, whole, total_eq, List.map_cons, List.map_nil, List.zipWith_cons_cons,
    List.zipWith_nil_left, List.sum_cons, List.sum_nil, add_zero, mul_zero, zero_mul, zero_add]
  simp only at key
  rw [key]
  unfold freeInertia
  field_simp

/-- 붙들린 접합 하나에 달린 덩어리가 그 접합에서 꺾이면, 어림한 주기가 그 흔들림의 주기다. -/
theorem held_period_exact {l : Link ℝ} (hl : l.IsSound) {stiffness : ℝ} (hk : 0 < stiffness)
    (hm : ∃ x ∈ bend [{ l with hold := .spring stiffness }], x.kink ≠ 0) :
    ∃ period, heldPeriod [{ l with hold := .spring stiffness }] = some period ∧
      ∀ drop tilt : ℝ → ℝ, IsHeldSwing l stiffness drop tilt → (∃ t, tilt t ≠ 0) →
        IsPeriodOf period tilt := by
  refine ⟨_, held_estimate hk ?_, fun _ _ h hf => swing_held hl hk h hf⟩
  intro h0
  have hm' : momentAt l.jointAt [{ l with hold := .spring stiffness }] = momentAt l.jointAt [l] := by
    simp [momentAt_eq]
  simp [bend, bendFrom, Hold.give, hm', h0] at hm

/-- 붙들리지 않은 두 덩어리가 받는 힘이 접합을 꺾으면, 어림한 주기가 그 둘이 접합에서 흔들리는 주기다. -/
theorem free_period_exact {a b : Link ℝ} (ha : a.IsSound) (hb : b.IsSound) {stiffness : ℝ}
    (hk : 0 < stiffness)
    (hm : ∃ x ∈ bend (afloat [a, { b with hold := .spring stiffness }]), x.kink ≠ 0) :
    ∃ period, freePeriod [a, { b with hold := .spring stiffness }] = some period ∧
      ∀ dropA tiltA dropB tiltB : ℝ → ℝ, IsFreeSwing a b stiffness dropA tiltA dropB tiltB →
        (∃ t, tiltB t - tiltA t ≠ 0) → IsPeriodOf period fun t => tiltB t - tiltA t :=
  ⟨_, free_estimate ha hb hk hm, fun _ _ _ _ h hf => swing_free ha hb hk h hf⟩

end StructureModel
