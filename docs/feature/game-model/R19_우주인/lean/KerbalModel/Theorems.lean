module

public import DescentModel.Theorems
public import WheelModel.Real
public import AttitudeModel.Real
public import PropulsionModel.Theorems
public import KerbalModel.Jetpack
public import KerbalModel.Consciousness
public import KerbalModel.Chute
public import KerbalModel.Work

/-! 분사팩으로 얻는 속도 변화, 중력가속도로 의식을 잃는 때, 안전한 충돌 속력의 정리. -/

@[expose] public section

namespace KerbalModel

open OrbitModel AeroModel PropulsionModel DescentModel WheelModel

/-! ## `ℝ`에서 본 연산 -/

private theorem num_zero : @OfNat.ofNat ℝ 0 (wholeLiteral 0) = (0 : ℝ) := Nat.cast_zero

private theorem num_one : @OfNat.ofNat ℝ 1 (wholeLiteral 1) = (1 : ℝ) := Nat.cast_one

private theorem num_ofNat (n : ℕ) [n.AtLeastTwo] :
    @OfNat.ofNat ℝ n (wholeLiteral n) = (OfNat.ofNat n : ℝ) := rfl

private theorem greatest_eq (a b : ℝ) : greatest a b = max a b := by
  unfold greatest
  rw [lt_eq]
  by_cases h : a < b
  · simp [h, h.le]
  · simp [h, not_lt.mp h]

private theorem total_cons (x : ℝ) (rest : List ℝ) : total (x :: rest) = x + total rest := rfl

private theorem total_nil : total ([] : List ℝ) = 0 := num_zero

/-! ## 분사팩 -/

private theorem norm_smul {c : ℝ} (hc : 0 ≤ c) (v : V3 ℝ) : (c • v).norm = c * v.norm := by
  have h : (c • v).dot (c • v) = c ^ 2 * v.dot v := by
    change c * v.x * (c * v.x) + c * v.y * (c * v.y) + c * v.z * (c * v.z) =
      c ^ 2 * (v.x * v.x + v.y * v.y + v.z * v.z)
    ring
  change √((c • v).dot (c • v)) = c * √(v.dot v)
  rw [h, Real.sqrt_mul (sq_nonneg c), Real.sqrt_sq hc]

private theorem fuelRate_push (p : Jetpack ℝ) (c : PackControl ℝ) (fuel : ℝ) (hl : 0 < c.limit)
    (ht : c.turn.norm = 0) (hpush : c.canPush fuel = true) :
    p.fuelRate c fuel = p.consumption * (c.limit * c.push.norm) := by
  simp [Jetpack.fuelRate, hpush, ht, norm_smul hl.le, num_zero]

/-- 추진제를 다 쓸 때까지 한 방향으로 밀면 얻는 속도 변화. -/
theorem push_gain (p : Jetpack ℝ) (c : PackControl ℝ) (l : PackLoad ℝ) (duration : ℝ)
    (velocity : ℝ → V3 ℝ) (hp : 0 < p.linearPower) (hs : 0 < p.forceScale)
    (hc : 0 < p.consumption) (hd : 0 < p.density) (hl : 0 < c.limit) (hv : 0 < c.push.norm)
    (ht : c.turn.norm = 0) (hpush : c.canPush l.fuel = true) (hm : l.fuel * p.density < l.mass)
    (htime : p.fuelRate c l.fuel * duration = l.fuel)
    (h : IsBurn l.mass (p.fuelRate c l.fuel * p.density) (p.force c l.fuel).norm (unit c.push)
      duration velocity) :
    velocity duration - velocity 0 = p.availableDeltaV l • unit c.push := by
  have hfuel : 0 < l.fuel := by
    simp only [PackControl.canPush, Bool.and_eq_true, lt_eq, decide_eq_true_eq, num_zero] at hpush
    exact hpush.2
  have hrate := fuelRate_push p c l.fuel hl ht hpush
  have hpos : 0 < p.fuelRate c l.fuel := by rw [hrate]; positivity
  have hduration : 0 ≤ duration := by
    by_contra hneg
    nlinarith [mul_neg_of_pos_of_neg hpos (not_le.mp hneg)]
  have hmass : massAfter l.mass (p.fuelRate c l.fuel * p.density) duration =
      l.mass - l.fuel * p.density := by
    unfold massAfter
    linear_combination (-p.density) * htime
  have hforce : (p.force c l.fuel).norm =
      c.limit * p.linearPower * p.forceScale * c.push.norm := by
    rw [Jetpack.force, ite_eq_left hpush, norm_smul (by positivity)]
  have hgain := velocity_gain l.mass (p.fuelRate c l.fuel * p.density) (p.force c l.fuel).norm
    (p.exhaustSpeed / OrbitModel.standardGravity) duration (unit c.push) velocity hduration
    (by positivity) (by rw [hmass]; linarith)
    (by
      rw [div_mul_cancel₀ _ standardGravity_pos.ne', hforce, hrate, Jetpack.exhaustSpeed]
      field_simp) h
  rw [hgain, hmass, Jetpack.availableDeltaV]

/-! ## 중력가속도 -/

section Strain

variable {tolerance : ℝ}

private theorem faint_eq (tolerance : ℝ) : faintLoad tolerance = 60000 * tolerance := by
  simp only [faintLoad, num_ofNat]

/-- 깨어 있는 우주인의 프레임 하나. -/
private theorem frame_awake (isOn : Bool) (tolerance : ℝ) (s : Strain ℝ) (f : StrainFrame ℝ)
    (ha : s.isUnconscious = false) (ho : s.isOutFromStrain = false) (load : ℝ)
    (hload : (if isOn then max 0 (s.load + f.increment tolerance) else 0) = load) :
    (faintLoad tolerance < load → (s.frame isOn tolerance f).isUnconscious = true) ∧
    (load ≤ faintLoad tolerance → (s.frame isOn tolerance f).isUnconscious = false ∧
      (s.frame isOn tolerance f).isOutFromStrain = false ∧
      (s.frame isOn tolerance f).load = load) := by
  simp only [Strain.frame, greatest_eq, num_zero, lt_eq, ha, ho, hload]
  constructor
  · intro h
    simp [h]
  · intro h
    simp [not_lt.mpr h]

private theorem frame_unconscious (isOn : Bool) (tolerance : ℝ) (s : Strain ℝ)
    (f : StrainFrame ℝ) (h : s.isUnconscious = true) :
    (s.frame isOn tolerance f).isUnconscious = true := by
  simp only [Strain.frame, h, lt_eq]
  split_ifs <;> simp

private theorem after_unconscious (isOn : Bool) (tolerance : ℝ) (frames : List (StrainFrame ℝ))
    (s : Strain ℝ) (h : s.isUnconscious = true) :
    (s.after isOn tolerance frames).isUnconscious = true := by
  induction frames generalizing s with
  | nil => exact h
  | cons f rest ih => exact ih _ (frame_unconscious isOn tolerance s f h)

private theorem draw_factor (draw : ℝ) :
    (1 : ℝ) + (draw * 0.1 - 0.05) = 0.95 + 0.1 * draw := by ring

private theorem increment_eq (f : StrainFrame ℝ) (tolerance : ℝ) :
    f.increment tolerance =
      (if excessStrain tolerance f.geeForce * f.dt < 0
        then -(-(excessStrain tolerance f.geeForce * f.dt)) ^ (2 : ℝ)
        else excessStrain tolerance f.geeForce * f.dt) * (0.95 + 0.1 * f.draw) := by
  rw [← draw_factor]
  simp only [StrainFrame.increment, lt_eq, decide_eq_true_eq, num_zero, num_one, num_ofNat,
    num_decimal, Num.pow]
  norm_num

/-- 버티는 한계 이하에서는 누적이 늘지 않는다. -/
private theorem excess_nonpos (ht : 0 ≤ tolerance) (g : ℝ) (hg : 0 ≤ g)
    (h : g ≤ steadyGeeForce tolerance) : excessStrain tolerance g ≤ 0 := by
  have hb : (0 : ℝ) ≤ 900 * tolerance := by positivity
  have hs : steadyGeeForce tolerance = (900 * tolerance) ^ (0.25 : ℝ) := by
    simp only [steadyGeeForce, num_ofNat, num_decimal, Num.pow]; norm_num
  have h4 : ((900 * tolerance) ^ (0.25 : ℝ)) ^ (4 : ℝ) = 900 * tolerance := by
    rw [← Real.rpow_mul hb]; norm_num
  simp only [excessStrain, num_ofNat, Num.pow, least_eq]
  have hmin : min g 20 ≤ (900 * tolerance) ^ (0.25 : ℝ) := (min_le_left _ _).trans (hs ▸ h)
  have hp := Real.rpow_le_rpow (le_min hg (by norm_num)) hmin (by norm_num : (0 : ℝ) ≤ 4)
  rw [h4] at hp
  linarith

theorem steady_stays_awake (isOn : Bool) (ht : 0 ≤ tolerance) (frames : List (StrainFrame ℝ))
    (s : Strain ℝ) (ha : s.isUnconscious = false) (ho : s.isOutFromStrain = false)
    (h0 : 0 ≤ s.load) (hl : s.load ≤ faintLoad tolerance)
    (hf : ∀ f ∈ frames, 0 ≤ f.geeForce ∧ f.geeForce ≤ steadyGeeForce tolerance ∧
      0 ≤ f.draw ∧ 0 ≤ f.dt) :
    (s.after isOn tolerance frames).load ≤ s.load ∧
      (s.after isOn tolerance frames).isUnconscious = false := by
  induction frames generalizing s with
  | nil => exact ⟨le_rfl, ha⟩
  | cons f rest ih =>
    obtain ⟨hg, hs, hdraw, hdt⟩ := hf f List.mem_cons_self
    have hx := mul_nonpos_of_nonpos_of_nonneg (excess_nonpos ht _ hg hs) hdt
    have hinc : f.increment tolerance ≤ 0 := by
      rw [increment_eq]
      refine mul_nonpos_of_nonpos_of_nonneg ?_ (by positivity)
      split_ifs
      · exact neg_nonpos.mpr (Real.rpow_nonneg (by linarith) _)
      · exact hx
    have hload : (if isOn then max 0 (s.load + f.increment tolerance) else 0) ≤ s.load := by
      split_ifs
      · exact max_le h0 (by linarith)
      · exact h0
    have hload0 : 0 ≤ (if isOn then max 0 (s.load + f.increment tolerance) else 0) := by
      split_ifs
      · exact le_max_left _ _
      · exact le_rfl
    obtain ⟨h1, h2, h3⟩ := (frame_awake isOn tolerance s f ha ho _ rfl).2 (hload.trans hl)
    have := ih (s.frame isOn tolerance f) h1 h2 (h3 ▸ hload0) (h3 ▸ hload.trans hl)
      fun g hg => hf g (List.mem_cons_of_mem _ hg)
    exact ⟨this.1.trans (h3 ▸ hload), this.2⟩

private theorem increment_bounds {geeForce : ℝ} (hx : 0 < excessStrain tolerance geeForce)
    (f : StrainFrame ℝ) (hg : f.geeForce = geeForce) (h0 : 0 ≤ f.draw) (h1 : f.draw ≤ 1)
    (hdt : 0 ≤ f.dt) :
    0.95 * excessStrain tolerance geeForce * f.dt ≤ f.increment tolerance ∧
      f.increment tolerance ≤ 1.05 * excessStrain tolerance geeForce * f.dt := by
  have hp : 0 ≤ excessStrain tolerance geeForce * f.dt := mul_nonneg hx.le hdt
  rw [increment_eq, hg, ite_eq_right (not_lt.mpr hp)]
  constructor <;> nlinarith

theorem faint_bounds {geeForce : ℝ}
    (hx : 0 < excessStrain tolerance geeForce) (frames : List (StrainFrame ℝ)) (s : Strain ℝ)
    (ha : s.isUnconscious = false) (ho : s.isOutFromStrain = false) (h0 : 0 ≤ s.load)
    (hl : s.load ≤ faintLoad tolerance)
    (hf : ∀ f ∈ frames, f.geeForce = geeForce ∧ 0 ≤ f.draw ∧ f.draw ≤ 1 ∧ 0 ≤ f.dt) :
    ((s.after true tolerance frames).isUnconscious = true →
      faintLoad tolerance - s.load <
        1.05 * excessStrain tolerance geeForce * total (frames.map (·.dt))) ∧
    (faintLoad tolerance - s.load <
        0.95 * excessStrain tolerance geeForce * total (frames.map (·.dt)) →
      (s.after true tolerance frames).isUnconscious = true) := by
  induction frames generalizing s with
  | nil =>
    simp only [Strain.after, List.foldl_nil, List.map_nil, total_nil, mul_zero, ha]
    exact ⟨fun h => by simp at h, fun h => by linarith⟩
  | cons f rest ih =>
    obtain ⟨hg, hd0, hd1, hdt⟩ := hf f List.mem_cons_self
    obtain ⟨hlow, hhigh⟩ := increment_bounds hx f hg hd0 hd1 hdt
    have hrest : 0 ≤ total (rest.map (·.dt)) := by
      have : ∀ r : List (StrainFrame ℝ), (∀ f ∈ r, 0 ≤ f.dt) → 0 ≤ total (r.map (·.dt)) := by
        intro r hr
        induction r with
        | nil => simp [total_nil]
        | cons a b ihb =>
          simp only [List.map_cons, total_cons]
          exact add_nonneg (hr a List.mem_cons_self)
            (ihb fun f hf => hr f (List.mem_cons_of_mem _ hf))
      exact this rest fun g hg => (hf g (List.mem_cons_of_mem _ hg)).2.2.2
    have hinc : 0 ≤ f.increment tolerance :=
      le_trans (mul_nonneg (by positivity) hdt) hlow
    have hload : (if true then max 0 (s.load + f.increment tolerance) else 0) =
        s.load + f.increment tolerance := by
      simp [max_eq_right (add_nonneg h0 hinc)]
    have hstep := frame_awake true tolerance s f ha ho _ hload
    simp only [List.map_cons, total_cons]
    change ((Strain.after true tolerance (s.frame true tolerance f) rest).isUnconscious = true → _) ∧
      (_ → (Strain.after true tolerance (s.frame true tolerance f) rest).isUnconscious = true)
    by_cases hfaint : faintLoad tolerance < s.load + f.increment tolerance
    · have hout := after_unconscious true tolerance rest _ (hstep.1 hfaint)
      refine ⟨fun _ => ?_, fun _ => hout⟩
      have : 0 ≤ 1.05 * excessStrain tolerance geeForce * total (rest.map (·.dt)) := by positivity
      rw [mul_add]
      linarith
    · obtain ⟨h1, h2, h3⟩ := hstep.2 (not_lt.mp hfaint)
      have hi := ih (s.frame true tolerance f) h1 h2 (by rw [h3]; exact add_nonneg h0 hinc)
        (by rw [h3]; exact not_lt.mp hfaint) fun g hg => hf g (List.mem_cons_of_mem _ hg)
      rw [h3] at hi
      refine ⟨fun h => ?_, fun h => hi.2 ?_⟩
      · have := hi.1 h
        rw [mul_add]; linarith
      · rw [mul_add] at h; linarith

end Strain

/-! ## 충돌 -/

theorem safe_impact (t : Toughness ℝ) (posture : Posture) (i : Impact ℝ) :
    (i.speed ≤ t.stumbleSpeed → t.stumblesOnImpact posture i = false) ∧
    (i.speed ≤ t.crashTolerance → t.dies i = false) := by
  refine ⟨fun h => ?_, fun h => ?_⟩
  · simp [Toughness.stumblesOnImpact, lt_eq, h]
  · rw [Toughness.dies, ← Bool.not_eq_true, impact_breaks_iff, not_not]
    exact Or.inl h

end KerbalModel
