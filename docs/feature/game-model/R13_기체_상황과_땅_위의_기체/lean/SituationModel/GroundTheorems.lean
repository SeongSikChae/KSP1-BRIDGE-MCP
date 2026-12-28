module

public import SituationModel.Ground

/-! 천체와 함께 도는 기체의 위치와 속도에 관한 정리. -/

public section

namespace SituationModel

open OrbitModel

private theorem vector_ext {a b : V3 ℝ} (hx : a.x = b.x) (hy : a.y = b.y) (hz : a.z = b.z) :
    a = b := by
  cases a; cases b; simp_all

/-- 천체와 함께 도는 좌표계에서 본 위치는 그대로이고 속도는 0이다. -/
theorem groundedState_inRotatingFrame (spin : Spin ℝ) (radius : ℝ) (p : Place ℝ) (t : ℝ) :
    (groundedState spin radius p t).inRotatingFrame spin.rate t =
      ⟨turnBy spin.initialAngle (p.fixedPosition radius), ⟨0, 0, 0⟩⟩ := by
  set q := p.fixedPosition radius
  have hr : rotateInto spin.rate t (turnBy (spin.angle t) q) = turnBy spin.initialAngle q := by
    have hs := Real.sin_sq_add_cos_sq (spin.rate * t)
    apply vector_ext
    · change Real.cos (spin.rate * t) *
          (Real.cos (spin.initialAngle + spin.rate * t) * q.x -
            Real.sin (spin.initialAngle + spin.rate * t) * q.y) +
          Real.sin (spin.rate * t) *
            (Real.sin (spin.initialAngle + spin.rate * t) * q.x +
              Real.cos (spin.initialAngle + spin.rate * t) * q.y) =
        Real.cos spin.initialAngle * q.x - Real.sin spin.initialAngle * q.y
      rw [Real.cos_add, Real.sin_add]
      linear_combination
        (Real.cos spin.initialAngle * q.x - Real.sin spin.initialAngle * q.y) * hs
    · change Real.cos (spin.rate * t) *
          (Real.sin (spin.initialAngle + spin.rate * t) * q.x +
            Real.cos (spin.initialAngle + spin.rate * t) * q.y) -
          Real.sin (spin.rate * t) *
            (Real.cos (spin.initialAngle + spin.rate * t) * q.x -
              Real.sin (spin.initialAngle + spin.rate * t) * q.y) =
        Real.sin spin.initialAngle * q.x + Real.cos spin.initialAngle * q.y
      rw [Real.cos_add, Real.sin_add]
      linear_combination
        (Real.sin spin.initialAngle * q.x + Real.cos spin.initialAngle * q.y) * hs
    · rfl
  have hv : ∀ r : V3 ℝ, rotateInto spin.rate t (spin.axis.cross r) -
      V3.cross ⟨Num.ofNat 0, Num.ofNat 0, spin.rate⟩ (rotateInto spin.rate t r) = ⟨0, 0, 0⟩ := by
    intro r
    apply vector_ext
    · change Real.cos (spin.rate * t) * (((0 : ℕ) : ℝ) * r.z - spin.rate * r.y) +
          Real.sin (spin.rate * t) * (spin.rate * r.x - ((0 : ℕ) : ℝ) * r.z) -
          (((0 : ℕ) : ℝ) * r.z - spin.rate *
            (Real.cos (spin.rate * t) * r.y - Real.sin (spin.rate * t) * r.x)) = 0
      push_cast; ring
    · change Real.cos (spin.rate * t) * (spin.rate * r.x - ((0 : ℕ) : ℝ) * r.z) -
          Real.sin (spin.rate * t) * (((0 : ℕ) : ℝ) * r.z - spin.rate * r.y) -
          (spin.rate * (Real.cos (spin.rate * t) * r.x + Real.sin (spin.rate * t) * r.y) -
            ((0 : ℕ) : ℝ) * r.z) = 0
      push_cast; ring
    · change ((0 : ℕ) : ℝ) * r.y - ((0 : ℕ) : ℝ) * r.x -
          (((0 : ℕ) : ℝ) * (Real.cos (spin.rate * t) * r.y - Real.sin (spin.rate * t) * r.x) -
            ((0 : ℕ) : ℝ) * (Real.cos (spin.rate * t) * r.x + Real.sin (spin.rate * t) * r.y)) = 0
      push_cast; ring
  change State.mk (rotateInto spin.rate t (turnBy (spin.angle t) q))
    (rotateInto spin.rate t (spin.axis.cross (turnBy (spin.angle t) q)) -
      V3.cross ⟨Num.ofNat 0, Num.ofNat 0, spin.rate⟩
        (rotateInto spin.rate t (turnBy (spin.angle t) q))) = _
  rw [hv, hr]

/-- 관성 속도는 위치의 시간 미분이다. -/
theorem groundedState_hasDeriv (spin : Spin ℝ) (radius : ℝ) (p : Place ℝ) (t : ℝ) :
    V3.HasDeriv (fun u => (groundedState spin radius p u).r) (groundedState spin radius p t).v
      t := by
  set q := p.fixedPosition radius
  have ha : HasDerivAt (fun u => spin.initialAngle + spin.rate * u) spin.rate t := by
    simpa using ((hasDerivAt_id t).const_mul spin.rate).const_add spin.initialAngle
  have hc := ha.cos
  have hs := ha.sin
  refine ⟨?_, ?_, ?_⟩
  · have h := (hc.mul_const q.x).sub (hs.mul_const q.y)
    refine h.congr_deriv ?_
    change _ = ((0 : ℕ) : ℝ) * q.z - spin.rate *
      (Real.sin (spin.initialAngle + spin.rate * t) * q.x +
        Real.cos (spin.initialAngle + spin.rate * t) * q.y)
    push_cast; ring
  · have h := (hs.mul_const q.x).add (hc.mul_const q.y)
    refine h.congr_deriv ?_
    change _ = spin.rate *
      (Real.cos (spin.initialAngle + spin.rate * t) * q.x -
        Real.sin (spin.initialAngle + spin.rate * t) * q.y) - ((0 : ℕ) : ℝ) * q.z
    push_cast; ring
  · refine (hasDerivAt_const t q.z).congr_deriv ?_
    change (0 : ℝ) = ((0 : ℕ) : ℝ) * _ - ((0 : ℕ) : ℝ) * _
    push_cast; ring

/-- 관성 속력은 각속도, 천체 중심까지의 거리, 위도의 코사인을 곱한 것의 크기다. -/
theorem groundedState_speed (spin : Spin ℝ) (radius : ℝ) (p : Place ℝ) (t : ℝ) :
    (groundedState spin radius p t).v.norm =
      |spin.rate * (radius + p.altitude) * Real.cos (p.latitude * Real.pi / 180)| := by
  have h1 := Real.sin_sq_add_cos_sq (spin.initialAngle + spin.rate * t)
  have h2 := Real.sin_sq_add_cos_sq (p.longitude * Real.pi / ((180 : ℕ) : ℝ))
  set c := Real.cos (spin.initialAngle + spin.rate * t)
  set s := Real.sin (spin.initialAngle + spin.rate * t)
  set cl := Real.cos (p.longitude * Real.pi / ((180 : ℕ) : ℝ))
  set sl := Real.sin (p.longitude * Real.pi / ((180 : ℕ) : ℝ))
  set ch := Real.cos (p.latitude * Real.pi / ((180 : ℕ) : ℝ)) with hch
  set sh := Real.sin (p.latitude * Real.pi / ((180 : ℕ) : ℝ))
  set d := radius + p.altitude
  have hch' : Real.cos (p.latitude * Real.pi / 180) = ch := by rw [hch]; norm_num
  rw [hch', ← Real.sqrt_sq_eq_abs]
  change Real.sqrt
    ((((0 : ℕ) : ℝ) * (d * sh) - spin.rate * (s * (d * (ch * cl)) + c * (d * (ch * sl)))) *
        (((0 : ℕ) : ℝ) * (d * sh) - spin.rate * (s * (d * (ch * cl)) + c * (d * (ch * sl)))) +
      (spin.rate * (c * (d * (ch * cl)) - s * (d * (ch * sl))) - ((0 : ℕ) : ℝ) * (d * sh)) *
        (spin.rate * (c * (d * (ch * cl)) - s * (d * (ch * sl))) - ((0 : ℕ) : ℝ) * (d * sh)) +
      (((0 : ℕ) : ℝ) * (s * (d * (ch * cl)) + c * (d * (ch * sl))) -
          ((0 : ℕ) : ℝ) * (c * (d * (ch * cl)) - s * (d * (ch * sl)))) *
        (((0 : ℕ) : ℝ) * (s * (d * (ch * cl)) + c * (d * (ch * sl))) -
          ((0 : ℕ) : ℝ) * (c * (d * (ch * cl)) - s * (d * (ch * sl))))) = _
  congr 1
  push_cast
  linear_combination (spin.rate ^ 2 * d ^ 2 * ch ^ 2) * (cl ^ 2 + sl ^ 2) * h1 +
    (spin.rate ^ 2 * d ^ 2 * ch ^ 2) * h2

/-- 자전 한 주기가 지나면 같은 위치와 속도로 돌아온다. -/
theorem groundedState_add_period {period : ℝ} (h : period ≠ 0) (initial radius : ℝ) (p : Place ℝ)
    (t : ℝ) :
    groundedState (Spin.ofPeriod period initial) radius p (t + period) =
      groundedState (Spin.ofPeriod period initial) radius p t := by
  have ha : (Spin.ofPeriod period initial).angle (t + period) =
      (Spin.ofPeriod period initial).angle t + 2 * Real.pi := by
    change radians initial + ((2 : ℕ) : ℝ) * Real.pi / period * (t + period) =
      radians initial + ((2 : ℕ) : ℝ) * Real.pi / period * t + 2 * Real.pi
    push_cast
    field_simp
    ring
  have hr : ∀ q : V3 ℝ, turnBy ((Spin.ofPeriod period initial).angle t + 2 * Real.pi) q =
      turnBy ((Spin.ofPeriod period initial).angle t) q := by
    intro q
    simp only [turnBy, Num.cos, Num.sin, Real.cos_add_two_pi, Real.sin_add_two_pi]
  simp only [groundedState, ha, hr]

end SituationModel
