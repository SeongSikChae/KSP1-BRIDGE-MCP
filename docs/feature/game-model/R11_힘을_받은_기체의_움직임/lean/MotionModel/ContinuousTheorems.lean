module

public import MotionModel.Continuous
public import MotionModel.FrameTheorems
public import OrbitModel.Theorems
public import Mathlib.Analysis.Calculus.Deriv.Prod
public import Mathlib.Analysis.ODE.ExistUnique
public import Mathlib.Analysis.InnerProductSpace.PiL2
public import Mathlib.MeasureTheory.Integral.IntervalIntegral.FundThmCalculus

/-! 연속으로 움직이는 기체의 정리. -/

@[expose] public section

namespace MotionModel

open OrbitModel AeroModel PropulsionModel AttitudeModel CouplingModel Set

/-! ## 벡터를 노름 공간으로 옮기기 -/

/-- 모델의 벡터를 Mathlib의 유클리드 공간으로 옮긴 것. -/
noncomputable def euclidean (a : V3 ℝ) : EuclideanSpace ℝ (Fin 3) := !₂[a.x, a.y, a.z]

theorem euclidean_norm (a : V3 ℝ) : ‖euclidean a‖ = a.norm := by
  rw [EuclideanSpace.norm_eq, v3_norm, v3_dot, Fin.sum_univ_three]
  simp [euclidean, pow_two]

theorem euclidean_injective : Function.Injective euclidean := by
  intro a b h
  have h0 := congrFun (congrArg WithLp.ofLp h) 0
  have h1 := congrFun (congrArg WithLp.ofLp h) 1
  have h2 := congrFun (congrArg WithLp.ofLp h) 2
  cases a; cases b
  simp_all [euclidean]

theorem euclidean_add (a b : V3 ℝ) : euclidean (a + b) = euclidean a + euclidean b := by
  ext i; fin_cases i <;> rfl

theorem euclidean_sub (a b : V3 ℝ) : euclidean (a - b) = euclidean a - euclidean b := by
  ext i; fin_cases i <;> rfl

theorem euclidean_smul (c : ℝ) (a : V3 ℝ) : euclidean (c • a) = c • euclidean a := by
  ext i; fin_cases i <;> rfl

theorem euclidean_hasDeriv {S : Set ℝ} {f : ℝ → V3 ℝ} {f' : V3 ℝ} {t : ℝ}
    (h : V3.HasDerivOn S f f' t) :
    HasDerivWithinAt (fun u => euclidean (f u)) (euclidean f') S t := by
  have pointwise : HasDerivWithinAt (fun u => ![(f u).x, (f u).y, (f u).z])
      ![f'.x, f'.y, f'.z] S t := by
    rw [hasDerivWithinAt_pi]
    intro i
    fin_cases i
    · exact h.1
    · exact h.2.1
    · exact h.2.2
  exact ((EuclideanSpace.equiv (Fin 3) ℝ).symm.hasFDerivAt).comp_hasDerivWithinAt t pointwise

theorem euclidean_continuous {S : Set ℝ} {f f' : ℝ → V3 ℝ}
    (h : ∀ t ∈ S, V3.HasDerivOn S f (f' t) t) : ContinuousOn (fun u => euclidean (f u)) S :=
  fun t ht => (euclidean_hasDeriv (h t ht)).continuousWithinAt

private theorem hasDeriv_right {E : Type*} [NormedAddCommGroup E] [NormedSpace ℝ E] {f : ℝ → E}
    {f' : E} {a b t : ℝ} (h : HasDerivWithinAt f f' (Icc a b) t) (ht : t ∈ Ico a b) :
    HasDerivWithinAt f f' (Ici t) t :=
  h.mono_of_mem_nhdsWithin (Icc_mem_nhdsGE_of_mem ht)

/-! ## 궤도는 하나뿐이다 -/

private theorem inverse_cube_lipschitz {E : Type*} [NormedAddCommGroup E] [NormedSpace ℝ E]
    {m : ℝ} (hm : 0 < m) {a b : E} (ha : m ≤ ‖a‖) (hb : m ≤ ‖b‖) :
    ‖(‖a‖ * ‖a‖ * ‖a‖)⁻¹ • a - (‖b‖ * ‖b‖ * ‖b‖)⁻¹ • b‖ ≤ 4 / (m * m * m) * ‖a - b‖ := by
  have hA : 0 < ‖a‖ := hm.trans_le ha
  have hB : 0 < ‖b‖ := hm.trans_le hb
  have split : (‖a‖ * ‖a‖ * ‖a‖)⁻¹ • a - (‖b‖ * ‖b‖ * ‖b‖)⁻¹ • b =
      (‖a‖ * ‖a‖ * ‖a‖)⁻¹ • (a - b) +
        ((‖a‖ * ‖a‖ * ‖a‖)⁻¹ - (‖b‖ * ‖b‖ * ‖b‖)⁻¹) • b := by module
  have cube {x y z : ℝ} (hx : m ≤ x) (hy : m ≤ y) (hz : m ≤ z) :
      (x * y * z)⁻¹ ≤ (m * m * m)⁻¹ := by
    have := hm.trans_le hx
    have := hm.trans_le hy
    have := hm.trans_le hz
    gcongr
  have factor : ((‖a‖ * ‖a‖ * ‖a‖)⁻¹ - (‖b‖ * ‖b‖ * ‖b‖)⁻¹) * ‖b‖ =
      (‖b‖ - ‖a‖) * ((‖a‖ * ‖b‖ * ‖b‖)⁻¹ + (‖a‖ * ‖a‖ * ‖b‖)⁻¹ + (‖a‖ * ‖a‖ * ‖a‖)⁻¹) := by
    field_simp; ring
  have second : ‖((‖a‖ * ‖a‖ * ‖a‖)⁻¹ - (‖b‖ * ‖b‖ * ‖b‖)⁻¹) • b‖ ≤
      ‖a - b‖ * (3 * (m * m * m)⁻¹) := by
    rw [norm_smul, Real.norm_eq_abs, ← abs_of_pos hB, ← abs_mul, abs_of_pos hB, factor, abs_mul]
    have distance : |‖b‖ - ‖a‖| ≤ ‖a - b‖ := by
      rw [abs_sub_comm]; exact abs_norm_sub_norm_le a b
    have positive : 0 ≤ (‖a‖ * ‖b‖ * ‖b‖)⁻¹ + (‖a‖ * ‖a‖ * ‖b‖)⁻¹ + (‖a‖ * ‖a‖ * ‖a‖)⁻¹ := by
      positivity
    rw [abs_of_nonneg positive]
    refine mul_le_mul distance ?_ positive (norm_nonneg _)
    linarith [cube ha hb hb, cube ha ha hb, cube ha ha ha]
  have first : ‖(‖a‖ * ‖a‖ * ‖a‖)⁻¹ • (a - b)‖ ≤ (m * m * m)⁻¹ * ‖a - b‖ := by
    rw [norm_smul, Real.norm_eq_abs, abs_of_nonneg (by positivity)]
    exact mul_le_mul_of_nonneg_right (cube ha ha ha) (norm_nonneg _)
  rw [split]
  refine (norm_add_le _ _).trans ((add_le_add first second).trans (le_of_eq ?_))
  field_simp; ring

private theorem euclidean_gravity (mu : ℝ) (r : V3 ℝ) :
    euclidean (gravity mu r) =
      (-mu) • ((‖euclidean r‖ * ‖euclidean r‖ * ‖euclidean r‖)⁻¹ • euclidean r) := by
  rw [gravity, euclidean_smul, euclidean_norm, smul_smul, div_eq_mul_inv, neg_mul]

/-- 같은 시각에 위치와 속도가 같은, 중력만 받는 두 움직임은 그 뒤로도 같다. -/
theorem freeFall_unique {mu t0 t1 : ℝ} {p q : ℝ → State ℝ} (hp : FreeFallOn mu (Icc t0 t1) p)
    (hq : FreeFallOn mu (Icc t0 t1) q) (hp0 : ∀ t ∈ Icc t0 t1, (p t).r.norm ≠ 0)
    (hq0 : ∀ t ∈ Icc t0 t1, (q t).r.norm ≠ 0) (start : p t0 = q t0) :
    ∀ t ∈ Icc t0 t1, p t = q t := by
  intro t ht
  have nonempty : (Icc t0 t1).Nonempty := ⟨t, ht⟩
  let E := EuclideanSpace ℝ (Fin 3)
  let lift (path : ℝ → State ℝ) (u : ℝ) : E × E := (euclidean (path u).r, euclidean (path u).v)
  let field (x : E × E) : E × E := (x.2, (-mu) • ((‖x.1‖ * ‖x.1‖ * ‖x.1‖)⁻¹ • x.1))
  have radius {path : ℝ → State ℝ} (h : FreeFallOn mu (Icc t0 t1) path)
      (h0 : ∀ u ∈ Icc t0 t1, (path u).r.norm ≠ 0) :
      ∃ m > 0, ∀ u ∈ Icc t0 t1, m ≤ ‖euclidean (path u).r‖ := by
    have continuous := (euclidean_continuous fun u hu => (h u hu).1).norm
    obtain ⟨u, hu, least⟩ := isCompact_Icc.exists_isMinOn nonempty continuous
    refine ⟨‖euclidean (path u).r‖, ?_, fun v hv => least hv⟩
    rw [euclidean_norm]
    exact lt_of_le_of_ne (Real.sqrt_nonneg _) (h0 u hu).symm
  obtain ⟨m, hm, pFar⟩ := radius hp hp0
  obtain ⟨m', hm', qFar⟩ := radius hq hq0
  let least := min m m'
  have hleast : 0 < least := lt_min hm hm'
  let K : NNReal := ⟨max 1 (|mu| * (4 / (least * least * least))), by positivity⟩
  have lipschitz : LipschitzOnWith K field {x | least ≤ ‖x.1‖} := by
    refine LipschitzOnWith.of_dist_le_mul fun x hx y hy => ?_
    rw [dist_eq_norm, dist_eq_norm, Prod.norm_def, Prod.norm_def]
    have hK : (K : ℝ) = max 1 (|mu| * (4 / (least * least * least))) := rfl
    refine max_le ?_ ?_
    · calc ‖x.2 - y.2‖ ≤ 1 * max ‖x.1 - y.1‖ ‖x.2 - y.2‖ := by
            rw [one_mul]; exact le_max_right _ _
        _ ≤ K * max ‖x.1 - y.1‖ ‖x.2 - y.2‖ := by
            rw [hK]; exact mul_le_mul_of_nonneg_right (le_max_left _ _) (by positivity)
    · change ‖(-mu) • ((‖x.1‖ * ‖x.1‖ * ‖x.1‖)⁻¹ • x.1) -
        (-mu) • ((‖y.1‖ * ‖y.1‖ * ‖y.1‖)⁻¹ • y.1)‖ ≤ K * max ‖x.1 - y.1‖ ‖x.2 - y.2‖
      rw [← smul_sub, norm_smul, norm_neg, Real.norm_eq_abs]
      calc |mu| * ‖(‖x.1‖ * ‖x.1‖ * ‖x.1‖)⁻¹ • x.1 - (‖y.1‖ * ‖y.1‖ * ‖y.1‖)⁻¹ • y.1‖
          ≤ |mu| * (4 / (least * least * least) * ‖x.1 - y.1‖) :=
            mul_le_mul_of_nonneg_left (inverse_cube_lipschitz hleast hx hy) (abs_nonneg _)
        _ = |mu| * (4 / (least * least * least)) * ‖x.1 - y.1‖ := by ring
        _ ≤ K * max ‖x.1 - y.1‖ ‖x.2 - y.2‖ := by
            rw [hK]
            exact mul_le_mul (le_max_right _ _) (le_max_left _ _) (norm_nonneg _) (by positivity)
  have derivative {path : ℝ → State ℝ} (h : FreeFallOn mu (Icc t0 t1) path) :
      ∀ u ∈ Icc t0 t1, HasDerivWithinAt (lift path) (field (lift path u)) (Icc t0 t1) u := by
    intro u hu
    have hr := euclidean_hasDeriv (h u hu).1
    have hv := euclidean_hasDeriv (h u hu).2
    rw [euclidean_gravity] at hv
    exact hr.prodMk hv
  have equal := ODE_solution_unique_of_mem_Icc_right (v := fun _ => field)
    (s := fun _ => {x | least ≤ ‖x.1‖}) (K := K) (f := lift p) (g := lift q)
    (fun _ _ => lipschitz)
    (fun u hu => (derivative hp u hu).continuousWithinAt)
    (fun u hu => hasDeriv_right (derivative hp u (Ico_subset_Icc_self hu)) hu)
    (fun u hu => (min_le_left _ _).trans (pFar u (Ico_subset_Icc_self hu)))
    (fun u hu => (derivative hq u hu).continuousWithinAt)
    (fun u hu => hasDeriv_right (derivative hq u (Ico_subset_Icc_self hu)) hu)
    (fun u hu => (min_le_right _ _).trans (qFar u (Ico_subset_Icc_self hu)))
    (by simp only [lift, start]) ht
  have hr := euclidean_injective (congrArg Prod.fst equal)
  have hv := euclidean_injective (congrArg Prod.snd equal)
  calc p t = ⟨(p t).r, (p t).v⟩ := rfl
    _ = ⟨(q t).r, (q t).v⟩ := by rw [hr, hv]

theorem inRotatingFrame_injective (w t : ℝ) :
    Function.Injective (State.inRotatingFrame (α := ℝ) w t) := by
  intro a b h
  have hr := congrArg State.r h
  have hv := congrArg State.v h
  simp only [State.inRotatingFrame] at hr hv
  rw [hr] at hv
  have unrotate {p q : V3 ℝ} (h : rotateInto w t p = rotateInto w t q) : p = q := by
    have hx := congrArg V3.x h
    have hy := congrArg V3.y h
    have hz := congrArg V3.z h
    simp only [rotateInto] at hx hy hz
    change Real.cos (w * t) * p.x + Real.sin (w * t) * p.y =
      Real.cos (w * t) * q.x + Real.sin (w * t) * q.y at hx
    change Real.cos (w * t) * p.y - Real.sin (w * t) * p.x =
      Real.cos (w * t) * q.y - Real.sin (w * t) * q.x at hy
    have unit := Real.sin_sq_add_cos_sq (w * t)
    have ex : p.x = q.x := by
      linear_combination Real.cos (w * t) * hx - Real.sin (w * t) * hy - (p.x - q.x) * unit
    have ey : p.y = q.y := by
      linear_combination Real.sin (w * t) * hx + Real.cos (w * t) * hy - (p.y - q.y) * unit
    cases p; cases q; simp_all
  have velocity : rotateInto w t a.v = rotateInto w t b.v := by
    have hx := congrArg V3.x hv
    have hy := congrArg V3.y hv
    have hz := congrArg V3.z hv
    simp only [v3_sub] at hx hy hz
    calc rotateInto w t a.v = ⟨(rotateInto w t a.v).x, (rotateInto w t a.v).y,
          (rotateInto w t a.v).z⟩ := rfl
      _ = ⟨(rotateInto w t b.v).x, (rotateInto w t b.v).y, (rotateInto w t b.v).z⟩ := by
          rw [sub_left_injective hx, sub_left_injective hy, sub_left_injective hz]
  have er := unrotate hr
  have ev := unrotate velocity
  cases a; cases b; simp_all

theorem frameTime_mono (start : ℝ) {dt : ℕ → ℝ} (h : ∀ n, 0 ≤ dt n) :
    Monotone (frameTime start dt) :=
  monotone_nat_of_le_succ fun n => by simpa [frameTime] using h n

/-- 힘을 받지 않고 궤도로 옮겨지기만 하면, 프레임마다 궤도를 다시 정해도 처음의 궤도 위에 그 시각의 위치와 속도로
남는다. -/
theorem carried_stays_on_orbit {mu w start : ℝ} {dt : ℕ → ℝ} (hdt : ∀ n, 0 ≤ dt n)
    {orbit : ℝ → State ℝ} {n : ℕ}
    (free : FreeFallOn mu (Icc start (frameTime start dt n)) orbit)
    (far : ∀ t ∈ Icc start (frameTime start dt n), (orbit t).r.norm ≠ 0)
    {s later : ℕ → State ℝ} (first : s 0 = (orbit start).inRotatingFrame w start)
    (hlater : ∀ i < n, IsLaterOnOrbit mu w (frameTime start dt i) (dt i) (s i) (later i))
    (step : ∀ i < n, s (i + 1) = carriedStep 1 (dt i) (later i) zeroVector (s i)) :
    s n = (orbit (frameTime start dt n)).inRotatingFrame w (frameTime start dt n) := by
  have mono := frameTime_mono start hdt
  have all : ∀ i ≤ n, s i =
      (orbit (frameTime start dt i)).inRotatingFrame w (frameTime start dt i) := by
    intro i hi
    induction i with
    | zero => simpa [frameTime] using first
    | succ i ih =>
      obtain ⟨own, ownFree, ownFar, ownNow, ownLater⟩ := hlater i hi
      have same : own (frameTime start dt i) = orbit (frameTime start dt i) :=
        inRotatingFrame_injective w _ (ownNow.trans (ih (by omega)))
      have inside : Icc (frameTime start dt i) (frameTime start dt i + dt i) ⊆
          Icc start (frameTime start dt n) :=
        Icc_subset_Icc (mono (Nat.zero_le i)) (mono hi)
      have onOrbit : FreeFallOn mu (Icc (frameTime start dt i) (frameTime start dt i + dt i))
          orbit := fun t ht =>
        ⟨⟨(free t (inside ht)).1.1.mono inside, (free t (inside ht)).1.2.1.mono inside,
          (free t (inside ht)).1.2.2.mono inside⟩, (free t (inside ht)).2.1.mono inside,
          (free t (inside ht)).2.2.1.mono inside, (free t (inside ht)).2.2.2.mono inside⟩
      have next := freeFall_unique ownFree onOrbit ownFar (fun t ht => far t (inside ht)) same
        (frameTime start dt i + dt i) ⟨by linarith [hdt i], le_rfl⟩
      rw [step i hi, carriedStep_full, ← ownLater, next]
      simp [v3_zero, v3_add, v3_smul, frameTime]
  exact all n le_rfl

/-! ## 위치에 따라 바뀌는 중력에서의 연소 -/

private theorem deriv_inside {f : ℝ → ℝ} {f' a b t : ℝ} (h : HasDerivWithinAt f f' (Icc a b) t)
    (ht : t ∈ Ioo a b) : HasDerivAt f f' t :=
  h.hasDerivAt (Icc_mem_nhds ht.1 ht.2)

private theorem integral_of_deriv {f f' : ℝ → ℝ} {a b : ℝ} (hab : a ≤ b)
    (h : ∀ t ∈ Icc a b, HasDerivWithinAt f (f' t) (Icc a b) t)
    (hf : IntervalIntegrable f' MeasureTheory.volume a b) : ∫ t in a..b, f' t = f b - f a :=
  intervalIntegral.integral_eq_sub_of_hasDerivAt_of_le hab
    (fun t ht => (h t ht).continuousWithinAt)
    (fun t ht => deriv_inside (h t (Ioo_subset_Icc_self ht)) ht) hf

private theorem gravity_continuous {mu : ℝ} {S : Set ℝ} {a : ℝ → State ℝ → V3 ℝ}
    {path : ℝ → State ℝ} (h : MovesOn S a path) (far : ∀ t ∈ S, (path t).r.norm ≠ 0) :
    ContinuousOn (fun t => (gravity mu (path t).r).x) S ∧
      ContinuousOn (fun t => (gravity mu (path t).r).y) S ∧
      ContinuousOn (fun t => (gravity mu (path t).r).z) S := by
  have x : ContinuousOn (fun t => (path t).r.x) S := fun t ht => (h t ht).1.1.continuousWithinAt
  have y : ContinuousOn (fun t => (path t).r.y) S := fun t ht => (h t ht).1.2.1.continuousWithinAt
  have z : ContinuousOn (fun t => (path t).r.z) S := fun t ht => (h t ht).1.2.2.continuousWithinAt
  have distance : ContinuousOn (fun t => (path t).r.norm) S :=
    (((x.mul x).add (y.mul y)).add (z.mul z)).sqrt
  have factor : ContinuousOn
      (fun t => -(mu / ((path t).r.norm * (path t).r.norm * (path t).r.norm))) S :=
    (continuousOn_const.div ((distance.mul distance).mul distance) fun t ht =>
      mul_ne_zero (mul_ne_zero (far t ht) (far t ht)) (far t ht)).neg
  exact ⟨factor.mul x, factor.mul y, factor.mul z⟩

/-- 힘과 중력을 받는 동안의 속도 변화는, 힘이 주는 가속도를 시간에 따라 더한 것과 지나는 자리의 중력가속도를 더한 것의
합이다. -/
theorem powered_velocity {mu t0 t1 : ℝ} (ht : t0 ≤ t1) {thrust : ℝ → V3 ℝ} {path : ℝ → State ℝ}
    (h : MovesOn (Icc t0 t1) (poweredAcceleration mu thrust) path)
    (far : ∀ t ∈ Icc t0 t1, (path t).r.norm ≠ 0) (hthrust : IsIntegrable thrust t0 t1) :
    (path t1).v = (path t0).v + integral thrust t0 t1 +
      integral (fun t => gravity mu (path t).r) t0 t1 := by
  obtain ⟨gx, gy, gz⟩ := gravity_continuous (mu := mu) h far
  have hx := integral_of_deriv ht (fun t ht => (h t ht).2.1)
    ((gx.intervalIntegrable_of_Icc ht).add hthrust.1)
  have hy := integral_of_deriv ht (fun t ht => (h t ht).2.2.1)
    ((gy.intervalIntegrable_of_Icc ht).add hthrust.2.1)
  have hz := integral_of_deriv ht (fun t ht => (h t ht).2.2.2)
    ((gz.intervalIntegrable_of_Icc ht).add hthrust.2.2)
  simp only [poweredAcceleration, v3_add] at hx hy hz
  rw [intervalIntegral.integral_add (gx.intervalIntegrable_of_Icc ht) hthrust.1] at hx
  rw [intervalIntegral.integral_add (gy.intervalIntegrable_of_Icc ht) hthrust.2.1] at hy
  rw [intervalIntegral.integral_add (gz.intervalIntegrable_of_Icc ht) hthrust.2.2] at hz
  calc (path t1).v = ⟨(path t1).v.x, (path t1).v.y, (path t1).v.z⟩ := rfl
    _ = _ := by
      simp only [integral, v3_add, V3.mk.injEq]
      refine ⟨?_, ?_, ?_⟩ <;> linarith

/-- 힘과 중력을 받는 동안의 궤도 에너지 변화는 힘이 한 일(단위 질량)이다. -/
theorem powered_energy {mu t0 t1 : ℝ} (ht : t0 ≤ t1) {thrust : ℝ → V3 ℝ} {path : ℝ → State ℝ}
    (h : MovesOn (Icc t0 t1) (poweredAcceleration mu thrust) path)
    (far : ∀ t ∈ Icc t0 t1, (path t).r.norm ≠ 0) (hthrust : IsIntegrable thrust t0 t1) :
    energy mu (path t1) = energy mu (path t0) + ∫ t in t0..t1, (thrust t).dot (path t).v := by
  have derivative : ∀ t ∈ Icc t0 t1, HasDerivWithinAt (fun u => energy mu (path u))
      ((thrust t).dot (path t).v) (Icc t0 t1) t := by
    intro t ht
    obtain ⟨⟨rx, ry, rz⟩, ⟨vx, vy, vz⟩⟩ := h t ht
    have squared := ((rx.mul rx).add (ry.mul ry)).add (rz.mul rz)
    have norm : √((path t).r.x * (path t).r.x + (path t).r.y * (path t).r.y +
        (path t).r.z * (path t).r.z) = (path t).r.norm := rfl
    have nonzero : (path t).r.x * (path t).r.x + (path t).r.y * (path t).r.y +
        (path t).r.z * (path t).r.z ≠ 0 := by
      intro zero; apply far t ht; rw [← norm, zero, Real.sqrt_zero]
    have distance := HasDerivWithinAt.sqrt squared nonzero
    have potential := (hasDerivWithinAt_const t (Icc t0 t1) mu).div distance (far t ht)
    have kinetic := (((vx.mul vx).add (vy.mul vy)).add (vz.mul vz)).div_const 2
    refine (kinetic.sub potential).congr_deriv ?_
    simp only [poweredAcceleration, gravity, v3_add, v3_smul, v3_dot, Pi.add_apply, Pi.mul_apply,
      norm]
    have := far t ht
    field_simp
    ring
  have vx : ContinuousOn (fun t => (path t).v.x) (uIcc t0 t1) := by
    rw [uIcc_of_le ht]; exact fun t ht => (h t ht).2.1.continuousWithinAt
  have vy : ContinuousOn (fun t => (path t).v.y) (uIcc t0 t1) := by
    rw [uIcc_of_le ht]; exact fun t ht => (h t ht).2.2.1.continuousWithinAt
  have vz : ContinuousOn (fun t => (path t).v.z) (uIcc t0 t1) := by
    rw [uIcc_of_le ht]; exact fun t ht => (h t ht).2.2.2.continuousWithinAt
  have work : IntervalIntegrable (fun t => (thrust t).dot (path t).v) MeasureTheory.volume t0 t1 :=
    ((hthrust.1.mul_continuousOn vx).add (hthrust.2.1.mul_continuousOn vy)).add
      (hthrust.2.2.mul_continuousOn vz)
  rw [integral_of_deriv ht derivative work]
  ring

/-- 가속도가 일정한 움직임. -/
theorem accelerate_moves (S : Set ℝ) (s : State ℝ) (a : V3 ℝ) (t0 : ℝ) :
    MovesOn S (fun _ _ => a) fun t => s.accelerate a (t - t0) := by
  intro t _
  have elapsed : HasDerivWithinAt (fun u : ℝ => u - t0) 1 S t :=
    (hasDerivWithinAt_id t S).sub_const t0
  have two : (Num.ofNat 2 : ℝ) = 2 := by norm_num [Num.ofNat]
  have place (r v a : ℝ) : HasDerivWithinAt
      (fun u => r + (u - t0) * v + (u - t0) * (u - t0) / 2 * a) (v + (t - t0) * a) S t := by
    refine (((elapsed.mul_const v).const_add r).add
      (((elapsed.mul elapsed).div_const 2).mul_const a)).congr_deriv ?_
    ring
  have speed (v a : ℝ) : HasDerivWithinAt (fun u => v + (u - t0) * a) a S t := by
    simpa using (elapsed.mul_const a).const_add v
  simp only [State.accelerate, two, v3_add, v3_smul]
  exact ⟨⟨place _ _ _, place _ _ _, place _ _ _⟩, speed _ _, speed _ _, speed _ _⟩

/-- 지나는 자리의 중력가속도가 `g`와 `bound` 이하로만 다르면, 균일한 중력 `g`에서 같은 힘을 받은 움직임과 속도는
`bound` × 지난 시간, 위치는 `bound` × 지난 시간² / 2 이하로만 다르다. -/
theorem powered_near_uniform {mu t0 t1 bound : ℝ} {g : V3 ℝ} {thrust : ℝ → V3 ℝ}
    {path uniform : ℝ → State ℝ} (h : MovesOn (Icc t0 t1) (poweredAcceleration mu thrust) path)
    (hu : MovesOn (Icc t0 t1) (fun t _ => g + thrust t) uniform) (start : path t0 = uniform t0)
    (near : ∀ t ∈ Icc t0 t1, (gravity mu (path t).r - g).norm ≤ bound) :
    ∀ t ∈ Icc t0 t1, ((path t).v - (uniform t).v).norm ≤ bound * (t - t0) ∧
      ((path t).r - (uniform t).r).norm ≤ bound * (t - t0) * (t - t0) / 2 := by
  have elapsed (t : ℝ) (S : Set ℝ) : HasDerivWithinAt (fun u : ℝ => u - t0) 1 S t :=
    (hasDerivWithinAt_id t S).sub_const t0
  have velocity : ∀ t ∈ Icc t0 t1, HasDerivWithinAt
      (fun u => euclidean (path u).v - euclidean (uniform u).v)
      (euclidean (gravity mu (path t).r - g)) (Icc t0 t1) t := by
    intro t ht
    refine ((euclidean_hasDeriv (h t ht).2).sub (euclidean_hasDeriv (hu t ht).2)).congr_deriv ?_
    rw [poweredAcceleration, euclidean_add, euclidean_add, euclidean_sub]
    abel
  have place : ∀ t ∈ Icc t0 t1, HasDerivWithinAt
      (fun u => euclidean (path u).r - euclidean (uniform u).r)
      (euclidean (path t).v - euclidean (uniform t).v) (Icc t0 t1) t := fun t ht =>
    (euclidean_hasDeriv (h t ht).1).sub (euclidean_hasDeriv (hu t ht).1)
  have first : ∀ t ∈ Icc t0 t1,
      ‖euclidean (path t).v - euclidean (uniform t).v‖ ≤ bound * (t - t0) := by
    refine image_norm_le_of_norm_deriv_right_le_deriv_boundary'
      (fun t ht => (velocity t ht).continuousWithinAt)
      (fun t ht => hasDeriv_right (velocity t (Ico_subset_Icc_self ht)) ht)
      (B := fun t => bound * (t - t0)) (B' := fun _ => bound) (by simp [start]) (by fun_prop)
      (fun t _ => by simpa using (elapsed t _).const_mul bound) fun t ht => ?_
    rw [euclidean_norm]
    exact near t (Ico_subset_Icc_self ht)
  have second : ∀ t ∈ Icc t0 t1,
      ‖euclidean (path t).r - euclidean (uniform t).r‖ ≤ bound * (t - t0) * (t - t0) / 2 := by
    refine image_norm_le_of_norm_deriv_right_le_deriv_boundary'
      (fun t ht => (place t ht).continuousWithinAt)
      (fun t ht => hasDeriv_right (place t (Ico_subset_Icc_self ht)) ht)
      (B := fun t => bound * (t - t0) * (t - t0) / 2) (B' := fun t => bound * (t - t0))
      (by simp [start]) (by fun_prop) (fun t _ => ?_) fun t ht => first t (Ico_subset_Icc_self ht)
    refine ((((elapsed t _).const_mul bound).mul (elapsed t _)).div_const 2).congr_deriv ?_
    ring
  intro t ht
  rw [← euclidean_norm, ← euclidean_norm, euclidean_sub, euclidean_sub]
  exact ⟨first t ht, second t ht⟩

/-! ## 힘이 무게를 받치는 비행 -/

/-- 수직 속도가 바뀌는 빠르기는 (힘의 위쪽 성분 + 질량 × 수평 속도² / 거리 − 무게) / 질량이다. -/
theorem verticalSpeed_deriv {mu : ℝ} {S : Set ℝ} {mass : ℝ → ℝ} {force : ℝ → V3 ℝ}
    {path : ℝ → State ℝ}
    (h : MovesOn S (fun t s => acceleration (gravity mu s.r) (mass t) (force t)) path) {t : ℝ}
    (ht : t ∈ S) (hmass : 0 < mass t) (far : (path t).r.norm ≠ 0) :
    HasDerivWithinAt (fun u => verticalSpeed (path u))
      ((upward (path t).r (force t) +
        mass t * horizontalSpeedSquared (path t) / (path t).r.norm -
          weight mu (mass t) (path t).r) / mass t) S t := by
  obtain ⟨⟨rx, ry, rz⟩, ⟨vx, vy, vz⟩⟩ := h t ht
  have squared := ((rx.mul rx).add (ry.mul ry)).add (rz.mul rz)
  have norm : √((path t).r.x * (path t).r.x + (path t).r.y * (path t).r.y +
      (path t).r.z * (path t).r.z) = (path t).r.norm := rfl
  have positive : 0 ≤ (path t).r.x * (path t).r.x + (path t).r.y * (path t).r.y +
      (path t).r.z * (path t).r.z := dot_self_nonneg (path t).r
  have square : (path t).r.norm ^ 2 = (path t).r.x * (path t).r.x + (path t).r.y * (path t).r.y +
      (path t).r.z * (path t).r.z := by rw [← norm]; exact Real.sq_sqrt positive
  have nonzero : (path t).r.x * (path t).r.x + (path t).r.y * (path t).r.y +
      (path t).r.z * (path t).r.z ≠ 0 := by
    rw [← square]; positivity
  have distance := HasDerivWithinAt.sqrt squared nonzero
  have along := ((vx.mul rx).add (vy.mul ry)).add (vz.mul rz)
  refine (along.div distance far).congr_deriv ?_
  simp only [acceleration, gravity, verticalSpeed, horizontalSpeedSquared, upward, weight, v3_add,
    v3_smul, v3_dot, num_nat, Pi.add_apply, Pi.mul_apply, norm]
  push_cast
  have hm := hmass.ne'
  field_simp
  simp only [show (path t).r.norm ^ 3 = (path t).r.norm ^ 2 * (path t).r.norm by ring, square]
  linear_combination 2 * mu * mass t * square

/-- 수직 속도가 바뀌지 않는 때는, 힘의 위쪽 성분과 질량 × 수평 속도² / 거리의 합이 무게와 같을 때뿐이다. -/
theorem level_iff {mu mass : ℝ} (hmass : 0 < mass) (s : State ℝ) (force : V3 ℝ) :
    (upward s.r force + mass * horizontalSpeedSquared s / s.r.norm - weight mu mass s.r) / mass =
        0 ↔
      upward s.r force + mass * horizontalSpeedSquared s / s.r.norm = weight mu mass s.r := by
  rw [div_eq_zero_iff, or_iff_left hmass.ne', sub_eq_zero]

end MotionModel
