module

public import AttitudeModel.Real
public import AttitudeModel.Stability
public import AttitudeModel.Estimate
public import AttitudeModel.Hold
public import AttitudeModel.Guidance

/-! 다른 증명이 가져다 쓰는 정리. 요구사항 ID 이름의 정리는 `AttitudeRequirements`에 있다. -/

@[expose] public section

namespace AttitudeModel

open OrbitModel AeroModel PropulsionModel Filter Topology

/-! ## `ℝ`에서 본 연산 -/

private theorem num_zero : @OfNat.ofNat ℝ 0 (wholeLiteral 0) = (0 : ℝ) := Nat.cast_zero
private theorem num_one : @OfNat.ofNat ℝ 1 (wholeLiteral 1) = (1 : ℝ) := Nat.cast_one
private theorem lt_iff (a b : ℝ) : OrderedNum.lt a b = true ↔ a < b := by simp [OrderedNum.lt]
private theorem greatest_eq (a b : ℝ) : greatest a b = max a b := by
  unfold greatest
  simp only [lt_iff]
  split_ifs with h
  · exact (max_eq_right h.le).symm
  · exact (max_eq_left (not_lt.1 h)).symm
private theorem least_eq (a b : ℝ) : least a b = min a b := by
  unfold least
  simp only [lt_iff]
  split_ifs with h
  · exact (min_eq_right h.le).symm
  · exact (min_eq_left (not_lt.1 h)).symm
private theorem clampUnit_eq (x : ℝ) : clampUnit x = max 0 (min 1 x) := by
  unfold clampUnit; rw [greatest_eq, least_eq, num_zero, num_one]
private theorem clampUnit_self {x : ℝ} (h0 : 0 ≤ x) (h1 : x ≤ 1) : clampUnit x = x := by
  rw [clampUnit_eq, min_eq_right h1, max_eq_right h0]
private theorem clampTo_self {bound x : ℝ} (h : |x| ≤ bound) : clampTo bound x = x := by
  unfold clampTo
  rw [greatest_eq, least_eq, min_eq_right (abs_le.1 h).2, max_eq_right (abs_le.1 h).1]
private theorem abs_eq (x : ℝ) : (Num.abs x : ℝ) = |x| := rfl
private theorem signOf_eq (x : ℝ) : signOf x = if x < 0 then -1 else 1 := by
  unfold signOf
  simp only [lt_iff, num_zero, num_one]

private theorem v3_add (a b : V3 ℝ) : a + b = ⟨a.x + b.x, a.y + b.y, a.z + b.z⟩ := rfl
private theorem v3_sub (a b : V3 ℝ) : a - b = ⟨a.x - b.x, a.y - b.y, a.z - b.z⟩ := rfl
private theorem v3_smul (c : ℝ) (a : V3 ℝ) : c • a = ⟨c * a.x, c * a.y, c * a.z⟩ := rfl
private theorem v3_cross (a b : V3 ℝ) :
    a.cross b = ⟨a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x⟩ := rfl
private theorem v3_dot (a b : V3 ℝ) : a.dot b = a.x * b.x + a.y * b.y + a.z * b.z := rfl
private theorem v3_zero : (zeroVector : V3 ℝ) = ⟨0, 0, 0⟩ := by simp [zeroVector, num_zero]

/-! ## 회전력 -/

/-- `direction`에 나란하고 크기가 `size`인 힘. -/
structure ParallelLoad where
  place : V3 ℝ
  size : ℝ

noncomputable def ParallelLoad.push (direction : V3 ℝ) (l : ParallelLoad) : Push ℝ :=
  ⟨l.place, l.size • direction⟩

noncomputable def loadSize (loads : List ParallelLoad) : ℝ := total (loads.map (·.size))

/-- 힘의 크기로 가중 평균한 자리. -/
noncomputable def loadCenter (loads : List ParallelLoad) : V3 ℝ :=
  (1 / loadSize loads) • sumVectors (loads.map fun l => l.size • l.place)

/-- 나란한 힘들의 회전력은 그 중심에 합력 하나가 걸린 것과 같다. -/
theorem parallel_torque (center direction : V3 ℝ) (loads : List ParallelLoad)
    (h : loadSize loads ≠ 0) :
    torqueAbout center (loads.map (ParallelLoad.push direction)) =
      torqueAbout center [⟨loadCenter loads, loadSize loads • direction⟩] := by
  have total_eq : ∀ xs : List ℝ, total xs = xs.sum := fun xs => by
    induction xs with
    | nil => exact num_zero
    | cons x xs ih => rw [List.sum_cons, ← ih]; rfl
  have key : ∀ ls : List ParallelLoad,
      torqueAbout center (ls.map (ParallelLoad.push direction)) =
        (sumVectors (ls.map fun l => l.size • l.place) - loadSize ls • center).cross direction := by
    intro ls
    induction ls with
    | nil => simp [torqueAbout, sumVectors, loadSize, total_eq, v3_zero, v3_sub, v3_smul, v3_cross]
    | cons l ls ih =>
      simp only [torqueAbout, sumVectors, loadSize, total_eq, ParallelLoad.push, List.map_cons,
        List.foldr_cons, List.sum_cons] at ih ⊢
      rw [ih]
      simp only [v3_add, v3_sub, v3_smul, v3_cross, V3.mk.injEq]
      refine ⟨by ring, by ring, by ring⟩
  rw [key]
  simp only [torqueAbout, sumVectors, loadCenter, List.map_cons, List.map_nil, List.foldr_cons,
    List.foldr_nil, v3_add, v3_zero, v3_sub, v3_smul, v3_cross, V3.mk.injEq]
  refine ⟨?_, ?_, ?_⟩ <;> field_simp <;> ring

/-- 지레 거리는 노즐이 힘 1로 밀 때 질량 중심 둘레로 내는 회전력의 크기다. -/
theorem lever_eq_torque (center offset direction : V3 ℝ) (hd : direction.norm = 1)
    (hr : offset.norm ≠ 0) :
    leverDistance offset direction =
      (torqueAbout center [⟨center + offset, (-1 : ℝ) • direction⟩]).norm := by
  have norm_eq : ∀ v : V3 ℝ, v.norm = √(v.dot v) := fun _ => rfl
  have hr' : 0 < offset.dot offset := by
    rw [norm_eq] at hr
    exact Real.sqrt_ne_zero'.1 hr
  have hd' : direction.dot direction = 1 := by
    rw [norm_eq] at hd
    exact (Real.sqrt_eq_one).1 hd
  show √(@OfNat.ofNat ℝ 1 (wholeLiteral 1) - _) * _ = _
  rw [num_one, norm_eq, norm_eq, ← Real.sqrt_mul' _ hr'.le]
  congr 1
  rw [div_mul_div_comm, Real.mul_self_sqrt hr'.le]
  field_simp
  simp only [torqueAbout, sumVectors, List.map_cons, List.map_nil, List.foldr_cons,
    List.foldr_nil, v3_add, v3_zero, v3_sub, v3_smul, v3_dot, v3_cross] at *
  linear_combination -(offset.x ^ 2 + offset.y ^ 2 + offset.z ^ 2) * hd'

/-! ## 따라가는 장치 -/

private theorem blend_gap {share : ℝ} (h0 : 0 ≤ share) (h1 : share ≤ 1) (now goal : ℝ) :
    blend now goal share - goal = (1 - share) * (now - goal) := by
  unfold blend; rw [clampUnit_self h0 h1]; ring

/-- 켜진 휠이 따라가던 회전력과 목표의 차이는 `n`프레임 뒤에 처음의 (1 − 따라가는 비율 × 프레임의 길이)ⁿ배다. -/
theorem wheel_gap (w : Wheel ℝ) (i : WheelInput ℝ) (start : V3 ℝ) (hon : i.isOn = true)
    (hsas : i.mode = .sasOnly → i.isSasOn = true) (h0 : 0 ≤ w.responseSpeed * i.dt)
    (h1 : w.responseSpeed * i.dt ≤ 1) (n : ℕ) :
    (fun held => (w.frame i held).held)^[n] start - w.target i =
      (1 - w.responseSpeed * i.dt) ^ n • (start - w.target i) := by
  have hoff : (!i.isOn || (i.mode == .sasOnly && !i.isSasOn)) = false := by
    rw [hon]
    by_cases hm : i.mode = .sasOnly
    · simp [hsas hm]
    · simp [hm]
  induction n with
  | zero => simp [v3_smul]
  | succ n ih =>
    rw [Function.iterate_succ_apply', pow_succ']
    generalize (fun held => (w.frame i held).held)^[n] start = held at ih ⊢
    simp only [Wheel.frame, hoff, Bool.false_eq_true, ite_false]
    simp only [v3_sub, v3_smul, V3.mk.injEq, onAxes₂] at ih ⊢
    obtain ⟨x, y, z⟩ := ih
    refine ⟨?_, ?_, ?_⟩ <;> rw [blend_gap h0 h1, mul_assoc]
    · rw [x]
    · rw [y]
    · rw [z]

/-- 천천히 따라가는 짐벌이 따라간 값과 목표의 차이는 `n`프레임 뒤에 처음의 (1 − 따라가는 비율 × 프레임의 길이)ⁿ배다. -/
theorem gimbal_gap (g : Gimbal ℝ) (i : GimbalInput ℝ) (start : GimbalState ℝ) (speed : ℝ)
    (hg : g.responseSpeed = some speed) (hon : i.isActive = true)
    (hfree : i.settings.isLocked = false) (h0 : 0 ≤ speed * i.dt) (h1 : speed * i.dt ≤ 1) (n : ℕ) :
    let left := ((g.next i)^[n] start).held
    left.x - (g.target i).x = (1 - speed * i.dt) ^ n * (start.held.x - (g.target i).x) ∧
      left.y - (g.target i).y = (1 - speed * i.dt) ^ n * (start.held.y - (g.target i).y) ∧
      (0 < n → ((g.next i)^[n] start).tilt = left) := by
  intro left
  induction n with
  | zero => simp [left]
  | succ n ih =>
    simp only [left] at ih ⊢
    rw [Function.iterate_succ_apply', pow_succ']
    generalize (g.next i)^[n] start = s at ih ⊢
    simp only [Gimbal.next, hon, hfree, hg, Bool.not_true, Bool.false_eq_true, ite_false]
    refine ⟨?_, ?_, fun _ => trivial⟩ <;> rw [blend_gap h0 h1, mul_assoc]
    · rw [ih.1]
    · rw [ih.2.1]

private theorem moveToward_gap {step : ℝ} (hs : 0 ≤ step) (now goal : ℝ) :
    ∃ left, 0 ≤ left ∧ left ≤ 1 ∧ moveToward now goal step - goal = left * (now - goal) ∧
      |moveToward now goal step - goal| = max 0 (|now - goal| - step) := by
  unfold moveToward
  simp only [lt_iff, abs_eq, signOf_eq]
  rw [abs_sub_comm goal now]
  split_ifs with h hn
  · have hp : 0 < now - goal := by linarith
    rw [abs_of_pos hp] at h ⊢
    refine ⟨1 - step / (now - goal), ?_, ?_, by field_simp; ring, ?_⟩
    · rw [sub_nonneg, div_le_one hp]; exact h.le
    · linarith [div_nonneg hs hp.le]
    · rw [max_eq_right (by linarith), abs_of_nonneg (by linarith)]; ring
  · have hp : now - goal < 0 := by
      rcases lt_or_eq_of_le (not_lt.1 hn) with h2 | h2
      · linarith
      · rw [show now - goal = 0 by linarith, abs_zero] at h; linarith
    rw [abs_of_neg hp] at h ⊢
    refine ⟨1 - step / (-(now - goal)), ?_, ?_, by rw [div_neg]; field_simp [hp.ne]; ring, ?_⟩
    · rw [sub_nonneg, div_le_one (by linarith)]; exact h.le
    · linarith [div_nonneg hs (show 0 ≤ -(now - goal) by linarith)]
    · rw [max_eq_right (by linarith), abs_of_nonpos (by linarith)]; ring
  · exact ⟨0, le_rfl, zero_le_one, by ring, by rw [sub_self, abs_zero, max_eq_left]; linarith⟩

/-- 조종면의 편향각은 목표를 넘어가지 않고, 목표와의 차이는 프레임마다 (움직이는 속도 × 프레임의 길이)씩 줄어 0이
된다. -/
theorem surface_gap (f : SteeredSurface ℝ) (goal dt start : ℝ) (h : 0 ≤ f.speed * dt) (n : ℕ) :
    (∃ left, 0 ≤ left ∧ left ≤ 1 ∧ (f.next goal dt)^[n] start - goal = left * (start - goal)) ∧
      |(f.next goal dt)^[n] start - goal| = max 0 (|start - goal| - n * (f.speed * dt)) := by
  induction n with
  | zero => exact ⟨⟨1, zero_le_one, le_rfl, by simp⟩, by simp⟩
  | succ n ih =>
    rw [Function.iterate_succ_apply']
    obtain ⟨⟨a, a0, a1, ha⟩, hb⟩ := ih
    obtain ⟨b, b0, b1, hc, hd⟩ := moveToward_gap h ((f.next goal dt)^[n] start) goal
    refine ⟨⟨b * a, mul_nonneg b0 a0, by nlinarith, ?_⟩, ?_⟩
    · rw [SteeredSurface.next, hc, ha, mul_assoc]
    · rw [SteeredSurface.next, hd, hb]
      push_cast
      rcases le_total 0 (|start - goal| - n * (f.speed * dt)) with h2 | h2
      · rw [max_eq_right h2]; ring_nf
      · rw [max_eq_left h2, max_eq_left (by linarith), max_eq_left (by linarith)]

/-! ## 한 축을 붙잡는 SAS -/

/-- 모든 값의 크기가 `size` 이하다. -/
def AxisState.IsWithin (s : AxisState ℝ) (size : ℝ) : Prop :=
  |s.held| ≤ size ∧ |s.rate| ≤ size ∧ |s.angle| ≤ size ∧ |s.lastError| ≤ size

/-- 흔들리지 않는다: 충분히 작은 흔들림은 얼마든지 작은 채로 남고, 오차는 0으로 다가간다. -/
def AxisHold.Settles (h : AxisHold ℝ) : Prop :=
  ∀ e > 0, ∃ d > 0, ∀ s : AxisState ℝ, s.IsWithin d →
    (∀ n, (h.next^[n] s).IsWithin e) ∧ Tendsto (fun n => (h.next^[n] s).angle) atTop (𝓝 0)

/-- 이득과 장치가 입력을 오차를 줄이는 쪽으로 낸다. -/
structure AxisHold.IsWorking (h : AxisHold ℝ) : Prop where
  proportional : 0 < h.gains.proportional
  derivative : 0 ≤ h.gains.derivative
  bound : 0 < h.gains.bound
  tuning : 0 < h.tuning
  widening : 0 < h.widening
  authority : 0 < h.authority
  responseSpeed : 0 < h.responseSpeed
  dt : 0 < h.dt

/-- 장치가 한 프레임에 입력을 따라가는 비율. -/
noncomputable def AxisHold.share (h : AxisHold ℝ) : ℝ := min 1 (h.responseSpeed * h.dt)

/-- 오차 1 rad가 주는 각가속도(1/s²). -/
noncomputable def AxisHold.stiffness (h : AxisHold ℝ) : ℝ :=
  h.authority * h.tuning * h.gains.proportional / h.gains.bound

/-- 각속도 1 rad/s가 주는 각가속도(1/s). -/
noncomputable def AxisHold.damping (h : AxisHold ℝ) : ℝ :=
  h.authority * h.tuning * h.gains.derivative / h.gains.bound

/-- 상태의 값 넷. 차례는 `held`, `rate`, `angle`, `lastError`다. -/
abbrev AxisValues : Type := ℝ × ℝ × ℝ × ℝ

private def values (s : AxisState ℝ) : AxisValues := (s.held, s.rate, s.angle, s.lastError)
private def stateOf (v : AxisValues) : AxisState ℝ := ⟨v.1, v.2.1, v.2.2.1, v.2.2.2⟩

private theorem isWithin_iff (s : AxisState ℝ) (size : ℝ) : s.IsWithin size ↔ ‖values s‖ ≤ size := by
  simp only [values, Prod.norm_def, sup_le_iff, Real.norm_eq_abs, AxisState.IsWithin]

/-- 자르지 않은 SAS의 입력. -/
private noncomputable def AxisHold.rawInput (h : AxisHold ℝ) (v : AxisValues) : ℝ :=
  h.tuning / h.gains.bound *
    (h.gains.proportional * v.2.2.1 + h.gains.derivative * ((v.2.2.1 - v.2.2.2) / h.dt))

private noncomputable def AxisHold.rawNext (h : AxisHold ℝ) (v : AxisValues) : AxisValues :=
  let held := (1 - h.share) * v.1 + h.share * h.rawInput v
  let rate := v.2.1 - h.authority * (if h.isDelayed then v.1 else held) * h.dt
  (held, rate, v.2.2.1 + rate * h.dt, v.2.2.1)

private noncomputable def AxisHold.linear (h : AxisHold ℝ) : AxisValues →L[ℝ] AxisValues :=
  LinearMap.toContinuousLinearMap
    { toFun := h.rawNext
      map_add' := fun a b => by
        simp only [AxisHold.rawNext, AxisHold.rawInput, Prod.fst_add, Prod.snd_add, Prod.mk_add_mk,
          Prod.mk.injEq]
        cases h.isDelayed <;> simp only [Bool.false_eq_true, ite_false, ite_true] <;>
          refine ⟨by ring, by ring, by ring, trivial⟩
      map_smul' := fun c a => by
        simp only [AxisHold.rawNext, AxisHold.rawInput, Prod.smul_fst, Prod.smul_snd,
          Prod.smul_mk, Prod.mk.injEq, smul_eq_mul, RingHom.id_apply]
        cases h.isDelayed <;> simp only [Bool.false_eq_true, ite_false, ite_true] <;>
          refine ⟨by ring, by ring, by ring, trivial⟩ }

private theorem linear_apply (h : AxisHold ℝ) (v : AxisValues) : h.linear v = h.rawNext v := rfl

private theorem share_pos {h : AxisHold ℝ} (w : h.IsWorking) : 0 < h.share :=
  lt_min one_pos (mul_pos w.responseSpeed w.dt)
private theorem share_le_one (h : AxisHold ℝ) : h.share ≤ 1 := min_le_left _ _

private theorem blend_share {h : AxisHold ℝ} (w : h.IsWorking) (now goal : ℝ) :
    blend now goal (h.responseSpeed * h.dt) = (1 - h.share) * now + h.share * goal := by
  unfold blend AxisHold.share
  rw [clampUnit_eq, max_eq_right (le_min zero_le_one (mul_pos w.responseSpeed w.dt).le)]
  ring

/-- 상태가 작으면 입력을 자르지 않는다. -/
private theorem next_near_zero {h : AxisHold ℝ} (w : h.IsWorking) :
    ∃ radius > 0, ∀ v : AxisValues, ‖v‖ ≤ radius → values (h.next (stateOf v)) = h.linear v := by
  have hb := w.bound
  have hd := w.dt
  have hc : 0 ≤ h.tuning / h.gains.bound *
      (h.gains.proportional + h.gains.derivative * (2 / h.dt)) := by
    have := w.tuning; have := w.proportional; have := w.derivative; positivity
  set c := h.tuning / h.gains.bound *
    (h.gains.proportional + h.gains.derivative * (2 / h.dt)) with hcd
  have hm : 0 < min 1 h.widening := lt_min one_pos w.widening
  refine ⟨min 1 h.widening / (c + 1), by positivity, fun v hv => ?_⟩
  have raw_le : |h.rawInput v| ≤ min 1 h.widening := by
    rw [le_div_iff₀ (by positivity)] at hv
    have h3 : |v.2.2.1| ≤ ‖v‖ := (norm_fst_le v.2.2).trans ((norm_snd_le v.2).trans (norm_snd_le v))
    have h4 : |v.2.2.2| ≤ ‖v‖ := (norm_snd_le v.2.2).trans ((norm_snd_le v.2).trans (norm_snd_le v))
    have h5 : |(v.2.2.1 - v.2.2.2) / h.dt| ≤ 2 / h.dt * ‖v‖ := by
      rw [abs_div, abs_of_pos hd, div_mul_eq_mul_div]
      exact div_le_div_of_nonneg_right ((abs_sub _ _).trans (by linarith)) hd.le
    have h6 : |h.gains.proportional * v.2.2.1 + h.gains.derivative * ((v.2.2.1 - v.2.2.2) / h.dt)| ≤
        h.gains.proportional * ‖v‖ + h.gains.derivative * (2 / h.dt * ‖v‖) := by
      refine (abs_add_le _ _).trans (add_le_add ?_ ?_)
      · rw [abs_mul, abs_of_pos w.proportional]
        exact mul_le_mul_of_nonneg_left h3 w.proportional.le
      · rw [abs_mul, abs_of_nonneg w.derivative]
        exact mul_le_mul_of_nonneg_left h5 w.derivative
    have hq : 0 < h.tuning / h.gains.bound := div_pos w.tuning hb
    have h7 : |h.rawInput v| ≤ c * ‖v‖ := by
      rw [AxisHold.rawInput, abs_mul, abs_of_pos hq, hcd]
      calc _ ≤ _ := mul_le_mul_of_nonneg_left h6 hq.le
        _ = _ := by ring
    nlinarith [norm_nonneg v]
  have input_eq : clampTo (@OfNat.ofNat ℝ 1 (wholeLiteral 1))
      (h.gains.response h.tuning h.widening h.dt v.2.2.2 v.2.2.1) = h.rawInput v := by
    have e : h.gains.proportional * h.tuning * v.2.2.1 +
        h.gains.derivative * h.tuning * ((v.2.2.1 - v.2.2.2) / h.dt) =
        h.gains.bound * h.rawInput v := by
      unfold AxisHold.rawInput; field_simp
    have inner : clampTo (h.gains.bound * h.widening) (h.gains.bound * h.rawInput v) =
        h.gains.bound * h.rawInput v := by
      refine clampTo_self ?_
      rw [abs_mul, abs_of_pos hb]
      exact mul_le_mul_of_nonneg_left (raw_le.trans (min_le_right _ _)) hb.le
    unfold AxisGains.response
    simp only [e]
    rw [inner, mul_div_cancel_left₀ _ hb.ne', num_one, clampTo_self]
    exact raw_le.trans (min_le_left _ _)
  rw [linear_apply]
  simp only [values, stateOf, AxisHold.next, AxisHold.rawNext, input_eq, blend_share w]

/-- 앞 프레임 오차와 각속도가 맞는 상태의 흔들림. -/
private noncomputable def AxisHold.swing (h : AxisHold ℝ) (v : AxisValues) : Swing :=
  ⟨-(h.authority * h.dt ^ 2 * v.1), v.2.1 * h.dt, v.2.2.1⟩

private def IsConsistent (dt : ℝ) (v : AxisValues) : Prop := v.2.2.1 - v.2.2.2 = v.2.1 * dt

private theorem linear_consistent (h : AxisHold ℝ) (v : AxisValues) :
    IsConsistent h.dt (h.linear v) := by
  simp only [linear_apply, IsConsistent, AxisHold.rawNext]; ring

private theorem swing_next {h : AxisHold ℝ} (w : h.IsWorking) {v : AxisValues}
    (hv : IsConsistent h.dt v) :
    h.swing (h.linear v) =
      Swing.next h.isDelayed h.share (h.stiffness * h.dt ^ 2) (h.damping * h.dt) (h.swing v) := by
  have hd := w.dt.ne'
  have hb := w.bound.ne'
  have e : h.rawInput v = h.tuning / h.gains.bound *
      (h.gains.proportional * v.2.2.1 + h.gains.derivative * v.2.1) := by
    unfold AxisHold.rawInput; rw [hv, mul_div_cancel_right₀ _ hd]
  simp only [linear_apply, AxisHold.swing, AxisHold.rawNext, Swing.next, e, AxisHold.stiffness,
    AxisHold.damping]
  cases h.isDelayed <;> simp only [Bool.false_eq_true, ite_false, ite_true, Swing.mk.injEq] <;>
    refine ⟨?_, ?_, ?_⟩ <;> field_simp <;> ring

private theorem linear_settles_iff {h : AxisHold ℝ} (w : h.IsWorking) :
    (∀ v, Tendsto (fun n => (h.linear^[n] v).2.2.1) atTop (𝓝 0)) ↔
      Swing.Settles h.isDelayed h.share (h.stiffness * h.dt ^ 2) (h.damping * h.dt) := by
  have follow : ∀ v, IsConsistent h.dt v → ∀ n, h.swing (h.linear^[n] v) =
      (Swing.next h.isDelayed h.share (h.stiffness * h.dt ^ 2) (h.damping * h.dt))^[n]
        (h.swing v) := by
    intro v hv n
    have hc : IsConsistent h.dt (h.linear^[n] v) := by
      cases n with
      | zero => exact hv
      | succ n => rw [Function.iterate_succ_apply']; exact linear_consistent h _
    induction n with
    | zero => rfl
    | succ n ih =>
      have hn : IsConsistent h.dt (h.linear^[n] v) := by
        cases n with
        | zero => exact hv
        | succ n => rw [Function.iterate_succ_apply']; exact linear_consistent h _
      rw [Function.iterate_succ_apply', Function.iterate_succ_apply', swing_next w hn, ih hn]
  constructor
  · intro hs s
    have hd := w.dt.ne'
    have ha := w.authority.ne'
    let v : AxisValues :=
      (-(s.push / (h.authority * h.dt ^ 2)), s.rate / h.dt, s.angle, s.angle - s.rate)
    have hv : IsConsistent h.dt v := by simp only [IsConsistent, v]; field_simp; ring
    have e : h.swing v = s := by
      cases s
      simp only [AxisHold.swing, v, Swing.mk.injEq]
      refine ⟨by field_simp, by field_simp, trivial⟩
    refine (hs v).congr fun n => ?_
    rw [← e, ← follow v hv n]
    rfl
  · intro hs v
    rw [← tendsto_add_atTop_iff_nat 1]
    refine (hs (h.swing (h.linear v))).congr fun n => ?_
    rw [← follow _ (linear_consistent h v) n, Function.iterate_succ_apply]
    rfl

private theorem linear_all {h : AxisHold ℝ} (w : h.IsWorking)
    (hs : ∀ v, Tendsto (fun n => (h.linear^[n] v).2.2.1) atTop (𝓝 0)) (v : AxisValues) :
    Tendsto (fun n => h.linear^[n] v) atTop (𝓝 0) := by
  have hd := w.dt.ne'
  have ha := w.authority.ne'
  have step : ∀ n, h.linear^[n + 1] v = h.rawNext (h.linear^[n] v) := fun n => by
    rw [Function.iterate_succ_apply', linear_apply]
  have angle := hs v
  have last : Tendsto (fun n => (h.linear^[n] v).2.2.2) atTop (𝓝 0) := by
    rw [← tendsto_add_atTop_iff_nat 1]
    exact angle.congr fun n => by rw [step]; rfl
  have rate : Tendsto (fun n => (h.linear^[n] v).2.1) atTop (𝓝 0) := by
    rw [← tendsto_add_atTop_iff_nat 1]
    have := (((tendsto_add_atTop_iff_nat 1).2 angle).sub angle).div_const h.dt
    rw [sub_zero, zero_div] at this
    refine this.congr fun n => ?_
    rw [step]; simp only [AxisHold.rawNext]; field_simp; ring
  have held : Tendsto (fun n => (h.linear^[n] v).1) atTop (𝓝 0) := by
    have := ((rate.sub ((tendsto_add_atTop_iff_nat 1).2 rate)).div_const (h.authority * h.dt))
    rw [sub_zero, zero_div] at this
    cases hl : h.isDelayed with
    | true =>
      refine this.congr fun n => ?_
      rw [step]; simp only [AxisHold.rawNext, hl, ite_true]; field_simp; ring
    | false =>
      rw [← tendsto_add_atTop_iff_nat 1]
      refine this.congr fun n => ?_
      rw [step]; simp only [AxisHold.rawNext, hl, Bool.false_eq_true, ite_false]; field_simp; ring
  exact held.prodMk_nhds (rate.prodMk_nhds (angle.prodMk_nhds last))

private theorem settles_iff_swing {h : AxisHold ℝ} (w : h.IsWorking) :
    h.Settles ↔ Swing.Settles h.isDelayed h.share (h.stiffness * h.dt ^ 2) (h.damping * h.dt) := by
  obtain ⟨radius, hr, hn⟩ := next_near_zero w
  let step : AxisValues → AxisValues := fun v => values (h.next (stateOf v))
  have hstep : ∀ s n, values (h.next^[n] s) = step^[n] (values s) := by
    intro s n
    induction n with
    | zero => rfl
    | succ n ih => rw [Function.iterate_succ_apply', Function.iterate_succ_apply', ← ih]; rfl
  let angle : AxisValues →L[ℝ] ℝ := (ContinuousLinearMap.fst ℝ ℝ ℝ).comp
    ((ContinuousLinearMap.snd ℝ ℝ (ℝ × ℝ)).comp (ContinuousLinearMap.snd ℝ ℝ (ℝ × ℝ × ℝ)))
  rw [← linear_settles_iff w]
  refine Iff.trans ?_ (settles_near_zero step h.linear angle hr hn (linear_all w))
  refine forall₂_congr fun e _ => exists_congr fun d => and_congr_right fun _ => ?_
  constructor
  · intro hs v hv
    obtain ⟨h1, h2⟩ := hs (stateOf v) ((isWithin_iff _ _).2 hv)
    have hv' : values (stateOf v) = v := rfl
    refine ⟨fun n => ?_, h2.congr fun n => ?_⟩
    · rw [← hv', ← hstep]; exact (isWithin_iff _ _).1 (h1 n)
    · rw [← hv', ← hstep]; rfl
  · intro hs s hsd
    obtain ⟨h1, h2⟩ := hs (values s) ((isWithin_iff _ _).1 hsd)
    refine ⟨fun n => ?_, h2.congr fun n => ?_⟩
    · rw [isWithin_iff, hstep]; exact h1 n
    · rw [← hstep]; rfl

/-- 회전력이 같은 프레임에 걸리는 장치(휠)로 한 축을 붙잡는 SAS가 흔들리지 않는 조건. -/
theorem settles_iff (h : AxisHold ℝ) (w : h.IsWorking) (hd : h.isDelayed = false) :
    h.Settles ↔ h.stiffness * h.dt < h.share * (h.stiffness * h.dt + h.damping) ∧
      h.share * h.dt * (h.stiffness * h.dt + 2 * h.damping) < 8 - 4 * h.share := by
  have hp : 0 < h.stiffness * h.dt ^ 2 := by
    have := w.authority; have := w.tuning; have := w.proportional; have := w.bound; have := w.dt
    unfold AxisHold.stiffness; positivity
  rw [settles_iff_swing w, hd, swing_settles_iff (share_pos w) (share_le_one h) hp]
  refine and_congr (Iff.trans ?_ (mul_lt_mul_iff_of_pos_right w.dt)) ?_ <;> ring_nf

/-- 회전력이 다음 프레임에 걸리는 장치(짐벌)로 한 축을 붙잡는 SAS가 흔들리지 않는 조건. -/
theorem settles_iff_of_delayed (h : AxisHold ℝ) (w : h.IsWorking) (hd : h.isDelayed = true) :
    h.Settles ↔ h.stiffness * h.dt < h.share * h.damping * (1 - h.damping * h.dt) := by
  have hp : 0 < h.stiffness * h.dt ^ 2 := by
    have := w.authority; have := w.tuning; have := w.proportional; have := w.bound; have := w.dt
    unfold AxisHold.stiffness; positivity
  have hq : 0 ≤ h.damping * h.dt := by
    have := w.authority; have := w.tuning; have := w.derivative; have := w.bound; have := w.dt
    unfold AxisHold.damping; positivity
  rw [settles_iff_swing w, hd, swing_settles_delayed_iff (share_pos w) (share_le_one h) hp hq]
  refine Iff.trans ?_ (mul_lt_mul_iff_of_pos_right w.dt)
  ring_nf

/-! ## SAS의 방향 -/

private theorem norm_eq (v : V3 ℝ) : v.norm = √(v.dot v) := rfl

private theorem leastLength_pos : (0 : ℝ) < leastLength := by
  change (0 : ℝ) < ((1 : ℕ) : ℝ) / ((10 ^ 5 : ℕ) : ℝ)
  positivity

/-- 궤도 기준에서 게임이 반경 바깥(`radialOut`)이라 부르는 방향은 늘 궤도 속도와 수직이고 천체 쪽이며, 반경 안쪽
(`radialIn`)은 그 반대다. 속도의 크기 × (위치 × 속도)의 크기가 `leastLength` 이하이면, 곧 기체가 멈춰 있거나 곧장
오르내리면 둘 다 0 벡터다. -/
theorem radial_direction (s : SasScene ℝ) : ∃ out : V3 ℝ,
    s.goal .orbit .radialOut = some (.direction out) ∧
      s.goal .orbit .radialIn = some (.direction ((-1 : ℝ) • out)) ∧
      out.dot s.orbitVelocity = 0 ∧
      (leastLength < s.orbitVelocity.norm * (s.position.cross s.orbitVelocity).norm →
        out.norm = 1 ∧ out.dot s.position < 0) ∧
      (s.orbitVelocity.norm * (s.position.cross s.orbitVelocity).norm ≤ leastLength →
        out = zeroVector) := by
  set r := s.position with hr
  set v := s.orbitVelocity with hv
  set aim := v.cross s.orbitNormal with ha
  have scaled : ∀ (c : ℝ) (a b : V3 ℝ), (c • a).dot b = c * a.dot b := fun c a b => by
    rw [v3_smul, v3_dot, v3_dot]; ring
  have nonneg : ∀ a : V3 ℝ, 0 ≤ a.dot a := fun a => by
    rw [v3_dot]; nlinarith [sq_nonneg a.x, sq_nonneg a.y, sq_nonneg a.z]
  have across : aim.dot v = 0 := by
    simp only [ha, SasScene.orbitNormal, swapAxes, v3_cross, v3_dot]; ring
  have inward : aim.dot r = -((r.cross v).dot (r.cross v)) := by
    simp only [ha, SasScene.orbitNormal, swapAxes, v3_cross, v3_dot, ← hr, ← hv]; ring
  have size : aim.norm = v.norm * (r.cross v).norm := by
    rw [norm_eq, norm_eq, norm_eq, ← Real.sqrt_mul (nonneg v)]
    congr 1
    simp only [ha, SasScene.orbitNormal, swapAxes, v3_cross, v3_dot, ← hr, ← hv]; ring
  have opposed : ((-1 : ℝ) • aim).norm = aim.norm := by
    rw [norm_eq, norm_eq]; congr 1; rw [v3_smul, v3_dot, v3_dot]; ring
  have minus : (-1 : ℝ) = @Neg.neg ℝ _ (@OfNat.ofNat ℝ 1 (wholeLiteral 1)) := by rw [num_one]
  refine ⟨gameUnit aim, rfl, ?_, ?_, fun long => ?_, fun short => ?_⟩
  · change some (SasGoal.direction (gameUnit (_ • aim))) = _
    rw [← minus]
    unfold gameUnit
    rw [opposed]
    congr 2
    split_ifs
    · simp only [v3_smul]; congr 1 <;> ring
    · simp [v3_smul, v3_zero]
  · unfold gameUnit
    split_ifs
    · rw [scaled, across, mul_zero]
    · simp [v3_dot, v3_zero]
  · rw [← size] at long
    have positive : 0 < aim.norm := leastLength_pos.trans long
    have square : aim.dot aim = aim.norm ^ 2 := by rw [norm_eq, Real.sq_sqrt (nonneg _)]
    unfold gameUnit
    rw [ite_eq_left ((lt_iff _ _).2 long), num_one]
    refine ⟨?_, ?_⟩
    · rw [norm_eq, show ((1 / aim.norm) • aim).dot ((1 / aim.norm) • aim) = 1 by
        rw [v3_dot] at square
        rw [v3_smul, v3_dot]
        field_simp
        linarith, Real.sqrt_one]
    · rw [scaled, inward]
      have apart : 0 < (r.cross v).norm := by
        rw [size] at positive
        exact pos_of_mul_pos_right positive (Real.sqrt_nonneg _)
      have := Real.sqrt_pos.1 apart
      have : 0 < 1 / aim.norm := by positivity
      nlinarith
  · rw [← size] at short
    unfold gameUnit
    rw [ite_eq_right (by rw [lt_iff]; exact not_lt.2 short)]

end AttitudeModel
