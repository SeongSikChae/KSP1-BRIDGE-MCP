module

public import PropulsionModel.Real
public import StructureModel.Bend

/-! 용수철 접합 하나로 이어진 두 덩어리의 작은 흔들림. -/

@[expose] public section

namespace StructureModel

/-- 덩어리 `l`이 질량 중심에 힘 `push`, 그 둘레로 회전력 `turning`을 받아 움직인다. `drop`은 질량 중심이 옆으로 옮겨 간 거리,
`tilt`는 돈 각도다. -/
def Moves (l : Link ℝ) (drop tilt push turning : ℝ → ℝ) : Prop :=
  ∃ dropRate tiltRate : ℝ → ℝ, ∀ t,
    HasDerivAt drop (dropRate t) t ∧ HasDerivAt dropRate (push t / l.mass) t ∧
    HasDerivAt tilt (tiltRate t) t ∧ HasDerivAt tiltRate (turning t / l.inertia) t

/-- 움직이지 않는 덩어리에 회전 강성이 `stiffness`인 접합으로 달린 `l`의 흔들림. 접합의 점은 옮겨 가지 않고, `l`은 접합에서
옆 힘 `reaction`과 꺾인 만큼 되돌리는 회전력만 받는다. -/
def IsHeldSwing (l : Link ℝ) (stiffness : ℝ) (drop tilt : ℝ → ℝ) : Prop :=
  (∀ t, drop t + tilt t * (l.jointAt - l.center) = 0) ∧
    ∃ reaction : ℝ → ℝ, Moves l drop tilt reaction fun t =>
      (l.jointAt - l.center) * reaction t - stiffness * tilt t

/-- 회전 강성이 `stiffness`인 접합으로 이어진 두 덩어리 `a`, `b`가 서로에게서만 힘을 받는 흔들림. 접합의 점은 두 덩어리에서 같이
옮겨 간다. -/
def IsFreeSwing (a b : Link ℝ) (stiffness : ℝ) (dropA tiltA dropB tiltB : ℝ → ℝ) : Prop :=
  (∀ t, dropB t + tiltB t * (b.jointAt - b.center) =
      dropA t + tiltA t * (b.jointAt - a.center)) ∧
    ∃ reaction : ℝ → ℝ,
      (Moves b dropB tiltB reaction fun t =>
        (b.jointAt - b.center) * reaction t - stiffness * (tiltB t - tiltA t)) ∧
      Moves a dropA tiltA (fun t => -reaction t) fun t =>
        (b.jointAt - a.center) * -reaction t + stiffness * (tiltB t - tiltA t)

/-- `period`는 `f`가 되풀이되는 가장 짧은 시간이다. -/
def IsPeriodOf (period : ℝ) (f : ℝ → ℝ) : Prop :=
  0 < period ∧ Function.Periodic f period ∧
    ∀ shorter, 0 < shorter → shorter < period → ¬Function.Periodic f shorter

end StructureModel
