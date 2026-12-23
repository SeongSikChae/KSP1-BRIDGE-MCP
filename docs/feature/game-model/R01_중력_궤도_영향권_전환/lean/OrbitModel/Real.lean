module

public import Mathlib.Analysis.SpecialFunctions.Trigonometric.Deriv
public import Mathlib.Analysis.SpecialFunctions.Trigonometric.DerivHyp
public import Mathlib.Analysis.SpecialFunctions.Pow.Real
public import OrbitModel.Conic

/-! 증명에 쓰는 실수 모델: `ℝ`의 연산, 벡터의 미분, 시각의 함수로 본 궤도. -/

@[expose] public section

namespace OrbitModel

noncomputable instance : Num ℝ where
  ofNat := fun n => (n : ℝ)
  pi := Real.pi
  abs := fun x => |x|
  sqrt := Real.sqrt
  sin := Real.sin
  cos := Real.cos
  sinh := Real.sinh
  cosh := Real.cosh
  pow := fun x y => x ^ y

/-- 시각 `t`에서 `f`의 시간 미분이 `f'`이다. -/
def V3.HasDeriv (f : ℝ → V3 ℝ) (f' : V3 ℝ) (t : ℝ) : Prop :=
  HasDerivAt (fun u => (f u).x) f'.x t ∧ HasDerivAt (fun u => (f u).y) f'.y t ∧
    HasDerivAt (fun u => (f u).z) f'.z t

/-- 시각의 집합 `S` 안에서 본, 시각 `t`에서 `f`의 시간 미분이 `f'`이다. -/
def V3.HasDerivOn (S : Set ℝ) (f : ℝ → V3 ℝ) (f' : V3 ℝ) (t : ℝ) : Prop :=
  HasDerivWithinAt (fun u => (f u).x) f'.x S t ∧ HasDerivWithinAt (fun u => (f u).y) f'.y S t ∧
    HasDerivWithinAt (fun u => (f u).z) f'.z S t

/-- 관성 좌표계에서 중력만 받는 움직임: 위치의 미분이 속도이고 속도의 미분이 중력 가속도다. -/
def FreeFall (mu : ℝ) (path : ℝ → State ℝ) : Prop :=
  ∀ t, V3.HasDeriv (fun u => (path u).r) (path t).v t ∧
    V3.HasDeriv (fun u => (path u).v) (gravity mu (path t).r) t

/-- 시각의 집합 `S` 동안 관성 좌표계에서 중력만 받는 움직임. `S` 밖의 움직임은 상관없다. -/
def FreeFallOn (mu : ℝ) (S : Set ℝ) (path : ℝ → State ℝ) : Prop :=
  ∀ t ∈ S, V3.HasDerivOn S (fun u => (path u).r) (path t).v t ∧
    V3.HasDerivOn S (fun u => (path u).v) (gravity mu (path t).r) t

/-- 평균 근점 이각 `m`의 이심 근점 이각. -/
noncomputable def ellipseAnomaly (e m : ℝ) : ℝ :=
  Classical.epsilon fun E => ellipseMeanAnomaly e E = m

/-- 평균 근점 이각 `m`의 쌍곡선 이각. -/
noncomputable def hyperbolaAnomaly (e m : ℝ) : ℝ :=
  Classical.epsilon fun H => hyperbolaMeanAnomaly e H = m

/-- 타원 궤도에서 시각 `t`의 위치와 속도. -/
noncomputable def Elements.ellipseAt (mu : ℝ) (el : Elements ℝ) (t : ℝ) : State ℝ :=
  el.ellipseState mu (ellipseAnomaly el.eccentricity (el.meanAnomalyAt mu t))

/-- 쌍곡선 궤도에서 시각 `t`의 위치와 속도. -/
noncomputable def Elements.hyperbolaAt (mu : ℝ) (el : Elements ℝ) (t : ℝ) : State ℝ :=
  el.hyperbolaState mu (hyperbolaAnomaly el.eccentricity (el.meanAnomalyAt mu t))

/-- 닫힌 타원 궤도의 요소. -/
def Elements.IsEllipse (el : Elements ℝ) : Prop :=
  0 < el.semiMajorAxis ∧ 0 ≤ el.eccentricity ∧ el.eccentricity < 1

/-- 쌍곡선 궤도의 요소. -/
def Elements.IsHyperbola (el : Elements ℝ) : Prop :=
  el.semiMajorAxis < 0 ∧ 1 < el.eccentricity

end OrbitModel
