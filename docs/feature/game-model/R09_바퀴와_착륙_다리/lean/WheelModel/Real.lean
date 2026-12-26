module

public import Mathlib.Tactic
public import PropulsionModel.Real
public import WheelModel.Stance
public import WheelModel.Damage
public import WheelModel.Drive

/-! 증명에 쓰는 실수의 반올림과, 시각의 함수로 본 움직임. -/

@[expose] public section

namespace WheelModel

open OrbitModel AeroModel PropulsionModel

/-- 가장 가까운 정수. 두 정수의 한가운데이면 짝수다. -/
noncomputable def roundHalfEven (x : ℝ) : ℝ :=
  if Int.fract x = 1 / 2 then 2 * (round (x / 2) : ℝ) else (round x : ℝ)

noncomputable instance : RoundNum ℝ where
  toExpNum := inferInstance
  round := roundHalfEven

/-! ## `ℝ`에서 본 연산 -/

theorem num_nat (n : ℕ) : @OfNat.ofNat ℝ n (wholeLiteral n) = (n : ℝ) := rfl

theorem num_decimal (digits places : ℕ) :
    @OfScientific.ofScientific ℝ decimalLiteral digits true places =
      (digits : ℝ) / ((10 ^ places : ℕ) : ℝ) := rfl

theorem lt_eq (a b : ℝ) : OrderedNum.lt a b = decide (a < b) := by
  rw [Bool.eq_iff_iff]; simp [OrderedNum.lt]

theorem least_eq (a b : ℝ) : least a b = min a b := by
  unfold least
  rw [lt_eq]
  by_cases h : b < a
  · simp [h, h.le]
  · simp [h, not_lt.1 h]

theorem greatest_eq (a b : ℝ) : greatest a b = max a b := by
  unfold greatest
  rw [lt_eq]
  by_cases h : a < b
  · simp [h, h.le]
  · simp [h, not_lt.1 h]

theorem clampBetween_eq (low high x : ℝ) : clampBetween low high x = max low (min high x) := by
  unfold clampBetween; rw [greatest_eq, least_eq]

theorem clampUnit_eq (x : ℝ) : clampUnit x = max 0 (min 1 x) := by
  unfold clampUnit; rw [greatest_eq, least_eq, num_nat, num_nat]; norm_num

theorem round_eq (x : ℝ) : RoundNum.round x = roundHalfEven x := rfl

theorem round_isInt (x : ℝ) : ∃ n : ℤ, roundHalfEven x = n := by
  unfold roundHalfEven
  split_ifs
  · exact ⟨2 * round (x / 2), by push_cast; ring⟩
  · exact ⟨round x, rfl⟩

theorem abs_round_sub (x : ℝ) : |roundHalfEven x - x| ≤ 1 / 2 := by
  unfold roundHalfEven
  split_ifs with h
  · have hx : x = ⌊x⌋ + 1 / 2 := by have := Int.floor_add_fract x; rw [h] at this; exact this.symm
    generalize ⌊x⌋ = n at hx
    rcases Int.even_or_odd' n with ⟨m, rfl | rfl⟩
    · have hr : round (x / 2) = m := by
        rw [_root_.round_eq, Int.floor_eq_iff, hx]; push_cast; constructor <;> linarith
      rw [hr, hx, abs_le]; push_cast; constructor <;> linarith
    · have hr : round (x / 2) = m + 1 := by
        rw [_root_.round_eq, Int.floor_eq_iff, hx]; push_cast; constructor <;> linarith
      rw [hr, hx, abs_le]; push_cast; constructor <;> linarith
  · rw [abs_sub_comm]; exact abs_sub_round x

theorem round_mono : Monotone roundHalfEven := by
  intro x y h
  by_contra hlt
  obtain ⟨m, hm⟩ := round_isInt x
  obtain ⟨n, hn⟩ := round_isInt y
  have hx := abs_le.1 (abs_round_sub x)
  have hy := abs_le.1 (abs_round_sub y)
  rw [hm] at hx hlt
  rw [hn] at hy hlt
  have hmn : n + 1 ≤ m := by exact_mod_cast not_le.1 hlt
  have hmn' : (n : ℝ) + 1 ≤ m := by exact_mod_cast hmn
  have hxy : x = y := by linarith
  subst hxy
  rw [hm] at hn
  have : m = n := by exact_mod_cast hn
  omega

/-! ## 접지한 뒤의 움직임 -/

/-- 눌린 길이가 `depth`일 때 완충 힘이 하중 `load`(kN)와 같다. -/
def Strut.IsResting (s : Strut ℝ) (load depth : ℝ) : Prop := s.force depth 0 = load

/-- 시각 0에 닿아 `duration`까지 곧게 내려앉는 기체. `mass`는 완충 하나가 받치는 질량(t), `gravity`는 다리 방향으로
본 중력가속도다. `strut t`는 시각 `t`에 물리 엔진이 쓰는 완충의 값이고 프레임마다 뛸 수 있어, 미분은 시각의 뒤쪽에서만
본다. `depth`는 눌린 길이, `speed`는 눌리는 속력이다. 눌린 길이가 0 아래로 내려가면 지면에서 떨어진 것이고, 이 식은
그때까지만 게임을 나타낸다. -/
structure IsTouchdown (mass gravity : ℝ) (strut : ℝ → Strut ℝ) (duration : ℝ)
    (depth speed : ℝ → ℝ) : Prop where
  depth_start : depth 0 = 0
  speed_start : 0 ≤ speed 0
  depth_continuous : ContinuousOn depth (Set.Icc 0 duration)
  speed_continuous : ContinuousOn speed (Set.Icc 0 duration)
  depth_deriv : ∀ t ∈ Set.Ico 0 duration, HasDerivWithinAt depth (speed t) (Set.Ici t) t
  speed_deriv : ∀ t ∈ Set.Ico 0 duration,
    HasDerivWithinAt speed (gravity - (strut t).force (depth t) (speed t) / mass) (Set.Ici t) t

/-! ## 서 있는 기체 -/

/-- 접점마다 버티는 한계 안의 힘으로 기체를 끄는 힘 `pull`(kN)을 모두 받친다. -/
def CanHold (contacts : List (GroundContact ℝ)) (pull : ℝ) : Prop :=
  ∃ forces : List ℝ, List.Forall₂ (fun force contact => |force| ≤ contact.hold) forces contacts ∧
    forces.sum = pull

/-- 받침 다각형이 볼록하고, 꼭짓점이 변의 연장선 위에 겹치지 않는다. -/
def IsConvexSupport (feet : List (Planar ℝ)) : Prop :=
  3 ≤ feet.length ∧ feet.Nodup ∧ ∀ edge ∈ feet.zip (feet.rotate 1), ∀ foot ∈ feet,
    foot ≠ edge.1 → foot ≠ edge.2 → 0 < (edge.2 - edge.1).cross (foot - edge.1)

/-- 지면이 꼭짓점마다 미는 힘(`push`)과 마찰(`drag`)로 힘과 회전력이 모두 균형을 이룬다. 덜 눌린 완충이 기체를 당기는
힘은 보지 않고, 마찰은 미끄러지지 않을 만큼 크다고 본다. `weight`는 무게에서 지면에 수직인 성분(kN)이고, 회전력은 질량 중심에서 본다. -/
def Stance.IsBalanced (s : Stance ℝ) (weight : ℝ) : Prop :=
  ∃ (push : Fin s.feet.length → ℝ) (drag : Fin s.feet.length → Planar ℝ),
    (∀ i, 0 ≤ push i) ∧ ∑ i, push i = weight ∧
    ∑ i, (drag i).side = -(weight * s.tilt.side) ∧
    ∑ i, (drag i).forward = -(weight * s.tilt.forward) ∧
    ∑ i, (push i * (s.feet[i].side - s.center.side) + s.height * (drag i).side) = 0 ∧
    ∑ i, (push i * (s.feet[i].forward - s.center.forward) + s.height * (drag i).forward) = 0 ∧
    ∑ i, (s.feet[i] - s.center).cross (drag i) = 0

/-- 평지에서 속력 `speed`(m/s)로 옆으로 가던 기체가 시각 0에 변에 걸려 그 변 둘레로 도는 움직임. `distance`와
`height`는 변에서 질량 중심까지의 수평 거리와 높이(m), `inertia`는 변 둘레의 관성 모멘트(t·m²)다. `angle`은 변에서 질량
중심으로 가는 선이 수직선과 이루는 각이고 안쪽이 음수다. 걸리는 순간에 변 둘레의 각운동량이 그대로 남는다. -/
structure IsTripping (mass gravity inertia distance height speed duration : ℝ)
    (angle rate : ℝ → ℝ) : Prop where
  angle_start : angle 0 = -Real.arctan (distance / height)
  rate_start : rate 0 = mass * height * speed / inertia
  angle_deriv : ∀ t ∈ Set.Icc 0 duration, HasDerivWithinAt angle (rate t) (Set.Icc 0 duration) t
  rate_deriv : ∀ t ∈ Set.Icc 0 duration, HasDerivWithinAt rate
    (mass * gravity * √(distance ^ 2 + height ^ 2) * Real.sin (angle t) / inertia)
    (Set.Icc 0 duration) t

/-! ## 제동 -/

/-- 시각 0부터 `duration`까지, 기체를 늦추는 가속도가 `limit`(m/s²)을 넘지 않는 움직임. -/
structure IsBraking (limit duration : ℝ) (distance speed : ℝ → ℝ) : Prop where
  distance_start : distance 0 = 0
  distance_continuous : ContinuousOn distance (Set.Icc 0 duration)
  speed_continuous : ContinuousOn speed (Set.Icc 0 duration)
  speed_nonneg : ∀ t ∈ Set.Icc 0 duration, 0 ≤ speed t
  distance_deriv : ∀ t ∈ Set.Ico 0 duration, HasDerivWithinAt distance (speed t) (Set.Ici t) t
  speed_deriv : ∀ t ∈ Set.Ico 0 duration, ∃ change, -limit ≤ change ∧
    HasDerivWithinAt speed change (Set.Ici t) t

/-- 시각 0부터 `duration`까지, 기체를 늦추는 가속도가 늘 `rate`(m/s²)인 움직임. -/
structure IsSteadyBraking (rate duration : ℝ) (distance speed : ℝ → ℝ) : Prop extends
    IsBraking rate duration distance speed where
  speed_falls : ∀ t ∈ Set.Ico 0 duration, HasDerivWithinAt speed (-rate) (Set.Ici t) t

end WheelModel
