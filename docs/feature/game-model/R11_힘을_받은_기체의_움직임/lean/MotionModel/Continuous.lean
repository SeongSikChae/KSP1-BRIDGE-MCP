module

public import CouplingModel.Real
public import Mathlib.MeasureTheory.Integral.IntervalIntegral.Basic

/-! 연속으로 움직이는 기체: 중력이 위치에 따라 바뀌는 동안의 연소와, 힘이 무게를 받치는 비행. -/

@[expose] public section

namespace MotionModel

open OrbitModel

/-- 시각의 집합 `S` 동안 가속도가 `a`인 움직임. `a`는 시각과 그때의 위치·속도로 정한다. -/
def MovesOn (S : Set ℝ) (a : ℝ → State ℝ → V3 ℝ) (path : ℝ → State ℝ) : Prop :=
  ∀ t ∈ S, V3.HasDerivOn S (fun u => (path u).r) (path t).v t ∧
    V3.HasDerivOn S (fun u => (path u).v) (a t (path t)) t

/-- 쓰고 있는 좌표계에서 시각 `t`에 `s`인 기체가, 그 위치와 속도로 정한 궤도에서 `dt` 뒤에 `later`다. 좌표계는 각속도 `w`로
돌고, 돌지 않으면 `w`는 0이다. -/
def IsLaterOnOrbit (mu w t dt : ℝ) (s later : State ℝ) : Prop :=
  ∃ orbit : ℝ → State ℝ, FreeFallOn mu (Set.Icc t (t + dt)) orbit ∧
    (∀ u ∈ Set.Icc t (t + dt), (orbit u).r.norm ≠ 0) ∧
    (orbit t).inRotatingFrame w t = s ∧ (orbit (t + dt)).inRotatingFrame w (t + dt) = later

/-- 중력과 함께 힘을 받는 가속도. `thrust`는 힘을 질량으로 나눈 것이다. -/
noncomputable def poweredAcceleration (mu : ℝ) (thrust : ℝ → V3 ℝ) (t : ℝ) (s : State ℝ) : V3 ℝ :=
  gravity mu s.r + thrust t

/-- 성분마다 시각 `t0`에서 `t1`까지 더한 것. -/
noncomputable def integral (f : ℝ → V3 ℝ) (t0 t1 : ℝ) : V3 ℝ :=
  ⟨∫ t in t0..t1, (f t).x, ∫ t in t0..t1, (f t).y, ∫ t in t0..t1, (f t).z⟩

/-- 시각 `t0`에서 `t1`까지 더할 수 있는 벡터 함수. -/
def IsIntegrable (f : ℝ → V3 ℝ) (t0 t1 : ℝ) : Prop :=
  IntervalIntegrable (fun t => (f t).x) MeasureTheory.volume t0 t1 ∧
    IntervalIntegrable (fun t => (f t).y) MeasureTheory.volume t0 t1 ∧
    IntervalIntegrable (fun t => (f t).z) MeasureTheory.volume t0 t1

/-- 천체 중심에서 멀어지는 속도(수직 속도). -/
noncomputable def verticalSpeed (s : State ℝ) : ℝ := s.v.dot s.r / s.r.norm

/-- 수평 속도의 제곱. -/
noncomputable def horizontalSpeedSquared (s : State ℝ) : ℝ :=
  s.v.dot s.v - verticalSpeed s * verticalSpeed s

/-- 벡터의 위쪽(천체 중심의 반대쪽) 성분. -/
noncomputable def upward (r force : V3 ℝ) : ℝ := force.dot r / r.norm

/-- 그 자리의 무게(kN). -/
noncomputable def weight (mu mass : ℝ) (r : V3 ℝ) : ℝ := mass * mu / (r.norm * r.norm)

end MotionModel
