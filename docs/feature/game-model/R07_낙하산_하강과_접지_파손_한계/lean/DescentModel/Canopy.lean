module

public import DescentModel.Parachute

/-! 캐노피가 보는 방향과, 그 방향에서 정해지는 낙하산의 항력. 방향은 부품 좌표의 길이 1인 벡터다. -/

@[expose] public section

namespace DescentModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral

/-- 앞이 `forward`이고 위가 되도록 `upward`에 가까운 좌표축. `upward`는 `forward`와 나란하지 않다. -/
def axesFacing (forward upward : V3 α) : Axes α :=
  let up := unit (perpendicular upward forward)
  ⟨up.cross forward, up, forward⟩

/-- 대칭으로 단 낙하산이 벌어지는 각(°). `count`는 `CanopyPose.count`와 같다. -/
def ChuteSettings.spread (s : ChuteSettings α) (count : Nat) (c : Chute α) : α :=
  let full := greatest 0 (least (s.spreadAngle * Num.ofNat count) 45)
  match c.phase with
  | .semiDeployed => full / 3
  | .deployed => full / (3 - 2 * s.progress c)
  | _ => 0

/-- 캐노피의 방향을 정하는 값. -/
structure CanopyPose (α : Type) where
  /-- 게임이 기억하는, 대칭으로 단 낙하산의 수. 혼자이면 0이다. 갈라져 나온 낙하산은 갈라지기 전의 수를 그대로 쓸 수
  있다. -/
  count : Nat
  /-- 낙하산에서 기체의 질량 중심으로 가는 방향. `count`가 0이면 부품의 앞 방향이다. -/
  inward : V3 α
  /-- 벌어지기만 한 캐노피의 좌표축에서 본, 흔들린 앞 방향. 흔들리지 않으면 `⟨0, 0, 1⟩`이다. -/
  sway : V3 α

/-- `flow`로 나아가는 부품의 캐노피가 보는 방향. 바람이 부는 쪽에서 `spread`만큼 질량 중심의 반대로 벌어진다. -/
def CanopyPose.forward (p : CanopyPose α) (spread : α) (flow : V3 α) : V3 α :=
  let angle := spread * (Num.pi / 180)
  let tilted : V3 α := ⟨p.sway.x, Num.cos angle * p.sway.y - Num.sin angle * p.sway.z,
    Num.sin angle * p.sway.y + Num.cos angle * p.sway.z⟩
  (axesFacing ((-1 : α) • flow) p.inward).toVessel tilted

/-- 캐노피가 `facing`을 볼 때, `flow`로 나아가는 부품의 항력 상자가 나아가는 것으로 치는 방향. -/
def boxFlow (facing flow : V3 α) : V3 α := (axesFacing facing ⟨0, 1, 0⟩).toVessel flow

/-- 기체에 단 낙하산. -/
structure MountedChute (α : Type) where
  axes : Axes α
  settings : ChuteSettings α
  boxes : ChuteBoxes α
  /-- 노드에 붙은 부품이 접힌 낙하산을 가리는 곳. -/
  contacts : List (Contact α)
  isShielded : Bool
  pose : CanopyPose α
  state : Chute α

/-- 낙하산의 항력 면적. `velocity`는 기체 좌표의 속도다. -/
def MountedChute.exposedDragArea (m : MountedChute α) (mach : α) (velocity : V3 α) : α :=
  let flow := m.axes.toPart (unit velocity)
  let seen := match m.state.phase with
    | .semiDeployed | .deployed =>
      boxFlow (m.pose.forward (m.settings.spread m.pose.count m.state) flow) flow
    | _ => flow
  if m.isShielded then 0
  else dragArea gameDragCurves mach (m.settings.faces m.boxes m.contacts m.state) seen

/-- 낙하산이 받는 항력. -/
def MountedChute.faceDrag (m : MountedChute α) (air : Air α) (velocity : V3 α) : V3 α :=
  (-(dynamicPressure air.density velocity.norm * air.densitySpeedFactor * dragScale *
    m.exposedDragArea air.mach velocity)) • unit velocity

end DescentModel
