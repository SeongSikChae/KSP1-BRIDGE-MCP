module

public import AttitudeModel.Sas
public import ControlModel.Skill

/-! SAS 모드가 기체의 앞을 향하게 하는 방향과, 모드를 쓸 수 있는 조건. 벡터는 모두 게임의 월드 좌표(왼손, 돌지 않음)의
성분이다. -/

@[expose] public section

namespace AttitudeModel

open OrbitModel AeroModel ControlModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 화면이 속도를 보이는 기준(게임 `FlightGlobals.SpeedDisplayModes`). SAS의 방향도 이 기준을 따른다. -/
inductive SpeedFrame where
  | orbit
  | surface
  | target
  deriving DecidableEq, Repr

/-- 기체가 목표로 정한 것. -/
structure SasTarget (α : Type) where
  /-- 목표의 자리. 기체이면 질량 중심이 아니라 조종 기준 부품의 자리이고, 조종 기준 부품이 정해지지 않았거나 부품을
  불러오지 않은 기체이면 루트 부품의 자리다. 도킹 포트이면 도킹 노드, 천체이면 그 중심, 소행성이나 혜성의 질량 중심을
  목표로 정했으면 그것이 든 기체의 질량 중심이다. -/
  place : V3 α
  /-- 목표가 도는 천체에서 본 속도. -/
  orbitVelocity : V3 α
  /-- 화면이 이 목표에 대한 상대 속도를 센다. 자리만 있는 목표이거나 아직 궤도를 알지 못하는 물체이면 세지 않는다. -/
  showsVelocity : Bool

/-- 첫 기동 노드. -/
structure SasNode (α : Type) where
  /-- 플레이어가 정한 Δv(게임 `DeltaV`). 크기만 쓴다. -/
  planned : V3 α
  /-- 아직 내지 못한 Δv(게임 `GetBurnVector`). -/
  remaining : V3 α

/-- SAS의 방향을 정하는 기체의 형편. -/
structure SasScene (α : Type) where
  /-- 도는 천체의 중심에서 본 기체의 질량 중심. -/
  position : V3 α
  orbitVelocity : V3 α
  /-- 천체의 땅에서 본 속도. -/
  surfaceVelocity : V3 α
  /-- 천체의 자전축. 게임은 어느 천체이든 월드 좌표의 위쪽을 쓴다. -/
  rotationAxis : V3 α
  /-- 조종 기준 부품의 자리. 목표의 자리와 같은 원점에서 잰다. -/
  reference : V3 α
  target : Option (SasTarget α)
  node : Option (SasNode α)

/-! ## 방향 -/

/-- 월드 좌표(왼손)와 궤도 좌표(오른손)를 오가며 두 축을 맞바꾼 벡터(게임 `xzy`). -/
def swapAxes (v : V3 α) : V3 α := ⟨v.x, v.z, v.y⟩

/-- 궤도면의 법선(게임 `orbit.h.xzy`). 외적은 궤도 좌표에서 하므로 월드 좌표의 성분으로는 −(위치 × 속도)다. -/
def SasScene.orbitNormal (s : SasScene α) : V3 α :=
  swapAxes ((swapAxes s.position).cross (swapAxes s.orbitVelocity))

/-- 게임(`UnityEngine.Vector3.Normalize`)이 이보다 길지 않은 벡터의 단위 벡터를 0 벡터로 한다. -/
def leastLength : α := 0.00001

def gameUnit (v : V3 α) : V3 α :=
  if OrderedNum.lt leastLength v.norm then (1 / v.norm) • v else zeroVector

/-- 모드가 향하는 쪽의 벡터. 길이는 맞추지 않았다. 안정 유지이거나, 목표나 노드가 필요한데 없으면 없다.
반경 방향의 이름은 게임의 것이고 실제 방향은 이름과 반대다. `radialOut`이 천체 쪽이다. -/
def SasScene.aim (s : SasScene α) (frame : SpeedFrame) (mode : SasMode) : Option (V3 α) :=
  let opposite (v : V3 α) : V3 α := (-1 : α) • v
  let prograde := match frame with
    | .orbit => some s.orbitVelocity
    | .surface => some s.surfaceVelocity
    | .target => s.target.map (s.orbitVelocity - ·.orbitVelocity)
  let normal := match frame with
    | .orbit => s.orbitNormal
    | .surface | .target => s.rotationAxis
  let radialOut := match frame with
    | .orbit => s.orbitVelocity.cross s.orbitNormal
    | .surface | .target => opposite s.position
  let target := s.target.map (·.place - s.reference)
  match mode with
  | .stabilityAssist => none
  | .prograde => prograde
  | .retrograde => prograde.map opposite
  | .normal => some normal
  | .antinormal => some (opposite normal)
  | .radialIn => some (opposite radialOut)
  | .radialOut => some radialOut
  | .target => target
  | .antiTarget => target.map opposite
  | .maneuver => s.node.map (·.remaining)

/-- 그 모드의 SAS가 지키는 것. 방향은 길이가 1이지만, 향할 쪽의 벡터가 `leastLength`보다 길지 않으면 0 벡터다.
게임은 조종할 수 있고 물리가 켜진 기체에서만 화면 프레임마다 방향을 다시 구하고, 조종할 수 없는 동안에는 마지막으로 구한 방향을 쓴다. -/
def SasScene.goal (s : SasScene α) (frame : SpeedFrame) : SasMode → Option (SasGoal α)
  | .stabilityAssist => some .attitude
  | mode => (s.aim frame mode).map (.direction <| gameUnit ·)

/-! ## 쓸 수 있는 조건 -/

/-- 화면에 보이는 속도. 게임은 어느 기체의 모드를 따지든 플레이어가 타고 있는 기체의 것을 쓴다. -/
def SasScene.shownVelocity (s : SasScene α) : SpeedFrame → V3 α
  | .orbit => s.orbitVelocity
  | .surface => s.surfaceVelocity
  | .target => match s.target with
    | some t => if t.showsVelocity then s.orbitVelocity - t.orbitVelocity else zeroVector
    | none => zeroVector

/-- 모드를 쓸 수 있다. `isSkilled`는 등급으로 보아 쓸 수 있는 모드이고, `shown`은 화면에 보이는 속도다. -/
def SasScene.isUsable (s : SasScene α) (isSkilled : SasMode → Bool) (frame : SpeedFrame)
    (shown : V3 α) (mode : SasMode) : Bool :=
  let isShort (v : V3 α) := OrderedNum.lt (v.dot v) 1
  isSkilled mode && match mode with
    | .stabilityAssist => true
    | .prograde | .retrograde => !isShort shown
    | .normal | .antinormal | .radialIn | .radialOut => frame != .orbit || !isShort shown
    | .target | .antiTarget => s.target.isSome
    | .maneuver => match s.node with
      | some n => !(OrderedNum.lt 1 (n.planned.dot n.planned) && isShort n.remaining)
      | none => false

/-- 켜진 SAS가 다음에 쓰는 모드. 지금 모드를 쓸 수 없으면 안정 유지로 바꾸고, 그것도 쓸 수 없으면 SAS를 끈다(`none`).
게임은 조종할 수 있고 물리가 켜진 기체에서만 화면 프레임마다 이것을 본다. `isControllable`은 게임이 앞 화면 프레임의 끝에 정한 것이고,
`isPacked`는 기체의 물리가 꺼져 있다는 것이다. 모드가 바뀌면 `SasState.engage`도 함께 일어난다. -/
def keptMode (isControllable isPacked : Bool) (isUsable : SasMode → Bool) (mode : SasMode) :
    Option SasMode :=
  if !isControllable || isPacked || isUsable mode then some mode
  else if isUsable .stabilityAssist then some .stabilityAssist
  else none

end AttitudeModel
