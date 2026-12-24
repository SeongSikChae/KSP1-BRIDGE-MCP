module

public import Mathlib.Analysis.Complex.Polynomial.Basic
public import Mathlib.Analysis.Normed.Operator.BanachSteinhaus
public import Mathlib.Tactic

/-! 프레임마다 되풀이되는 한 축의 흔들림이 0으로 줄어드는 조건. -/

@[expose] public section

namespace AttitudeModel

open Filter Topology

theorem real_factors (a b c : ℝ) :
    ∃ t u v : ℝ, a = u - t ∧ b = v - u * t ∧ c = -(t * v) := by
  obtain ⟨z, hz⟩ : ∃ z : ℂ, z ^ 3 + a * z ^ 2 + b * z + c = 0 := by
    have hd : (Polynomial.X ^ 3 + Polynomial.C (a : ℂ) * Polynomial.X ^ 2 +
        Polynomial.C (b : ℂ) * Polynomial.X + Polynomial.C (c : ℂ)).degree ≠ 0 := by
      have : (Polynomial.X ^ 3 + Polynomial.C (a : ℂ) * Polynomial.X ^ 2 +
        Polynomial.C (b : ℂ) * Polynomial.X + Polynomial.C (c : ℂ)).degree = 3 := by
        compute_degree!
      rw [this]; decide
    obtain ⟨z, hz⟩ := IsAlgClosed.exists_root _ hd
    exact ⟨z, by simpa [Polynomial.IsRoot] using hz⟩
  have hre := congrArg Complex.re hz
  have him := congrArg Complex.im hz
  simp [pow_succ] at hre him
  by_cases hi : z.im = 0
  · refine ⟨z.re, a + z.re, b + (a + z.re) * z.re, by ring, by ring, ?_⟩
    rw [hi] at hre
    linarith
  · have h2 : 3 * z.re ^ 2 - z.im ^ 2 + 2 * a * z.re + b = 0 := by
      apply mul_left_cancel₀ hi
      linarith
    refine ⟨-a - 2 * z.re, -2 * z.re, z.re ^ 2 + z.im ^ 2, by ring, by linarith, ?_⟩
    have : b = z.im ^ 2 - 3 * z.re ^ 2 - 2 * a * z.re := by linarith
    subst this
    linarith

theorem quadratic_inside {u v : ℝ} (h1 : 0 < 1 + u + v) (h2 : 0 < 1 - u + v) (h3 : v < 1)
    {z : ℂ} (hz : z ^ 2 + u * z + v = 0) : ‖z‖ < 1 := by
  have hre := congrArg Complex.re hz
  have him := congrArg Complex.im hz
  simp [pow_succ] at hre him
  have hn : ‖z‖ ^ 2 = z.re ^ 2 + z.im ^ 2 := by
    rw [← Complex.normSq_eq_norm_sq, Complex.normSq_apply]; ring
  have : ‖z‖ ^ 2 < 1 := by
    rw [hn]
    by_cases hi : z.im = 0
    · rw [hi] at hre ⊢
      have h4 : z.re < 1 := by
        by_contra h
        push Not at h
        nlinarith [mul_nonneg (sub_nonneg.2 h) (sub_nonneg.2 h)]
      have h5 : -1 < z.re := by
        by_contra h
        push Not at h
        nlinarith
      nlinarith
    · have : 2 * z.re + u = 0 := by
        apply mul_left_cancel₀ hi
        linarith
      have : u = -2 * z.re := by linarith
      subst this
      nlinarith
  nlinarith [norm_nonneg z]

/-- 세 근이 모두 단위원 안에 있을 조건. -/
def Inside (a b c : ℝ) : Prop :=
  0 < 1 + a + b + c ∧ 0 < 1 - a + b - c ∧ |c| < 1 ∧ 0 < 1 - b + a * c - c ^ 2

theorem factors_inside {t u v : ℝ} (h : Inside (u - t) (v - u * t) (-(t * v))) :
    |t| < 1 ∧ 0 < 1 + u + v ∧ 0 < 1 - u + v ∧ v < 1 := by
  obtain ⟨h1, h2, h3, h4⟩ := h
  have e1 : 0 < (1 - t) * (1 + u + v) := by linarith
  have e2 : 0 < (1 + t) * (1 - u + v) := by linarith
  have e4 : 0 < (1 - v) * (1 + u * t + v * t ^ 2) := by linarith
  rw [abs_lt] at h3
  have ht1 : t < 1 := by
    by_contra h
    push Not at h
    have q1 : 1 + u + v < 0 := by nlinarith
    by_cases hv : v < 1
    · have : 0 < 1 + u * t + v * t ^ 2 := by nlinarith
      nlinarith
    · push Not at hv; nlinarith
  have ht2 : -1 < t := by
    by_contra h
    push Not at h
    have q1 : 1 - u + v < 0 := by nlinarith
    by_cases hv : v < 1
    · have : 0 < 1 + u * t + v * t ^ 2 := by nlinarith
      nlinarith
    · push Not at hv; nlinarith
  have q1 : 0 < 1 + u + v := by nlinarith
  have q2 : 0 < 1 - u + v := by nlinarith
  refine ⟨abs_lt.2 ⟨ht2, ht1⟩, q1, q2, ?_⟩
  by_contra hv
  push Not at hv
  have : 0 < 1 + u * t + v * t ^ 2 := by
    rcases le_total 0 t with h | h <;> nlinarith [mul_nonneg (sub_nonneg.2 hv) (sq_nonneg t)]
  nlinarith

theorem tendsto_of_step {z : ℂ} (hz : ‖z‖ < 1) {y : ℕ → ℂ}
    (h : Tendsto (fun n => y (n + 1) - z * y n) atTop (𝓝 0)) : Tendsto y atTop (𝓝 0) := by
  rw [Metric.tendsto_atTop] at h ⊢
  intro e he
  have hz' : 0 < 1 - ‖z‖ := by linarith
  obtain ⟨N, hN⟩ := h (e / 2 * (1 - ‖z‖)) (by positivity)
  have key : ∀ k, ‖y (N + k)‖ ≤ ‖z‖ ^ k * ‖y N‖ + e / 2 := by
    intro k
    induction k with
    | zero => simp; positivity
    | succ k ih =>
      have h1 := hN (N + k) (by omega)
      rw [dist_zero_right] at h1
      have h2 : ‖y (N + k + 1)‖ ≤ ‖y (N + k + 1) - z * y (N + k)‖ + ‖z‖ * ‖y (N + k)‖ := by
        rw [← norm_mul]
        simpa using norm_add_le (y (N + k + 1) - z * y (N + k)) (z * y (N + k))
      have h3 := mul_le_mul_of_nonneg_left ih (norm_nonneg z)
      rw [← add_assoc, pow_succ]
      nlinarith
  have hp : Tendsto (fun k => ‖z‖ ^ k * ‖y N‖) atTop (𝓝 0) := by
    simpa using (tendsto_pow_atTop_nhds_zero_of_lt_one (norm_nonneg z) hz).mul_const ‖y N‖
  rw [Metric.tendsto_atTop] at hp
  obtain ⟨K, hK⟩ := hp (e / 2) (by positivity)
  refine ⟨N + K, fun n hn => ?_⟩
  obtain ⟨k, rfl⟩ := Nat.exists_eq_add_of_le (show N ≤ n by omega)
  have h1 := hK k (by omega)
  rw [dist_zero_right, Real.norm_of_nonneg (by positivity)] at h1
  rw [dist_zero_right]
  linarith [key k]

theorem tendsto_of_recurrence {a b c : ℝ} (h : Inside a b c) {x : ℕ → ℝ}
    (hx : ∀ n, x (n + 3) + a * x (n + 2) + b * x (n + 1) + c * x n = 0) :
    Tendsto x atTop (𝓝 0) := by
  obtain ⟨t, u, v, rfl, rfl, rfl⟩ := real_factors a b c
  obtain ⟨ht, h1, h2, h3⟩ := factors_inside h
  obtain ⟨s, hs⟩ : ∃ s : ℂ, s ^ 2 = (u : ℂ) ^ 2 - 4 * v :=
    IsAlgClosed.exists_pow_nat_eq _ (by norm_num)
  have r1 : ‖(-u + s) / 2‖ < 1 := quadratic_inside h1 h2 h3 (by linear_combination hs / 4)
  have r2 : ‖(-u - s) / 2‖ < 1 := quadratic_inside h1 h2 h3 (by linear_combination hs / 4)
  have r0 : ‖(t : ℂ)‖ < 1 := by simpa using ht
  have hx' : ∀ n, (x (n + 3) : ℂ) + (u - t) * x (n + 2) + (v - u * t) * x (n + 1)
      + (-(t * v)) * x n = 0 := fun n => by exact_mod_cast hx n
  have s1 : Tendsto (fun n => (x (n + 2) : ℂ) + u * x (n + 1) + v * x n) atTop (𝓝 0) := by
    refine tendsto_of_step r0 ?_
    refine (tendsto_const_nhds (x := (0 : ℂ))).congr fun n => ?_
    linear_combination -(hx' n)
  have s2 : Tendsto (fun n => (x (n + 1) : ℂ) - (-u - s) / 2 * x n) atTop (𝓝 0) := by
    refine tendsto_of_step r1 (s1.congr fun n => ?_)
    linear_combination (x n : ℂ) * hs / 4
  have s3 := tendsto_of_step (y := fun n => (x n : ℂ)) r2 s2
  have := (Complex.continuous_re.tendsto 0).comp s3
  simpa [Function.comp_def] using this

theorem inside_of_roots {a b c : ℝ}
    (h : ∀ z : ℂ, z ^ 3 + a * z ^ 2 + b * z + c = 0 → ‖z‖ < 1) : Inside a b c := by
  obtain ⟨t, u, v, rfl, rfl, rfl⟩ := real_factors a b c
  have ht : |t| < 1 := by
    have := h t (by push_cast; ring)
    simpa using this
  have hq : ∀ z : ℂ, z ^ 2 + u * z + v = 0 → ‖z‖ < 1 := fun z hz =>
    h z (by push_cast; linear_combination (z - t) * hz)
  obtain ⟨s, hs⟩ : ∃ s : ℂ, s ^ 2 = (u : ℂ) ^ 2 - 4 * v :=
    IsAlgClosed.exists_pow_nat_eq _ (by norm_num)
  have r1 := hq ((-u + s) / 2) (by linear_combination hs / 4)
  have r2 := hq ((-u - s) / 2) (by linear_combination hs / 4)
  have hv : |v| < 1 := by
    have e : ((v : ℝ) : ℂ) = (-u + s) / 2 * ((-u - s) / 2) := by linear_combination hs / 4
    have : ‖((v : ℝ) : ℂ)‖ < 1 := by
      rw [e, norm_mul]
      nlinarith [norm_nonneg ((-u + s) / 2), norm_nonneg ((-u - s) / 2)]
    simpa using this
  have real : ∀ x : ℝ, x ^ 2 + u * x + v = 0 → |x| < 1 := fun x hx => by
    have := hq x (by exact_mod_cast hx)
    simpa using this
  have h1 : 0 < 1 + u + v := by
    by_contra hn
    push Not at hn
    have hd : (u + 2) ^ 2 ≤ u ^ 2 - 4 * v := by nlinarith
    have hr := Real.sq_sqrt (le_trans (sq_nonneg _) hd)
    have hle : u + 2 ≤ √(u ^ 2 - 4 * v) := Real.le_sqrt_of_sq_le hd
    have := (abs_lt.1 (real ((-u + √(u ^ 2 - 4 * v)) / 2) (by linarith))).2
    linarith
  have h2 : 0 < 1 - u + v := by
    by_contra hn
    push Not at hn
    have hd : (2 - u) ^ 2 ≤ u ^ 2 - 4 * v := by nlinarith
    have hr := Real.sq_sqrt (le_trans (sq_nonneg _) hd)
    have hle : 2 - u ≤ √(u ^ 2 - 4 * v) := Real.le_sqrt_of_sq_le hd
    have := (abs_lt.1 (real ((-u - √(u ^ 2 - 4 * v)) / 2) (by linarith))).1
    linarith
  obtain ⟨t1, t2⟩ := abs_lt.1 ht
  obtain ⟨v1, v2⟩ := abs_lt.1 hv
  have h3 : 0 < 1 + u * t + v * t ^ 2 := by
    rcases le_total 0 t with h | h
    · nlinarith [mul_pos (sub_pos.2 t2) (show 0 < 1 - v * t by nlinarith), mul_nonneg h h2.le,
        mul_nonneg h h1.le]
    · nlinarith [mul_pos (show 0 < 1 + t by linarith) (show 0 < 1 + v * t by nlinarith),
        mul_nonneg (neg_nonneg.2 h) h2.le, mul_nonneg (neg_nonneg.2 h) h1.le]
  refine ⟨?_, ?_, ?_, ?_⟩
  · nlinarith [mul_pos (sub_pos.2 t2) h1]
  · nlinarith [mul_pos (show 0 < 1 + t by linarith) h2]
  · rw [abs_neg, abs_mul]
    nlinarith [abs_nonneg t, abs_nonneg v]
  · nlinarith [mul_pos (sub_pos.2 v2) h3]

/-- 한 축의 흔들림. `push`는 한 프레임에 `rate`를 바꾸는 양, `rate`는 한 프레임에 도는 각도다. -/
structure Swing where
  push : ℝ
  rate : ℝ
  angle : ℝ

/-- 한 물리 프레임. `delayed`이면 회전력이 한 프레임 늦게 걸린다. -/
def Swing.next (delayed : Bool) (r P D : ℝ) (s : Swing) : Swing :=
  let push := s.push + r * (-(P * s.angle + D * s.rate) - s.push)
  let rate := s.rate + if delayed then s.push else push
  ⟨push, rate, s.angle + rate⟩

/-- 어떤 상태에서 시작해도 각도가 0으로 다가간다. -/
def Swing.Settles (delayed : Bool) (r P D : ℝ) : Prop :=
  ∀ s : Swing, Tendsto (fun n => ((Swing.next delayed r P D)^[n] s).angle) atTop (𝓝 0)

theorem root_inside {a b c : ℝ} {delayed : Bool} {r P D : ℝ} (h : Swing.Settles delayed r P D)
    (hs : ∀ z : ℂ, z ≠ 0 → z ^ 3 + a * z ^ 2 + b * z + c = 0 → ∃ p q : ℂ, ∀ w : ℂ,
      Swing.next delayed r P D ⟨(w * p).re, (w * q).re, w.re⟩ =
        ⟨(z * w * p).re, (z * w * q).re, (z * w).re⟩) : Inside a b c := by
  refine inside_of_roots fun z hz => ?_
  by_contra hn
  push Not at hn
  have h0 : z ≠ 0 := by rintro rfl; norm_num at hn
  obtain ⟨p, q, hp⟩ := hs z h0 hz
  have key : ∀ (w : ℂ) (n : ℕ), (Swing.next delayed r P D)^[n] ⟨(w * p).re, (w * q).re, w.re⟩ =
      ⟨(z ^ n * w * p).re, (z ^ n * w * q).re, (z ^ n * w).re⟩ := by
    intro w n
    induction n with
    | zero => simp
    | succ n ih => rw [Function.iterate_succ_apply', ih, hp, pow_succ']; simp only [mul_assoc]
  have l1 := h ⟨(1 * p).re, (1 * q).re, (1 : ℂ).re⟩
  have l2 := h ⟨(-Complex.I * p).re, (-Complex.I * q).re, (-Complex.I).re⟩
  simp only [key] at l1 l2
  have e : ∀ n, (z ^ n).re ^ 2 + (z ^ n).im ^ 2 = (‖z‖ ^ n) ^ 2 := fun n => by
    rw [← norm_pow, ← Complex.normSq_eq_norm_sq, Complex.normSq_apply]; ring
  have l3 : Tendsto (fun n => (‖z‖ ^ n) ^ 2) atTop (𝓝 0) := by
    have := (l1.pow 2).add (l2.pow 2)
    simpa [← e] using this
  have := ge_of_tendsto' l3 (b := 1) fun n => by
    have := one_le_pow₀ hn (n := n)
    nlinarith
  linarith

theorem iterate_add_three (f : Swing → Swing) (s : Swing) (n : ℕ) :
    f^[n + 3] s = f (f (f (f^[n] s))) ∧ f^[n + 2] s = f (f (f^[n] s)) ∧ f^[n + 1] s = f (f^[n] s) := by
  simp only [Function.iterate_succ_apply', and_self]

theorem swing_settles_iff {r P D : ℝ} (hr : 0 < r) (hr1 : r ≤ 1) (hP : 0 < P) :
    Swing.Settles false r P D ↔ P < r * (P + D) ∧ r * (P + 2 * D) < 8 - 4 * r := by
  have hin : Inside (r - 3 + r * (P + D)) (3 - 2 * r - r * D) (r - 1) ↔
      P < r * (P + D) ∧ r * (P + 2 * D) < 8 - 4 * r := by
    have e : 1 - (3 - 2 * r - r * D) + (r - 3 + r * (P + D)) * (r - 1) - (r - 1) ^ 2 =
        r * (r * (P + D) - P) := by ring
    unfold Inside
    rw [e, mul_pos_iff_of_pos_left hr, abs_lt]
    constructor
    · rintro ⟨h1, h2, h3, h4⟩; constructor <;> linarith
    · rintro ⟨h1, h2⟩
      refine ⟨by nlinarith, by linarith, ⟨by linarith, by linarith⟩, by linarith⟩
  rw [← hin]
  constructor
  · intro h
    refine root_inside h fun z h0 hz => ⟨(1 - z⁻¹) ^ 2 * 1, 1 - z⁻¹, fun w => ?_⟩
    have hz' : (z * w * (1 - z⁻¹) ^ 2) = w * (1 - z⁻¹) ^ 2 +
        r * (-(P * w + D * (w * (1 - z⁻¹))) - w * (1 - z⁻¹) ^ 2) := by
      push_cast at hz
      field_simp
      linear_combination w * hz
    have e1 := congrArg Complex.re hz'
    have e2 : (z * w * (1 - z⁻¹)) = w * (1 - z⁻¹) + z * w * (1 - z⁻¹) ^ 2 := by
      field_simp; ring
    have e2 := congrArg Complex.re e2
    have e3 : z * w = w + z * w * (1 - z⁻¹) := by field_simp; ring
    have e3 := congrArg Complex.re e3
    simp only [Complex.add_re, Complex.re_ofReal_mul, Complex.sub_re, Complex.neg_re] at e1 e2 e3
    simp only [Swing.next, mul_one, Swing.mk.injEq]
    simp only [Bool.false_eq_true, ite_false]
    refine ⟨by linarith, by linarith, by linarith⟩
  · intro h s
    refine tendsto_of_recurrence h fun n => ?_
    obtain ⟨e3, e2, e1⟩ := iterate_add_three (Swing.next false r P D) s n
    rw [e3, e2, e1]
    simp [Swing.next]
    ring

theorem swing_settles_delayed_iff {r P D : ℝ} (hr : 0 < r) (hr1 : r ≤ 1) (hP : 0 < P) (hD : 0 ≤ D) :
    Swing.Settles true r P D ↔ P < r * D * (1 - D) := by
  have hin : Inside (r - 3) (3 - 2 * r + r * (P + D)) (r - 1 - r * D) ↔ P < r * D * (1 - D) := by
    have e : 1 - (3 - 2 * r + r * (P + D)) + (r - 3) * (r - 1 - r * D) - (r - 1 - r * D) ^ 2 =
        r * (r * D * (1 - D) - P) := by ring
    unfold Inside
    rw [e, mul_pos_iff_of_pos_left hr, abs_lt]
    constructor
    · rintro ⟨h1, h2, h3, h4⟩; linarith
    · intro h1
      have hD1 : D < 1 := by
        by_contra hn
        push Not at hn
        nlinarith [mul_nonneg hr.le hD]
      have : r * D < r := by nlinarith
      have := mul_nonneg hr.le hD
      have := mul_pos hr hP
      refine ⟨by nlinarith, by nlinarith, ⟨by linarith, by linarith⟩, by linarith⟩
  rw [← hin]
  constructor
  · intro h
    refine root_inside h fun z h0 hz => ⟨(1 - z⁻¹) * (z - 1), 1 - z⁻¹, fun w => ?_⟩
    have hz' : (z * w * ((1 - z⁻¹) * (z - 1))) = w * ((1 - z⁻¹) * (z - 1)) +
        r * (-(P * w + D * (w * (1 - z⁻¹))) - w * ((1 - z⁻¹) * (z - 1))) := by
      push_cast at hz
      field_simp
      linear_combination w * hz
    have e1 := congrArg Complex.re hz'
    have e2 : (z * w * (1 - z⁻¹)) = w * (1 - z⁻¹) + w * ((1 - z⁻¹) * (z - 1)) := by
      field_simp; ring
    have e2 := congrArg Complex.re e2
    have e3 : z * w = w + z * w * (1 - z⁻¹) := by field_simp; ring
    have e3 := congrArg Complex.re e3
    simp only [Complex.add_re, Complex.re_ofReal_mul, Complex.sub_re, Complex.neg_re] at e1 e2 e3
    simp only [Swing.next, Swing.mk.injEq]
    simp only [ite_true]
    refine ⟨by linarith, by linarith, by linarith⟩
  · intro h s
    refine tendsto_of_recurrence h fun n => ?_
    obtain ⟨e3, e2, e1⟩ := iterate_add_three (Swing.next true r P D) s n
    rw [e3, e2, e1]
    simp [Swing.next]
    ring

/-! ## 작은 흔들림만 선형인 되풀이 -/

theorem pow_eq_iterate {E : Type} [NormedAddCommGroup E] [NormedSpace ℝ E] (f : E →L[ℝ] E)
    (n : ℕ) (s : E) : (f ^ n) s = f^[n] s := by
  induction n with
  | zero => rfl
  | succ n ih => rw [pow_succ', Function.iterate_succ_apply', ← ih]; rfl

theorem iterate_bound {E : Type} [NormedAddCommGroup E] [NormedSpace ℝ E] [CompleteSpace E]
    (f : E →L[ℝ] E) (h : ∀ s, Tendsto (fun n => f^[n] s) atTop (𝓝 0)) :
    ∃ c, 1 ≤ c ∧ ∀ n s, ‖f^[n] s‖ ≤ c * ‖s‖ := by
  have hp := pow_eq_iterate f
  obtain ⟨c, hc⟩ := banach_steinhaus (g := fun n : ℕ => f ^ n) fun s => by
    obtain ⟨b, hb⟩ := (h s).norm.bddAbove_range
    exact ⟨b, fun n => by rw [hp]; exact hb ⟨n, rfl⟩⟩
  refine ⟨max 1 c, le_max_left _ _, fun n s => ?_⟩
  rw [← hp]
  exact ((f ^ n).le_opNorm s).trans
    (mul_le_mul_of_nonneg_right ((hc n).trans (le_max_right _ _)) (norm_nonneg s))

/-- `f`가 0 가까이에서 선형인 `l`과 같으면, 작은 상태가 작은 채로 남고 0으로 다가가는 것은 `l`이 모든 상태를 0으로
보내는 것과 같다. -/
theorem settles_near_zero {E : Type} [NormedAddCommGroup E] [NormedSpace ℝ E] [CompleteSpace E]
    (f : E → E) (l : E →L[ℝ] E) (angle : E →L[ℝ] ℝ) {radius : ℝ} (hr : 0 < radius)
    (hf : ∀ s, ‖s‖ ≤ radius → f s = l s)
    (hl : (∀ s, Tendsto (fun n => angle (l^[n] s)) atTop (𝓝 0)) →
      ∀ s, Tendsto (fun n => l^[n] s) atTop (𝓝 0)) :
    (∀ e > 0, ∃ d > 0, ∀ s, ‖s‖ ≤ d →
      (∀ n, ‖f^[n] s‖ ≤ e) ∧ Tendsto (fun n => angle (f^[n] s)) atTop (𝓝 0)) ↔
      ∀ s, Tendsto (fun n => angle (l^[n] s)) atTop (𝓝 0) := by
  have same : ∀ s, (∀ n, ‖l^[n] s‖ ≤ radius) → ∀ n, f^[n] s = l^[n] s := by
    intro s hs n
    induction n with
    | zero => rfl
    | succ n ih => rw [Function.iterate_succ_apply', Function.iterate_succ_apply', ih, hf _ (hs n)]
  constructor
  · intro h s
    obtain ⟨d, hd, hs⟩ := h radius hr
    have hn : 0 < ‖s‖ + 1 := by positivity
    have ht : 0 < d / (‖s‖ + 1) := by positivity
    obtain ⟨h1, h2⟩ := hs ((d / (‖s‖ + 1)) • s) (by
      rw [norm_smul, Real.norm_of_nonneg ht.le, div_mul_eq_mul_div, div_le_iff₀ hn]
      nlinarith [norm_nonneg s])
    have e : ∀ n, f^[n] ((d / (‖s‖ + 1)) • s) = l^[n] ((d / (‖s‖ + 1)) • s) := by
      intro n
      induction n with
      | zero => rfl
      | succ n ih =>
        rw [Function.iterate_succ_apply', Function.iterate_succ_apply', hf _ (h1 n), ih]
    have hp := pow_eq_iterate l
    have h3 := h2.const_mul (d / (‖s‖ + 1))⁻¹
    simpa only [e, ← hp, map_smul, smul_eq_mul, inv_mul_cancel_left₀ ht.ne', mul_zero] using h3
  · intro h e he
    obtain ⟨c, hc, hb⟩ := iterate_bound l (hl h)
    have hc0 : 0 < c := by linarith
    refine ⟨min e radius / c, by positivity, fun s hs => ?_⟩
    have hm : ∀ n, ‖l^[n] s‖ ≤ min e radius := fun n => by
      have := (le_div_iff₀ hc0).1 hs
      linarith [hb n s]
    have hsame := same s fun n => (hm n).trans (min_le_right _ _)
    refine ⟨fun n => by rw [hsame]; exact (hm n).trans (min_le_left _ _), ?_⟩
    simpa only [hsame] using h s

end AttitudeModel
