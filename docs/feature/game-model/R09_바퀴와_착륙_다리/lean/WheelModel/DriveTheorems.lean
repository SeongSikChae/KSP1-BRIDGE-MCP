module

public import WheelModel.StanceTheorems
public import WheelModel.TouchdownTheorems

/-! 최고 속도와 제동 거리의 정리. -/

@[expose] public section

namespace WheelModel

open OrbitModel AeroModel PropulsionModel

private theorem evaluateAfter_last (rest : List (Key ℝ)) : ∀ (a : Key ℝ) (x : ℝ),
    (∀ key ∈ rest, key.position ≤ x) →
    evaluateAfter a rest x = ((a :: rest).getLast (by simp)).value := by
  induction rest with
  | nil => intro a x _; rfl
  | cons b tail ih =>
    intro a x h
    have hb : OrderedNum.lt x b.position = false := by
      rw [lt_eq]; exact decide_eq_false (not_lt.2 (h b List.mem_cons_self))
    rw [evaluateAfter, hb, ite_eq_right (by simp), ih b x fun k hk => h k (List.mem_cons_of_mem _ hk)]
    simp

/-- 곡선의 모든 점을 지난 자리에서 곡선의 값은 마지막 점의 값이다. -/
theorem evaluate_past_end {curve : List (Key ℝ)} (hne : curve ≠ []) {x : ℝ}
    (h : ∀ key ∈ curve, key.position ≤ x) : evaluate curve x = (curve.getLast hne).value := by
  obtain ⟨a, rest, rfl⟩ := List.exists_cons_of_ne_nil hne
  have ha : OrderedNum.lt x a.position = false := by
    rw [lt_eq]; exact decide_eq_false (not_lt.2 (h a List.mem_cons_self))
  rw [evaluate, ha, ite_eq_right (by simp)]
  exact evaluateAfter_last rest a x fun k hk => h k (List.mem_cons_of_mem _ hk)

theorem roundHalfEven_zero : roundHalfEven 0 = 0 := by
  unfold roundHalfEven; simp

/-- 회전력 곡선이 0으로 끝나면, 바퀴 둘레의 속력이 곡선의 끝 이상일 때 어떤 입력에도 모터는 회전력을 내지 않는다. -/
theorem no_torque_at_top_speed {m : Motor ℝ} (hne : m.torqueCurve ≠ [])
    (hend : (m.torqueCurve.getLast hne).value = 0) (d : MotorDrive ℝ)
    (h : ∀ key ∈ m.torqueCurve, key.position ≤ |d.spin * d.radius|) : m.torque d = 0 := by
  have hz : m.maxTorque d = 0 := by
    unfold Motor.maxTorque roundTo
    rw [show Num.abs (d.spin * d.radius) = |d.spin * d.radius| from rfl, evaluate_past_end hne h,
      hend, zero_mul, round_eq, roundHalfEven_zero, zero_div]
  unfold Motor.torque; rw [hz, mul_zero]

/-- 제동만으로 멈출 때까지 가는 거리는 늘 상한으로 늦출 때의 거리 이상이다. -/
theorem stoppingDistance_le {wheels : List (BrakingWheel ℝ)} {mass duration : ℝ}
    {distance speed : ℝ → ℝ} (h : IsBraking (brakingLimit wheels mass) duration distance speed)
    (hT : 0 ≤ duration) (hl : 0 < brakingLimit wheels mass) (hstop : speed duration = 0) :
    stoppingDistance (brakingLimit wheels mass) (speed 0) ≤ distance duration := by
  unfold stoppingDistance
  rw [num_nat 2, Nat.cast_ofNat, ← pow_two]
  exact braking_distance h hT hl hstop

/-- 미끄러지지 않는 바퀴들이 늦추는 가속도는 제동의 상한을 넘지 않는다. -/
theorem rollingBraking_le {wheels : List (BrakingWheel ℝ)} {share mass : ℝ} (hm : 0 < mass)
    (hs : share ≤ 1) (ht : ∀ w ∈ wheels, 0 ≤ w.torque ∧ 0 < w.radius)
    (hgrip : ∀ w ∈ wheels, w.rollingForce share ≤ w.tire.peak.grip * w.load) :
    rollingBraking wheels share mass ≤ brakingLimit wheels mass := by
  unfold rollingBraking brakingLimit
  rw [total_eq, total_eq]
  refine div_le_div_of_nonneg_right (List.sum_le_sum fun w hw => ?_) hm.le
  unfold BrakingWheel.forceLimit
  rw [least_eq]
  refine le_min ?_ (hgrip w hw)
  exact mul_le_of_le_one_right (div_nonneg (ht w hw).1 (ht w hw).2.le) hs

end WheelModel
