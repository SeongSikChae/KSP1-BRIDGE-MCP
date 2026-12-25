module

public import Mathlib.Tactic
public import Mathlib.Analysis.SpecialFunctions.Sqrt
public import OrbitModel.Closest
public import OrbitModel.Lambert
public import OrbitModel.Transfer
public import OrbitModel.Maneuver

/-! 다른 증명이 가져다 쓰는 정리. 요구사항 ID 이름의 정리는 `OrbitRequirements`에 있다. -/

public section

namespace OrbitModel

/-! ## `ℝ`에서 본 연산과 벡터 성분 -/

private theorem num_ofNat (n : ℕ) : (Num.ofNat n : ℝ) = (n : ℝ) := rfl
private theorem num_abs (x : ℝ) : Num.abs x = |x| := rfl
private theorem num_sqrt (x : ℝ) : Num.sqrt x = Real.sqrt x := rfl
private theorem num_sin (x : ℝ) : Num.sin x = Real.sin x := rfl
private theorem num_cos (x : ℝ) : Num.cos x = Real.cos x := rfl
private theorem num_sinh (x : ℝ) : Num.sinh x = Real.sinh x := rfl
private theorem num_cosh (x : ℝ) : Num.cosh x = Real.cosh x := rfl
private theorem num_pi : (Num.pi : ℝ) = Real.pi := rfl
private theorem num_pow (x y : ℝ) : Num.pow x y = x ^ y := rfl

private theorem add_x (a b : V3 ℝ) : (a + b).x = a.x + b.x := rfl
private theorem add_y (a b : V3 ℝ) : (a + b).y = a.y + b.y := rfl
private theorem add_z (a b : V3 ℝ) : (a + b).z = a.z + b.z := rfl
private theorem sub_x (a b : V3 ℝ) : (a - b).x = a.x - b.x := rfl
private theorem sub_y (a b : V3 ℝ) : (a - b).y = a.y - b.y := rfl
private theorem sub_z (a b : V3 ℝ) : (a - b).z = a.z - b.z := rfl
private theorem smul_x (c : ℝ) (b : V3 ℝ) : (c • b).x = c * b.x := rfl
private theorem smul_y (c : ℝ) (b : V3 ℝ) : (c • b).y = c * b.y := rfl
private theorem smul_z (c : ℝ) (b : V3 ℝ) : (c • b).z = c * b.z := rfl
private theorem dot_eq (a b : V3 ℝ) : a.dot b = a.x * b.x + a.y * b.y + a.z * b.z := rfl
private theorem norm_eq (a : V3 ℝ) : a.norm = Real.sqrt (a.x * a.x + a.y * a.y + a.z * a.z) := rfl

private theorem vec_ext {a b : V3 ℝ} (hx : a.x = b.x) (hy : a.y = b.y) (hz : a.z = b.z) :
    a = b := by
  cases a; cases b; simp_all

private theorem state_ext {a b : State ℝ} (hr : a.r = b.r) (hv : a.v = b.v) : a = b := by
  cases a; cases b; simp_all

/-! ## 중력 -/

theorem gravity_inverse_square (mu : ℝ) (r : V3 ℝ) (hmu : 0 ≤ mu) (hr : r.norm ≠ 0) :
    (gravity mu r).norm = mu / (r.norm * r.norm) ∧ ∃ c : ℝ, 0 ≤ c ∧ gravity mu r = (-c) • r := by
  have h0 : 0 < r.norm := lt_of_le_of_ne (Real.sqrt_nonneg _) (Ne.symm hr)
  have hsq : r.norm * r.norm = r.x * r.x + r.y * r.y + r.z * r.z :=
    Real.mul_self_sqrt (show 0 ≤ r.x * r.x + r.y * r.y + r.z * r.z by
      nlinarith [mul_self_nonneg r.x, mul_self_nonneg r.y, mul_self_nonneg r.z])
  refine ⟨?_, mu / (r.norm * r.norm * r.norm), by positivity, rfl⟩
  rw [norm_eq (gravity mu r)]
  have squared : (gravity mu r).x * (gravity mu r).x + (gravity mu r).y * (gravity mu r).y +
      (gravity mu r).z * (gravity mu r).z = (mu / (r.norm * r.norm)) ^ 2 := by
    simp only [gravity, smul_x, smul_y, smul_z]
    set k := mu / (r.norm * r.norm * r.norm) with hk
    have e : -k * r.x * (-k * r.x) + -k * r.y * (-k * r.y) + -k * r.z * (-k * r.z) =
        k ^ 2 * (r.norm * r.norm) := by
      rw [hsq]; ring
    rw [e, hk]; field_simp
  rw [squared, Real.sqrt_sq (by positivity)]

theorem FreeFall.on {mu : ℝ} {path : ℝ → State ℝ} (h : FreeFall mu path) (S : Set ℝ) :
    FreeFallOn mu S path := by
  exact fun t _ =>
    ⟨⟨(h t).1.1.hasDerivWithinAt, (h t).1.2.1.hasDerivWithinAt, (h t).1.2.2.hasDerivWithinAt⟩,
      ⟨(h t).2.1.hasDerivWithinAt, (h t).2.2.1.hasDerivWithinAt, (h t).2.2.2.hasDerivWithinAt⟩⟩

theorem FreeFallOn.energy_eq {mu : ℝ} {S : Set ℝ} {path : ℝ → State ℝ} (h : FreeFallOn mu S path)
    (hS : S.OrdConnected) (hr : ∀ t ∈ S, (path t).r.norm ≠ 0) {t u : ℝ} (ht : t ∈ S) (hu : u ∈ S) :
    energy mu (path t) = energy mu (path u) := by
  have constant : ∀ t ∈ S, HasDerivWithinAt (fun s => energy mu (path s)) 0 S t := by
    intro t ht
    obtain ⟨⟨rx, ry, rz⟩, ⟨vx, vy, vz⟩⟩ := h t ht
    have distanceSq := ((rx.mul rx).add (ry.mul ry)).add (rz.mul rz)
    have hne : (path t).r.x * (path t).r.x + (path t).r.y * (path t).r.y +
        (path t).r.z * (path t).r.z ≠ 0 := by
      intro hh; apply hr t ht; rw [norm_eq, hh, Real.sqrt_zero]
    have distance := HasDerivWithinAt.sqrt distanceSq hne
    have potential := (hasDerivWithinAt_const t S mu).div distance (hr t ht)
    have kinetic := (((vx.mul vx).add (vy.mul vy)).add (vz.mul vz)).div_const 2
    refine (kinetic.sub potential).congr_deriv ?_
    simp only [gravity, smul_x, smul_y, smul_z]
    have hN : √((path t).r.x * (path t).r.x + (path t).r.y * (path t).r.y +
        (path t).r.z * (path t).r.z) = (path t).r.norm := rfl
    simp only [Pi.add_apply, Pi.mul_apply, hN]
    have := hr t ht
    field_simp
    ring
  have bound := hS.convex.norm_image_sub_le_of_norm_hasDerivWithin_le (C := 0)
    (fun x hx => constant x hx) (fun x _ => by simp) hu ht
  have bound' : ‖energy mu (path t) - energy mu (path u)‖ ≤ 0 := by simpa using bound
  exact sub_eq_zero.mp (norm_le_zero_iff.mp bound')

theorem FreeFallOn.inRotatingFrame {mu : ℝ} {S : Set ℝ} {path : ℝ → State ℝ}
    (h : FreeFallOn mu S path) (w : ℝ) {t : ℝ} (ht : t ∈ S) :
    V3.HasDerivOn S (fun u => ((path u).inRotatingFrame w u).r) ((path t).inRotatingFrame w t).v t ∧
    V3.HasDerivOn S (fun u => ((path u).inRotatingFrame w u).v)
      (rotatingAcceleration mu ⟨0, 0, w⟩ ((path t).inRotatingFrame w t)) t := by
  obtain ⟨⟨rx, ry, rz⟩, ⟨vx, vy, vz⟩⟩ := h t ht
  have angle : HasDerivAt (fun u : ℝ => w * u) w t := by
    simpa using (hasDerivAt_id t).const_mul w
  have hc := (Real.hasDerivAt_cos (w * t)).comp t angle |>.hasDerivWithinAt (s := S)
  have hs := (Real.hasDerivAt_sin (w * t)).comp t angle |>.hasDerivWithinAt (s := S)
  have X := (hc.mul rx).add (hs.mul ry)
  have Y := (hc.mul ry).sub (hs.mul rx)
  have VX := (hc.mul vx).add (hs.mul vy)
  have VY := (hc.mul vy).sub (hs.mul vx)
  have sc := Real.sin_sq_add_cos_sq (w * t)
  have rotatedNorm : ((path t).inRotatingFrame w t).r.norm = (path t).r.norm := by
    rw [norm_eq, norm_eq]; congr 1
    simp only [State.inRotatingFrame, rotateInto, num_cos, num_sin]
    linear_combination ((path t).r.x ^ 2 + (path t).r.y ^ 2) * sc
  refine ⟨⟨?_, ?_, ?_⟩, ⟨?_, ?_, ?_⟩⟩
  · refine X.congr_deriv ?_
    simp [State.inRotatingFrame, rotateInto, V3.cross, sub_x, num_ofNat, num_cos, num_sin]; ring
  · refine Y.congr_deriv ?_
    simp [State.inRotatingFrame, rotateInto, V3.cross, sub_y, num_ofNat, num_cos, num_sin]; ring
  · refine rz.congr_deriv ?_
    simp [State.inRotatingFrame, rotateInto, V3.cross, sub_z, num_ofNat]
  · have Q := VX.add (Y.const_mul w)
    refine (Q.congr_of_mem (fun u _ => ?_) ht).congr_deriv ?_
    · simp [State.inRotatingFrame, rotateInto, V3.cross, sub_x, num_ofNat, num_cos, num_sin]
    · simp only [rotatingAcceleration, gravity, rotatedNorm]
      simp [State.inRotatingFrame, rotateInto, V3.cross, sub_x, sub_y, sub_z, smul_x, smul_y,
        num_ofNat, num_cos, num_sin]
      ring
  · have Q := VY.sub (X.const_mul w)
    refine (Q.congr_of_mem (fun u _ => ?_) ht).congr_deriv ?_
    · simp [State.inRotatingFrame, rotateInto, V3.cross, sub_y, num_ofNat, num_cos, num_sin]
    · simp only [rotatingAcceleration, gravity, rotatedNorm]
      simp [State.inRotatingFrame, rotateInto, V3.cross, sub_x, sub_y, sub_z, smul_x, smul_y,
        num_ofNat, num_cos, num_sin]
      ring
  · refine (vz.congr_of_mem (fun u _ => ?_) ht).congr_deriv ?_
    · simp [State.inRotatingFrame, rotateInto, V3.cross, sub_z, num_ofNat]
    · simp only [rotatingAcceleration, gravity, rotatedNorm]
      simp [State.inRotatingFrame, rotateInto, V3.cross, sub_x, sub_y, sub_z, smul_z, num_ofNat]

/-! ## 케플러 방정식 -/

private theorem hasDerivAt_rightInverse (f f' g : ℝ → ℝ) (hf : ∀ x, HasDerivAt f (f' x) x)
    (hp : ∀ x, 0 < f' x) (hg : ∀ m, f (g m) = m) (m : ℝ) : HasDerivAt g (1 / f' (g m)) m := by
  have mono : StrictMono f := strictMono_of_deriv_pos fun x => by rw [(hf x).deriv]; exact hp x
  have surj : Function.Surjective f := fun m => ⟨g m, hg m⟩
  have ge : g = (mono.orderIsoOfSurjective f surj).symm := by
    funext y
    apply mono.injective
    rw [hg]
    exact ((mono.orderIsoOfSurjective f surj).apply_symm_apply y).symm
  have hc : ContinuousAt g m := by rw [ge]; exact (OrderIso.continuous _).continuousAt
  have := HasDerivAt.of_local_left_inverse hc (hf (g m)) (hp _).ne' (Filter.Eventually.of_forall hg)
  simpa [one_div] using this

private theorem hasDerivAt_ellipseMeanAnomaly (e x : ℝ) :
    HasDerivAt (ellipseMeanAnomaly e) (1 - e * Real.cos x) x :=
  (hasDerivAt_id x).sub ((Real.hasDerivAt_sin x).const_mul e)

private theorem hasDerivAt_hyperbolaMeanAnomaly (e x : ℝ) :
    HasDerivAt (hyperbolaMeanAnomaly e) (e * Real.cosh x - 1) x :=
  ((Real.hasDerivAt_sinh x).const_mul e).sub (hasDerivAt_id x)

private theorem ellipse_rate_pos {e : ℝ} (h0 : 0 ≤ e) (h1 : e < 1) (x : ℝ) :
    0 < 1 - e * Real.cos x := by
  nlinarith [Real.cos_le_one x]

private theorem hyperbola_rate_pos {e : ℝ} (h1 : 1 < e) (x : ℝ) : 0 < e * Real.cosh x - 1 := by
  nlinarith [Real.one_le_cosh x]

private theorem exists_ellipseMeanAnomaly_eq {e : ℝ} (h0 : 0 ≤ e) (h1 : e < 1) (m : ℝ) :
    ∃ E, ellipseMeanAnomaly e E = m := by
  have hc : Continuous (ellipseMeanAnomaly e) :=
    continuous_iff_continuousAt.2 fun x => (hasDerivAt_ellipseMeanAnomaly e x).continuousAt
  apply mem_range_of_exists_le_of_exists_ge hc
  · refine ⟨m - 1, ?_⟩
    change m - 1 - e * Real.sin (m - 1) ≤ m
    nlinarith [Real.neg_one_le_sin (m - 1)]
  · refine ⟨m + 1, ?_⟩
    change m ≤ m + 1 - e * Real.sin (m + 1)
    nlinarith [Real.sin_le_one (m + 1)]

private theorem exists_hyperbolaMeanAnomaly_eq {e : ℝ} (h1 : 1 < e) (m : ℝ) :
    ∃ H, hyperbolaMeanAnomaly e H = m := by
  have hc : Continuous (hyperbolaMeanAnomaly e) :=
    continuous_iff_continuousAt.2 fun x => (hasDerivAt_hyperbolaMeanAnomaly e x).continuousAt
  have hq : 0 ≤ |m| / (e - 1) := div_nonneg (abs_nonneg _) (by linarith)
  have hs : |m| / (e - 1) ≤ Real.sinh (|m| / (e - 1)) := Real.self_le_sinh_iff.2 hq
  have hm : (e - 1) * (|m| / (e - 1)) = |m| := by field_simp [(by linarith : e - 1 ≠ 0)]
  apply mem_range_of_exists_le_of_exists_ge hc
  · refine ⟨-(|m| / (e - 1)), ?_⟩
    change e * Real.sinh (-(|m| / (e - 1))) - -(|m| / (e - 1)) ≤ m
    rw [Real.sinh_neg]
    nlinarith [neg_abs_le m]
  · refine ⟨|m| / (e - 1), ?_⟩
    change m ≤ e * Real.sinh (|m| / (e - 1)) - |m| / (e - 1)
    nlinarith [le_abs_self m]

private theorem ellipseMeanAnomaly_ellipseAnomaly {e : ℝ} (h0 : 0 ≤ e) (h1 : e < 1) (m : ℝ) :
    ellipseMeanAnomaly e (ellipseAnomaly e m) = m :=
  Classical.epsilon_spec (exists_ellipseMeanAnomaly_eq h0 h1 m)

private theorem hyperbolaMeanAnomaly_hyperbolaAnomaly {e : ℝ} (h1 : 1 < e) (m : ℝ) :
    hyperbolaMeanAnomaly e (hyperbolaAnomaly e m) = m :=
  Classical.epsilon_spec (exists_hyperbolaMeanAnomaly_eq h1 m)

private theorem ellipseMeanAnomaly_injective {e : ℝ} (h0 : 0 ≤ e) (h1 : e < 1) :
    Function.Injective (ellipseMeanAnomaly e) :=
  (strictMono_of_deriv_pos fun x => by
    rw [(hasDerivAt_ellipseMeanAnomaly e x).deriv]; exact ellipse_rate_pos h0 h1 x).injective

private theorem hyperbolaMeanAnomaly_injective {e : ℝ} (h1 : 1 < e) :
    Function.Injective (hyperbolaMeanAnomaly e) :=
  (strictMono_of_deriv_pos fun x => by
    rw [(hasDerivAt_hyperbolaMeanAnomaly e x).deriv]; exact hyperbola_rate_pos h1 x).injective

theorem Elements.IsEllipse.unique_anomaly {el : Elements ℝ} (h : el.IsEllipse) (mu t : ℝ) :
    ∃ E, ellipseMeanAnomaly el.eccentricity E = el.meanAnomalyAt mu t ∧
      (∀ E', ellipseMeanAnomaly el.eccentricity E' = el.meanAnomalyAt mu t → E' = E) ∧
      el.ellipseAt mu t = el.ellipseState mu E := by
  exact ⟨_, ellipseMeanAnomaly_ellipseAnomaly h.2.1 h.2.2 _,
    fun _ h' => ellipseMeanAnomaly_injective h.2.1 h.2.2
      (h'.trans (ellipseMeanAnomaly_ellipseAnomaly h.2.1 h.2.2 _).symm), rfl⟩

theorem Elements.IsHyperbola.unique_anomaly {el : Elements ℝ} (h : el.IsHyperbola) (mu t : ℝ) :
    ∃ H, hyperbolaMeanAnomaly el.eccentricity H = el.meanAnomalyAt mu t ∧
      (∀ H', hyperbolaMeanAnomaly el.eccentricity H' = el.meanAnomalyAt mu t → H' = H) ∧
      el.hyperbolaAt mu t = el.hyperbolaState mu H := by
  exact ⟨_, hyperbolaMeanAnomaly_hyperbolaAnomaly h.2 _,
    fun _ h' => hyperbolaMeanAnomaly_injective h.2
      (h'.trans (hyperbolaMeanAnomaly_hyperbolaAnomaly h.2 _).symm), rfl⟩

/-! ## 궤도면 -/

private theorem periapsisAxis_dot_self (el : Elements ℝ) :
    el.periapsisAxis.dot el.periapsisAxis = 1 := by
  simp only [dot_eq, Elements.periapsisAxis, num_cos, num_sin]
  have a := Real.sin_sq_add_cos_sq (radians el.lan)
  have b := Real.sin_sq_add_cos_sq (radians el.inclination)
  have c := Real.sin_sq_add_cos_sq (radians el.argumentOfPeriapsis)
  set A := Real.sin (radians el.lan); set A' := Real.cos (radians el.lan)
  set B := Real.sin (radians el.inclination); set B' := Real.cos (radians el.inclination)
  set C := Real.sin (radians el.argumentOfPeriapsis)
  set C' := Real.cos (radians el.argumentOfPeriapsis)
  linear_combination (C' ^ 2 + B' ^ 2 * C ^ 2) * a + C ^ 2 * b + c

private theorem motionAxis_dot_self (el : Elements ℝ) : el.motionAxis.dot el.motionAxis = 1 := by
  simp only [dot_eq, Elements.motionAxis, num_cos, num_sin]
  have a := Real.sin_sq_add_cos_sq (radians el.lan)
  have b := Real.sin_sq_add_cos_sq (radians el.inclination)
  have c := Real.sin_sq_add_cos_sq (radians el.argumentOfPeriapsis)
  set A := Real.sin (radians el.lan); set A' := Real.cos (radians el.lan)
  set B := Real.sin (radians el.inclination); set B' := Real.cos (radians el.inclination)
  set C := Real.sin (radians el.argumentOfPeriapsis)
  set C' := Real.cos (radians el.argumentOfPeriapsis)
  linear_combination (C ^ 2 + B' ^ 2 * C' ^ 2) * a + C' ^ 2 * b + c

private theorem periapsisAxis_dot_motionAxis (el : Elements ℝ) :
    el.periapsisAxis.dot el.motionAxis = 0 := by
  simp only [dot_eq, Elements.periapsisAxis, Elements.motionAxis, num_cos, num_sin]
  have a := Real.sin_sq_add_cos_sq (radians el.lan)
  have b := Real.sin_sq_add_cos_sq (radians el.inclination)
  set A := Real.sin (radians el.lan); set A' := Real.cos (radians el.lan)
  set B := Real.sin (radians el.inclination); set B' := Real.cos (radians el.inclination)
  set C := Real.sin (radians el.argumentOfPeriapsis)
  set C' := Real.cos (radians el.argumentOfPeriapsis)
  linear_combination (-C * C' + B' ^ 2 * C * C') * a + C * C' * b

private theorem norm_in_orbit_plane (el : Elements ℝ) (x y R : ℝ) (hR : 0 ≤ R)
    (h : x * x + y * y = R * R) : (x • el.periapsisAxis + y • el.motionAxis).norm = R := by
  have a := periapsisAxis_dot_self el
  have b := motionAxis_dot_self el
  have c := periapsisAxis_dot_motionAxis el
  simp only [dot_eq] at a b c
  rw [norm_eq]; simp only [add_x, add_y, add_z, smul_x, smul_y, smul_z]
  rw [← Real.sqrt_mul_self hR, ← h]; congr 1
  linear_combination x * x * a + y * y * b + 2 * x * y * c

private theorem freeFall_of_planar (el : Elements ℝ) (mu : ℝ) (path : ℝ → State ℝ)
    (A B C D R : ℝ → ℝ)
    (hr : ∀ t, (path t).r = A t • el.periapsisAxis + B t • el.motionAxis)
    (hv : ∀ t, (path t).v = C t • el.periapsisAxis + D t • el.motionAxis)
    (hR : ∀ t, 0 < R t) (hRR : ∀ t, A t * A t + B t * B t = R t * R t)
    (hA : ∀ t, HasDerivAt A (C t) t) (hB : ∀ t, HasDerivAt B (D t) t)
    (hC : ∀ t, HasDerivAt C (-(mu / (R t * R t * R t)) * A t) t)
    (hD : ∀ t, HasDerivAt D (-(mu / (R t * R t * R t)) * B t) t) : FreeFall mu path := by
  intro t
  have hn : (path t).r.norm = R t := by
    rw [hr]; exact norm_in_orbit_plane el _ _ _ (hR t).le (hRR t)
  have positions : (fun u => (path u).r) =
      fun u => A u • el.periapsisAxis + B u • el.motionAxis := funext hr
  have velocities : (fun u => (path u).v) =
      fun u => C u • el.periapsisAxis + D u • el.motionAxis := funext hv
  rw [positions, velocities, hv t]
  refine ⟨⟨?_, ?_, ?_⟩, ⟨?_, ?_, ?_⟩⟩
  · exact ((hA t).mul_const _).add ((hB t).mul_const _)
  · exact ((hA t).mul_const _).add ((hB t).mul_const _)
  · exact ((hA t).mul_const _).add ((hB t).mul_const _)
  · refine (((hC t).mul_const el.periapsisAxis.x).add
      ((hD t).mul_const el.motionAxis.x)).congr_deriv ?_
    rw [gravity, hn, hr t]; simp only [smul_x, add_x]; ring
  · refine (((hC t).mul_const el.periapsisAxis.y).add
      ((hD t).mul_const el.motionAxis.y)).congr_deriv ?_
    rw [gravity, hn, hr t]; simp only [smul_y, add_y]; ring
  · refine (((hC t).mul_const el.periapsisAxis.z).add
      ((hD t).mul_const el.motionAxis.z)).congr_deriv ?_
    rw [gravity, hn, hr t]; simp only [smul_z, add_z]; ring

private theorem meanMotion_sq_mul_cube (mu a : ℝ) (hmu : 0 < mu) (ha : a ≠ 0) :
    meanMotion mu a ^ 2 * |a| ^ 3 = mu := by
  have : 0 < |a| := abs_pos.2 ha
  simp only [meanMotion, num_sqrt, num_abs]
  rw [Real.sq_sqrt (by positivity)]; field_simp

private theorem hasDerivAt_meanAnomalyAt (mu : ℝ) (el : Elements ℝ) (t : ℝ) :
    HasDerivAt (fun u => el.meanAnomalyAt mu u) (meanMotion mu el.semiMajorAxis) t := by
  exact ((((hasDerivAt_id t).sub_const el.epoch).const_mul
    (meanMotion mu el.semiMajorAxis)).const_add el.meanAnomalyAtEpoch).congr_deriv (by ring)

theorem Elements.IsEllipse.freeFall {el : Elements ℝ} (h : el.IsEllipse) {mu : ℝ} (hmu : 0 < mu) :
    FreeFall mu (el.ellipseAt mu) := by
  obtain ⟨ha, h0, h1⟩ := h
  set a := el.semiMajorAxis with haa
  set e := el.eccentricity with hee
  set n := meanMotion mu a with hn
  set E : ℝ → ℝ := fun t => ellipseAnomaly e (el.meanAnomalyAt mu t) with hE
  have n2 : n ^ 2 * a ^ 3 = mu := by
    have := meanMotion_sq_mul_cube mu a hmu ha.ne'; rwa [abs_of_pos ha] at this
  have dE : ∀ t, HasDerivAt E (n / (1 - e * Real.cos (E t))) t := fun t => by
    have := (hasDerivAt_rightInverse _ _ _ (hasDerivAt_ellipseMeanAnomaly e)
      (ellipse_rate_pos h0 h1) (ellipseMeanAnomaly_ellipseAnomaly h0 h1)
      (el.meanAnomalyAt mu t)).comp t (hasDerivAt_meanAnomalyAt mu el t)
    refine this.congr_deriv ?_
    rw [one_div, inv_mul_eq_div]
  set s := Real.sqrt (1 - e * e) with hs
  have s2 : s ^ 2 = 1 - e * e := Real.sq_sqrt (by nlinarith)
  have pos : ∀ t, 0 < 1 - e * Real.cos (E t) := fun t => ellipse_rate_pos h0 h1 _
  have cs : ∀ t, Real.sin (E t) ^ 2 = 1 - Real.cos (E t) ^ 2 := fun t => by
    linarith [Real.sin_sq_add_cos_sq (E t)]
  have dc := fun t => (Real.hasDerivAt_cos (E t)).comp t (dE t)
  have ds := fun t => (Real.hasDerivAt_sin (E t)).comp t (dE t)
  have dr := fun t => (hasDerivAt_const t n).div (((dc t).const_mul e).const_sub 1) (pos t).ne'
  refine freeFall_of_planar el mu _ (fun t => a * (Real.cos (E t) - e))
    (fun t => a * s * Real.sin (E t))
    (fun t => -(a * Real.sin (E t) * (n / (1 - e * Real.cos (E t)))))
    (fun t => a * s * Real.cos (E t) * (n / (1 - e * Real.cos (E t))))
    (fun t => a * (1 - e * Real.cos (E t))) ?_ ?_ ?_ ?_ ?_ ?_ ?_ ?_
  · intro t
    simp only [Elements.ellipseAt, Elements.ellipseState, num_ofNat, num_cos, num_sin, num_sqrt]
    push_cast; rfl
  · intro t
    simp only [Elements.ellipseAt, Elements.ellipseState, num_ofNat, num_cos, num_sin, num_sqrt]
    push_cast; rfl
  · intro t; exact mul_pos ha (pos t)
  · intro t; linear_combination a ^ 2 * Real.sin (E t) ^ 2 * s2 + a ^ 2 * (1 - e * e) * cs t
  · intro t; refine (((dc t).sub_const e).const_mul a).congr_deriv ?_; ring
  · intro t; refine ((ds t).const_mul (a * s)).congr_deriv ?_; ring
  · intro t; refine (((ds t).const_mul a).mul (dr t)).neg.congr_deriv ?_
    have := (pos t).ne'; have := ha.ne'
    simp only [Function.comp, Pi.div_apply]
    rw [← n2]; field_simp; ring_nf; rw [cs t]
    ring
  · intro t; refine (((dc t).const_mul (a * s)).mul (dr t)).congr_deriv ?_
    have := (pos t).ne'; have := ha.ne'
    simp only [Function.comp, Pi.div_apply]
    rw [← n2]; field_simp; ring_nf

theorem Elements.IsHyperbola.freeFall {el : Elements ℝ} (h : el.IsHyperbola) {mu : ℝ}
    (hmu : 0 < mu) : FreeFall mu (el.hyperbolaAt mu) := by
  obtain ⟨ha, h1⟩ := h
  set a := el.semiMajorAxis with haa
  set e := el.eccentricity with hee
  set n := meanMotion mu a with hn
  set H : ℝ → ℝ := fun t => hyperbolaAnomaly e (el.meanAnomalyAt mu t) with hH
  have n2 : n ^ 2 * (-a) ^ 3 = mu := by
    have := meanMotion_sq_mul_cube mu a hmu ha.ne; rwa [abs_of_neg ha] at this
  have dH : ∀ t, HasDerivAt H (n / (e * Real.cosh (H t) - 1)) t := fun t => by
    have := (hasDerivAt_rightInverse _ _ _ (hasDerivAt_hyperbolaMeanAnomaly e)
      (hyperbola_rate_pos h1) (hyperbolaMeanAnomaly_hyperbolaAnomaly h1)
      (el.meanAnomalyAt mu t)).comp t (hasDerivAt_meanAnomalyAt mu el t)
    refine this.congr_deriv ?_
    rw [one_div, inv_mul_eq_div]
  set s := Real.sqrt (e * e - 1) with hs
  have s2 : s ^ 2 = e * e - 1 := Real.sq_sqrt (by nlinarith)
  have pos : ∀ t, 0 < e * Real.cosh (H t) - 1 := fun t => hyperbola_rate_pos h1 _
  have cs : ∀ t, Real.sinh (H t) ^ 2 = Real.cosh (H t) ^ 2 - 1 := fun t => by
    linarith [Real.cosh_sq (H t)]
  have dc := fun t => (Real.hasDerivAt_cosh (H t)).comp t (dH t)
  have ds := fun t => (Real.hasDerivAt_sinh (H t)).comp t (dH t)
  have dr := fun t => (hasDerivAt_const t n).div (((dc t).const_mul e).sub_const 1) (pos t).ne'
  refine freeFall_of_planar el mu _ (fun t => -a * (e - Real.cosh (H t)))
    (fun t => -a * s * Real.sinh (H t))
    (fun t => (a * Real.sinh (H t) * (n / (e * Real.cosh (H t) - 1))))
    (fun t => -a * s * Real.cosh (H t) * (n / (e * Real.cosh (H t) - 1)))
    (fun t => -a * (e * Real.cosh (H t) - 1)) ?_ ?_ ?_ ?_ ?_ ?_ ?_ ?_
  · intro t
    simp only [Elements.hyperbolaAt, Elements.hyperbolaState, num_ofNat, num_cosh, num_sinh,
      num_sqrt]
    push_cast; rfl
  · intro t
    simp only [Elements.hyperbolaAt, Elements.hyperbolaState, num_ofNat, num_cosh, num_sinh,
      num_sqrt]
    push_cast; rfl
  · intro t; exact mul_pos (by linarith) (pos t)
  · intro t; linear_combination a ^ 2 * Real.sinh (H t) ^ 2 * s2 + a ^ 2 * (e * e - 1) * cs t
  · intro t; refine (((dc t).const_sub e).const_mul (-a)).congr_deriv ?_; ring
  · intro t; refine ((ds t).const_mul (-a * s)).congr_deriv ?_; ring
  · intro t; refine (((ds t).const_mul a).mul (dr t)).congr_deriv ?_
    have := (pos t).ne'
    simp only [Function.comp, Pi.div_apply]
    rw [← n2]
    have ha2 := ha.ne
    field_simp; ring_nf; rw [cs t]
    ring
  · intro t; refine (((dc t).const_mul (-a * s)).mul (dr t)).congr_deriv ?_
    have := (pos t).ne'
    simp only [Function.comp, Pi.div_apply]
    rw [← n2]
    have ha2 := ha.ne
    field_simp; ring_nf

/-! ## 속한 천체와 기준 천체 바꾸기 -/

mutual

private theorem dominant_reaches (top : BodyTree) (p : V3 ℝ) :
    BodyTree.Reaches p top (top.dominant p) ∧
      ∀ child ∈ (top.dominant p).children, ¬ child.Contains p := by
  match top with
  | .node id q s children =>
    have among := dominantAmong_reaches children p
    rw [BodyTree.dominant]
    cases hfound : BodyTree.dominantAmong children p with
    | none => rw [hfound] at among; exact ⟨.here _, among⟩
    | some b =>
      rw [hfound] at among
      obtain ⟨c, hc, hp, hreach, hinner⟩ := among
      exact ⟨.down hc hp hreach, hinner⟩

private theorem dominantAmong_reaches (l : List BodyTree) (p : V3 ℝ) :
    match BodyTree.dominantAmong l p with
    | none => ∀ c ∈ l, ¬ c.Contains p
    | some b => ∃ c ∈ l, c.Contains p ∧ BodyTree.Reaches p c b ∧
        ∀ d ∈ b.children, ¬ d.Contains p := by
  match l with
  | [] => simp [BodyTree.dominantAmong]
  | b :: rest =>
    rw [BodyTree.dominantAmong]
    by_cases hb : b.Contains p
    · simp only [hb, ite_true]
      exact ⟨b, by simp, hb, (dominant_reaches b p).1, (dominant_reaches b p).2⟩
    · simp only [hb, ite_false]
      have among := dominantAmong_reaches rest p
      cases hfound : BodyTree.dominantAmong rest p with
      | none =>
        rw [hfound] at among
        intro c hc
        rcases List.mem_cons.1 hc with rfl | h
        exacts [hb, among c h]
      | some d =>
        rw [hfound] at among
        obtain ⟨c, hc, found⟩ := among
        exact ⟨c, by simp [hc], found⟩

end

theorem BodyTree.dominant_innermost (top : BodyTree) (p : V3 ℝ) :
    BodyTree.Reaches p top (top.dominant p) ∧
      ∀ child ∈ (top.dominant p).children, ¬ child.Contains p := by
  exact dominant_reaches top p

theorem State.toParent_toChild (s child : State ℝ) : (s.toChild child).toParent child = s := by
  apply state_ext <;> apply vec_ext <;>
    simp [State.toChild, State.toParent, add_x, add_y, add_z, sub_x, sub_y, sub_z]

theorem State.toChild_toParent (s child : State ℝ) : (s.toParent child).toChild child = s := by
  apply state_ext <;> apply vec_ext <;>
    simp [State.toChild, State.toParent, add_x, add_y, add_z, sub_x, sub_y, sub_z]

/-! ## 만남과 탈출 -/

theorem Approach.IsEncounter.enters_soi {a : Approach} (h : a.IsEncounter)
    (vessel body : ℝ → State ℝ)
    (closest : ∀ d ∈ a.closest, ∃ t, d = ((vessel t).r - (body t).r).norm) :
    ∃ t, ((vessel t).r - (body t).r).norm < a.soi := by
  obtain ⟨-, -, -, -, ⟨d, hd, hl⟩, -⟩ := h
  obtain ⟨t, rfl⟩ := closest d hd
  exact ⟨t, hl⟩

private theorem exists_time_meanAnomalyAt_eq (mu : ℝ) (el : Elements ℝ) (hmu : 0 < mu)
    (ha : el.semiMajorAxis ≠ 0) (m : ℝ) : ∃ t, el.meanAnomalyAt mu t = m := by
  have hn : meanMotion mu el.semiMajorAxis ≠ 0 := by
    intro h
    have := meanMotion_sq_mul_cube mu _ hmu ha
    rw [h] at this; simp at this; linarith
  refine ⟨el.epoch + (m - el.meanAnomalyAtEpoch) / meanMotion mu el.semiMajorAxis, ?_⟩
  simp only [Elements.meanAnomalyAt]; field_simp; ring

private theorem norm_ellipseState_r {el : Elements ℝ} (h : el.IsEllipse) (mu E : ℝ) :
    (el.ellipseState mu E).r.norm = el.semiMajorAxis * (1 - el.eccentricity * Real.cos E) := by
  obtain ⟨ha, h0, h1⟩ := h
  have s2 : Real.sqrt (1 - el.eccentricity * el.eccentricity) ^ 2 = _ :=
    Real.sq_sqrt (by nlinarith)
  refine norm_in_orbit_plane el _ _ _ (mul_pos ha (ellipse_rate_pos h0 h1 E)).le ?_
  simp only [num_ofNat, num_cos, num_sin, num_sqrt]; push_cast
  linear_combination el.semiMajorAxis ^ 2 * Real.sin E ^ 2 * s2 +
    el.semiMajorAxis ^ 2 * (1 - el.eccentricity * el.eccentricity) * (Real.sin_sq_add_cos_sq E)

private theorem norm_hyperbolaState_r {el : Elements ℝ} (h : el.IsHyperbola) (mu H : ℝ) :
    (el.hyperbolaState mu H).r.norm =
      -el.semiMajorAxis * (el.eccentricity * Real.cosh H - 1) := by
  obtain ⟨ha, h1⟩ := h
  have s2 : Real.sqrt (el.eccentricity * el.eccentricity - 1) ^ 2 = _ :=
    Real.sq_sqrt (by nlinarith)
  refine norm_in_orbit_plane el _ _ _
    (mul_pos (by linarith) (hyperbola_rate_pos h1 H)).le ?_
  simp only [num_ofNat, num_cosh, num_sinh, num_sqrt]; push_cast
  linear_combination el.semiMajorAxis ^ 2 * Real.sinh H ^ 2 * s2 -
    el.semiMajorAxis ^ 2 * (el.eccentricity * el.eccentricity - 1) * (Real.cosh_sq H)

theorem patchEnd_escape_iff_ellipse {el : Elements ℝ} (h : el.IsEllipse) {mu : ℝ} (hmu : 0 < mu)
    {hit : Prop} (noHit : ¬ hit) (soi : ℝ) :
    patchEnd hit (some soi) el = .escape ↔ ∃ t, soi < (el.ellipseAt mu t).r.norm := by
  have beyondApoapsis : patchEnd hit (some soi) el = .escape ↔ soi < el.apoapsisRadius := by
    simp only [patchEnd, noHit, ite_false, not_le.2 h.2.2, or_false]
    split_ifs with q <;> simp [q]
  rw [beyondApoapsis]
  constructor
  · intro hs
    obtain ⟨t, ht⟩ := exists_time_meanAnomalyAt_eq mu el hmu h.1.ne'
      (ellipseMeanAnomaly el.eccentricity Real.pi)
    refine ⟨t, ?_⟩
    obtain ⟨E, -, unique, state⟩ := h.unique_anomaly mu t
    rw [state, ← unique Real.pi ht.symm, norm_ellipseState_r h, Real.cos_pi]
    simp only [Elements.apoapsisRadius] at hs; linarith
  · rintro ⟨t, ht⟩
    refine ht.trans_le ?_
    simp only [Elements.ellipseAt]
    rw [norm_ellipseState_r h]; simp only [Elements.apoapsisRadius]
    set E := ellipseAnomaly el.eccentricity (el.meanAnomalyAt mu t)
    have := mul_nonneg h.1.le
      (mul_nonneg h.2.1 (by linarith [Real.neg_one_le_cos E] : 0 ≤ 1 + Real.cos E))
    nlinarith

theorem patchEnd_escape_iff_hyperbola {el : Elements ℝ} (h : el.IsHyperbola) {mu : ℝ}
    (hmu : 0 < mu) {hit : Prop} (noHit : ¬ hit) (soi : ℝ) :
    patchEnd hit (some soi) el = .escape ↔ ∃ t, soi < (el.hyperbolaAt mu t).r.norm := by
  have escapes : patchEnd hit (some soi) el = .escape := by simp [patchEnd, noHit, h.2.le]
  simp only [escapes, true_iff]
  have ha : 0 < -el.semiMajorAxis := by linarith [h.1]
  set H := |soi| / (-el.semiMajorAxis) / (el.eccentricity - 1) + 1 with hH
  obtain ⟨t, ht⟩ := exists_time_meanAnomalyAt_eq mu el hmu h.1.ne
    (hyperbolaMeanAnomaly el.eccentricity H)
  refine ⟨t, ?_⟩
  obtain ⟨E, -, unique, state⟩ := h.unique_anomaly mu t
  rw [state, ← unique H ht.symm, norm_hyperbolaState_r h]
  have he : 0 < el.eccentricity - 1 := by linarith [h.2]
  have hq : 0 ≤ |soi| / (-el.semiMajorAxis) / (el.eccentricity - 1) := by positivity
  have hc : H ≤ Real.cosh H :=
    (Real.self_le_sinh_iff.2 (by linarith)).trans (Real.sinh_lt_cosh H).le
  have h5 : (el.eccentricity - 1) * (H - 1) = |soi| / (-el.semiMajorAxis) := by
    rw [hH]; field_simp; ring
  have h6 : -el.semiMajorAxis * (|soi| / (-el.semiMajorAxis)) = |soi| :=
    mul_div_cancel₀ _ ha.ne'
  have h7 : |soi| / (-el.semiMajorAxis) < el.eccentricity * Real.cosh H - 1 := by
    nlinarith [mul_le_mul_of_nonneg_left hc (by linarith : 0 ≤ el.eccentricity)]
  calc soi ≤ |soi| := le_abs_self _
    _ = _ := h6.symm
    _ < _ := mul_lt_mul_of_pos_left h7 ha

/-! ## 전이와 기동 -/

theorem transfer_meets_target {mu r1 r2 : ℝ} (hmu : 0 < mu) (h1 : 0 < r1) (h2 : 0 < r2) :
    transferPhaseAngle r1 r2 + meanMotion mu r2 * transferTime mu r1 r2 = Real.pi := by
  simp only [transferPhaseAngle, meanMotion, transferTime, num_ofNat, num_abs, num_sqrt, num_pi,
    num_pow, abs_of_pos h2]
  push_cast
  have hx : 0 ≤ (r1 + r2) / (2 * r2) := by positivity
  have e1 : ((r1 + r2) / (2 * r2)) ^ (3 / 2 : ℝ) =
      Real.sqrt (((r1 + r2) / (2 * r2)) ^ 3) := by
    rw [Real.sqrt_eq_rpow, ← Real.rpow_natCast, ← Real.rpow_mul hx]; norm_num
  have e2 : Real.sqrt (mu / (r2 * r2 * r2)) *
        Real.sqrt ((r1 + r2) * (r1 + r2) * (r1 + r2) / (8 * mu)) =
      Real.sqrt (((r1 + r2) / (2 * r2)) ^ 3) := by
    rw [← Real.sqrt_mul (by positivity)]
    congr 1
    field_simp
    norm_num
  rw [e1, ← e2]; ring

theorem ejection_energy {mu r0 soi : ℝ} (hmu : 0 < mu) (h0 : 0 < r0) (hs : r0 ≤ soi)
    (boundarySpeed : ℝ) :
    ejectionSpeed mu (Real.sqrt (mu / r0)) soi boundarySpeed ^ 2 / 2 - mu / r0 =
      boundarySpeed ^ 2 / 2 - mu / soi := by
  simp only [ejectionSpeed, num_ofNat, num_sqrt]
  push_cast
  have e : 2 * √(mu / r0) * √(mu / r0) = 2 * (mu / r0) := by
    rw [mul_assoc, Real.mul_self_sqrt (by positivity)]
  have hle : mu / soi ≤ mu / r0 := div_le_div_of_nonneg_left hmu.le h0 hs
  rw [e, Real.sq_sqrt]
  · ring
  · have : 2 * mu / soi = 2 * (mu / soi) := by ring
    rw [this]; nlinarith [mul_self_nonneg boundarySpeed]

theorem impulse_energy (mu : ℝ) (s : State ℝ) (dv : V3 ℝ) :
    energy mu (s.impulse dv) - energy mu s = s.v.dot dv + dv.dot dv / 2 := by
  simp only [energy, State.impulse, dot_eq, add_x, add_y, add_z, num_ofNat]; push_cast; ring

theorem burn_offset (g : V3 ℝ) (s : State ℝ) (t0 node start : ℝ) {duration : ℝ}
    (hd : 0 < duration) (dv : V3 ℝ) (t : ℝ) :
    (burnPath g s t0 start duration dv t).v = (nodePath g s t0 node dv t).v ∧
    (burnPath g s t0 start duration dv t).r - (nodePath g s t0 node dv t).r =
      (node - (start + duration / 2)) • dv := by
  constructor <;> apply vec_ext <;>
    simp only [burnPath, nodePath, State.accelerate, State.impulse, add_x, add_y, add_z, sub_x,
      sub_y, sub_z, smul_x, smul_y, smul_z, num_ofNat] <;>
    push_cast <;> field_simp <;> ring

/-! ## 최근접 -/

private theorem separation_eq_sqrt (a b : ℝ → State ℝ) (t : ℝ) :
    separation a b t =
      Real.sqrt (((a t).r.x - (b t).r.x) * ((a t).r.x - (b t).r.x) +
        ((a t).r.y - (b t).r.y) * ((a t).r.y - (b t).r.y) +
        ((a t).r.z - (b t).r.z) * ((a t).r.z - (b t).r.z)) := rfl

private theorem separation_mul_self (a b : ℝ → State ℝ) (t : ℝ) :
    separation a b t * separation a b t =
      ((a t).r.x - (b t).r.x) * ((a t).r.x - (b t).r.x) +
        ((a t).r.y - (b t).r.y) * ((a t).r.y - (b t).r.y) +
        ((a t).r.z - (b t).r.z) * ((a t).r.z - (b t).r.z) := by
  rw [separation_eq_sqrt]
  exact Real.mul_self_sqrt (by
    nlinarith [mul_self_nonneg ((a t).r.x - (b t).r.x), mul_self_nonneg ((a t).r.y - (b t).r.y),
      mul_self_nonneg ((a t).r.z - (b t).r.z)])

theorem exists_isClosestTime {mu start stop : ℝ} {a b : ℝ → State ℝ} (h : start ≤ stop)
    (ha : FreeFallOn mu (Set.Icc start stop) a) (hb : FreeFallOn mu (Set.Icc start stop) b) :
    ∃ t, IsClosestTime a b start stop t := by
  have continuous : ContinuousOn (separation a b) (Set.Icc start stop) := by
    intro t ht
    obtain ⟨⟨ax, ay, az⟩, -⟩ := ha t ht
    obtain ⟨⟨bx, bY, bz⟩, -⟩ := hb t ht
    have x := ax.continuousWithinAt.sub bx.continuousWithinAt
    have y := ay.continuousWithinAt.sub bY.continuousWithinAt
    have z := az.continuousWithinAt.sub bz.continuousWithinAt
    exact (((x.mul x).add (y.mul y)).add (z.mul z)).sqrt
  obtain ⟨t, ht, least⟩ := isCompact_Icc.exists_isMinOn (Set.nonempty_Icc.2 h) continuous
  exact ⟨t, ht, fun u hu => least hu⟩

theorem IsClosestTime.dot_eq_zero {mu start stop t : ℝ} {a b : ℝ → State ℝ}
    (h : IsClosestTime a b start stop t) (ha : FreeFallOn mu (Set.Icc start stop) a)
    (hb : FreeFallOn mu (Set.Icc start stop) b) (h1 : start < t) (h2 : t < stop) :
    ((a t).r - (b t).r).dot ((a t).v - (b t).v) = 0 := by
  have near : Set.Icc start stop ∈ nhds t := Icc_mem_nhds h1 h2
  obtain ⟨⟨ax, ay, az⟩, -⟩ := ha t h.1
  obtain ⟨⟨bx, bY, bz⟩, -⟩ := hb t h.1
  have x := (ax.hasDerivAt near).sub (bx.hasDerivAt near)
  have y := (ay.hasDerivAt near).sub (bY.hasDerivAt near)
  have z := (az.hasDerivAt near).sub (bz.hasDerivAt near)
  have squared := ((x.mul x).add (y.mul y)).add (z.mul z)
  have least : IsLocalMin (fun u => ((a u).r.x - (b u).r.x) * ((a u).r.x - (b u).r.x) +
      ((a u).r.y - (b u).r.y) * ((a u).r.y - (b u).r.y) +
      ((a u).r.z - (b u).r.z) * ((a u).r.z - (b u).r.z)) t := by
    filter_upwards [near] with u hu
    rw [← separation_mul_self, ← separation_mul_self]
    exact mul_self_le_mul_self (Real.sqrt_nonneg _) (h.2 u hu)
  have zero := least.hasDerivAt_eq_zero squared
  simp only [Pi.sub_apply] at zero
  simp only [dot_eq, sub_x, sub_y, sub_z]
  linarith

theorem TargetMarker.closest_le_shownDistance (m : TargetMarker) {start stop t : ℝ}
    (inRange : m.shownTime ∈ Set.Icc start stop)
    (h : IsClosestTime m.vesselPath m.targetPath start stop t) :
    separation m.vesselPath m.targetPath t ≤ m.shownDistance :=
  h.2 _ inRange

theorem synodicPeriod_turns {mu : ℝ} (hmu : 0 < mu) {first second : Elements ℝ}
    (h1 : first.IsEllipse) (h2 : second.IsEllipse) (hne : first.period mu ≠ second.period mu) :
    ∃ T, synodicPeriod mu first second = some T ∧ ∀ t,
      (first.meanAnomalyAt mu (t + T) - second.meanAnomalyAt mu (t + T)) -
        (first.meanAnomalyAt mu t - second.meanAnomalyAt mu t) = 2 * Real.pi := by
  refine ⟨_, by
    rw [synodicPeriod, ite_eq_left h1.2.2, ite_eq_left h2.2.2, ite_eq_right hne], fun t => ?_⟩
  have positive : ∀ a : ℝ, 0 < a → 0 < meanMotion mu a := fun a ha =>
    Real.sqrt_pos.2 (div_pos hmu (mul_pos (mul_pos (abs_pos.2 ha.ne') (abs_pos.2 ha.ne'))
      (abs_pos.2 ha.ne')))
  have n1 := positive _ h1.1
  have n2 := positive _ h2.1
  simp only [Elements.period, Elements.meanAnomalyAt] at hne ⊢
  set n := meanMotion mu first.semiMajorAxis
  set k := meanMotion mu second.semiMajorAxis
  have hpi := Real.pi_pos
  have hnk : n - k ≠ 0 := fun e => hne (by rw [sub_eq_zero.1 e])
  have cycle : 2 * Real.pi / k * (2 * Real.pi / n) / (2 * Real.pi / k - 2 * Real.pi / n) =
      2 * Real.pi / (n - k) := by
    have : 2 * Real.pi / k - 2 * Real.pi / n = 2 * Real.pi * (n - k) / (k * n) := by
      field_simp
    rw [this]; field_simp
  rw [cycle]
  field_simp
  ring

theorem ClosestSearch.closest_spec (q : ClosestSearch) (vessel body : ℝ → State ℝ)
    (s : SearchState) (reason : SearchEnd) {d : ℝ} (h : d ∈ q.closest vessel body s reason) :
    ∃ t, d = separation vessel body t ∧ ∀ start stop, t ∈ Set.Icc start stop →
      ∀ u, IsClosestTime vessel body start stop u → separation vessel body u ≤ d := by
  have real : ∀ t, d = separation vessel body t → ∃ t, d = separation vessel body t ∧
      ∀ start stop, t ∈ Set.Icc start stop →
        ∀ u, IsClosestTime vessel body start stop u → separation vessel body u ≤ d :=
    fun t e => ⟨t, e, fun _ _ inRange _ least => e ▸ least.2 _ inRange⟩
  cases reason <;> simp only [ClosestSearch.closest, Option.mem_def, Option.some.injEq,
    reduceCtorEq] at h
  all_goals exact real _ h.symm

/-! ## 람베르트 풀이 -/

private theorem withSignOf_mul_self (s x : ℝ) :
    LambertNum.withSignOf s x * LambertNum.withSignOf s x = x * x := by
  change (if s < 0 then -x else x) * (if s < 0 then -x else x) = x * x
  split <;> ring

private theorem norm_mul_self (a : V3 ℝ) : a.norm * a.norm = a.dot a :=
  Real.mul_self_sqrt (by
    simp only [dot_eq]
    nlinarith [mul_self_nonneg a.x, mul_self_nonneg a.y, mul_self_nonneg a.z])

/-- 두 끝의 속도를 이루는 두 속력의 곱은 `x`에 상관없다. -/
private theorem chordSpeed_mul_radialSpeed (p : Lambert ℝ) (x : ℝ) (hmu : 0 ≤ p.mu)
    (hi : 0 < p.inner) (hc : 0 < p.chord) :
    p.chordSpeed x * p.radialSpeed x * (p.outer * p.inner) = 2 * p.chord * p.mu := by
  have sum : p.outer = p.inner + 2 * p.chord := by simp only [Lambert.outer, Lambert.inner]; ring
  have ho : 0 < p.outer := by linarith
  have ratio : p.angleParameter * p.angleParameter = p.inner / p.outer := by
    simp only [Lambert.angleParameter, withSignOf_mul_self, num_sqrt]
    exact Real.mul_self_sqrt (by positivity)
  have ratio_le : p.inner / p.outer ≤ 1 := (div_le_one ho).2 (by linarith)
  have partner : p.partner x * p.partner x = 1 - p.inner / p.outer * (1 - x * x) := by
    simp only [Lambert.partner, withSignOf_mul_self, num_sqrt, num_ofNat, ratio, Nat.cast_one]
    have ratio_mul := mul_nonneg (div_pos hi ho).le (mul_self_nonneg x)
    exact Real.mul_self_sqrt (by linarith)
  have mu := Real.mul_self_sqrt hmu
  have inner := Real.mul_self_sqrt hi.le
  have outer := Real.mul_self_sqrt ho.le
  have product : p.chordSpeed x * p.radialSpeed x =
      p.mu * (p.partner x * p.partner x / p.inner - x * x / p.outer) := by
    have si := (Real.sqrt_pos.2 hi).ne'
    have so := (Real.sqrt_pos.2 ho).ne'
    calc p.chordSpeed x * p.radialSpeed x
        = (√p.mu * √p.mu) * (p.partner x * p.partner x / (√p.inner * √p.inner) -
            x * x / (√p.outer * √p.outer)) := by
          simp only [Lambert.chordSpeed, Lambert.radialSpeed, num_sqrt]
          field_simp
          ring
      _ = _ := by rw [mu, inner, outer]
  rw [product, partner]
  field_simp
  rw [sum]
  ring

/-- 두 위치가 천체 중심을 지나는 한 직선 위에 있지 않으면, 어떤 `x`로 구한 속도든 두 끝의 에너지와 각운동량이 같다. `x`가
시간 식을 채우는지와 상관없으므로, 그 속도로 떠나 정한 시간에 닿는다는 뜻이 아니다. -/
theorem Lambert.conserves (p : Lambert ℝ) (hmu : 0 ≤ p.mu)
    (h : (p.departure.cross p.arrival).norm ≠ 0) (x : ℝ) :
    energy p.mu ⟨p.departure, p.departureVelocity x⟩ =
        energy p.mu ⟨p.arrival, p.arrivalVelocity x⟩ ∧
      p.departure.cross (p.departureVelocity x) = p.arrival.cross (p.arrivalVelocity x) := by
  have n1 := norm_mul_self p.departure
  have n2 := norm_mul_self p.arrival
  have nc : p.chord * p.chord = _ := norm_mul_self (p.arrival - p.departure)
  have cross : (p.departure.cross p.arrival).norm * (p.departure.cross p.arrival).norm =
      (p.departure.y * p.arrival.z - p.departure.z * p.arrival.y) *
          (p.departure.y * p.arrival.z - p.departure.z * p.arrival.y) +
        (p.departure.z * p.arrival.x - p.departure.x * p.arrival.z) *
          (p.departure.z * p.arrival.x - p.departure.x * p.arrival.z) +
        (p.departure.x * p.arrival.y - p.departure.y * p.arrival.x) *
          (p.departure.x * p.arrival.y - p.departure.y * p.arrival.x) := norm_mul_self _
  have cross_pos : 0 < (p.departure.cross p.arrival).norm :=
    lt_of_le_of_ne (Real.sqrt_nonneg _) (Ne.symm h)
  have r1_nonneg : 0 ≤ p.departure.norm := Real.sqrt_nonneg _
  have r2_nonneg : 0 ≤ p.arrival.norm := Real.sqrt_nonneg _
  have c_nonneg : 0 ≤ p.chord := Real.sqrt_nonneg _
  simp only [dot_eq, sub_x, sub_y, sub_z] at n1 n2 nc
  set r1 := p.departure.norm with hr1
  set r2 := p.arrival.norm with hr2
  set c := p.chord with hc
  set dot := p.departure.x * p.arrival.x + p.departure.y * p.arrival.y +
    p.departure.z * p.arrival.z with hdot
  have lagrange : 0 < (r1 * r2) * (r1 * r2) - dot * dot := by
    have : (r1 * r2) * (r1 * r2) = (r1 * r1) * (r2 * r2) := by ring
    rw [this, n1, n2, hdot]
    have := mul_pos cross_pos cross_pos
    rw [cross] at this
    linarith
  have r12_nonneg : 0 ≤ r1 * r2 := mul_nonneg r1_nonneg r2_nonneg
  have bound : |dot| < r1 * r2 := abs_lt_of_sq_lt_sq (by nlinarith) r12_nonneg
  have above := (abs_lt.1 bound).1
  have below := (abs_lt.1 bound).2
  have r12_pos : 0 < r1 * r2 := lt_of_le_of_lt (abs_nonneg _) bound
  have r1_pos : 0 < r1 := lt_of_le_of_ne r1_nonneg fun e => by rw [← e] at r12_pos; simp at r12_pos
  have r2_pos : 0 < r2 := lt_of_le_of_ne r2_nonneg fun e => by rw [← e] at r12_pos; simp at r12_pos
  have chord_sq : c * c = r1 * r1 + r2 * r2 - 2 * dot := by rw [nc, n1, n2, hdot]; ring
  have c_pos : 0 < c := lt_of_le_of_ne c_nonneg fun e => by
    rw [← e] at chord_sq; nlinarith [mul_self_nonneg (r1 - r2)]
  have inner_eq : p.inner = r1 + r2 - c := rfl
  have outer_eq : p.outer = r1 + r2 + c := rfl
  have inner_pos : 0 < p.inner := by rw [inner_eq]; nlinarith
  have speeds := chordSpeed_mul_radialSpeed p x hmu inner_pos c_pos
  have product : p.outer * p.inner = 2 * (r1 * r2 + dot) := by
    rw [inner_eq, outer_eq]; linear_combination -chord_sq
  rw [product, ← hc] at speeds
  set along := p.chordSpeed x
  set outward := p.radialSpeed x
  constructor
  · have start_sq : (p.departureVelocity x).dot (p.departureVelocity x) =
        along * along + outward * outward + 2 * (along / c) * (outward / r1) * (dot - r1 * r1) := by
      have : (p.departureVelocity x).dot (p.departureVelocity x) =
          (along / c) * (along / c) * (c * c) + (outward / r1) * (outward / r1) * (r1 * r1) +
            2 * (along / c) * (outward / r1) * (dot - r1 * r1) := by
        rw [nc, n1, hdot]
        simp only [Lambert.departureVelocity, dot_eq, add_x, add_y, add_z, smul_x, smul_y, smul_z,
          sub_x, sub_y, sub_z]
        ring
      rw [this]; field_simp
    have stop_sq : (p.arrivalVelocity x).dot (p.arrivalVelocity x) =
        along * along + outward * outward + 2 * (along / c) * (outward / r2) * (dot - r2 * r2) := by
      have : (p.arrivalVelocity x).dot (p.arrivalVelocity x) =
          (along / c) * (along / c) * (c * c) + (outward / r2) * (outward / r2) * (r2 * r2) +
            2 * (along / c) * (outward / r2) * (dot - r2 * r2) := by
        rw [nc, n2, hdot]
        simp only [Lambert.arrivalVelocity, dot_eq, smul_x, smul_y, smul_z, sub_x, sub_y, sub_z]
        ring
      rw [this]; field_simp
    simp only [energy, num_ofNat]
    rw [start_sq, stop_sq, ← hr1, ← hr2]
    have hsum : r1 * r2 + dot ≠ 0 := by linarith
    have speeds' : along * outward = c * p.mu / (r1 * r2 + dot) := by
      field_simp; linarith
    have gather : along * along + outward * outward +
          2 * (along / c) * (outward / r1) * (dot - r1 * r1) -
        (along * along + outward * outward +
          2 * (along / c) * (outward / r2) * (dot - r2 * r2)) =
        2 * (along * outward) / c * ((r2 - r1) * (r1 * r2 + dot) / (r1 * r2)) := by
      field_simp; ring
    rw [speeds'] at gather
    have total : 2 * (c * p.mu / (r1 * r2 + dot)) / c *
        ((r2 - r1) * (r1 * r2 + dot) / (r1 * r2)) = 2 * (p.mu / r1 - p.mu / r2) := by
      field_simp
    rw [total] at gather
    push_cast
    linarith
  · apply vec_ext <;>
      simp only [Lambert.departureVelocity, Lambert.arrivalVelocity, V3.cross, add_x, add_y, add_z,
        smul_x, smul_y, smul_z, sub_x, sub_y, sub_z] <;> ring

end OrbitModel
