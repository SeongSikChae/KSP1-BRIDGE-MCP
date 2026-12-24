module

public import AttitudeModel.Wheel
public import AttitudeModel.Gimbal
public import AttitudeModel.Thruster
public import AttitudeModel.Steering

/-! 게임이 어림하는 장치의 회전력(`GetPotentialTorque`)과 축마다의 최대 각가속도. 장치가 실제로 내는 회전력과
다르다. -/

@[expose] public section

namespace AttitudeModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 입력을 양쪽 끝까지 줄 때의 회전력으로 게임이 어림한 값. 축은 피치, 롤, 요다. -/
structure Estimate (α : Type) where
  positive : V3 α
  negative : V3 α

instance : Add (Estimate α) := ⟨fun a b => ⟨a.positive + b.positive, a.negative + b.negative⟩⟩

def noEstimate : Estimate α := ⟨zeroVector, zeroVector⟩

def sumEstimates (estimates : List (Estimate α)) : Estimate α := estimates.foldr (· + ·) noEstimate

/-- 휠의 어림. 회전력 제한을 보지 않는다. -/
def Wheel.estimate (w : Wheel α) (isOn : Bool) (mode : WheelMode) : Estimate α :=
  if !isOn || mode == .pilotOnly then noEstimate else ⟨w.torque, w.torque⟩

/-- 노즐 하나의 어림. `thrust`는 그 노즐이 내는 추력(kN), `center`는 기체의 질량 중심이다. 피치와 요를 끈 설정을
보지 않는다. -/
def Gimbal.estimate (g : Gimbal α) (s : GimbalSettings α) (tilt : Tilt α) (center : V3 α)
    (thrust : α) : Estimate α :=
  let offset := g.place - center
  let fromAxis := (perpendicular offset baseAxes.up).norm
  let along (command : V3 α) : α :=
    let t := g.tiltFor s (g.axesAt tilt) center command
    Num.sin (Num.abs t.x * Num.pi / 180) + Num.sin (Num.abs t.y * Num.pi / 180)
  let sided (sign : α) : V3 α :=
    ⟨along ⟨sign, 0, 0⟩ * (offset.norm * thrust),
      if OrderedNum.lt leastRollOffset fromAxis then along ⟨0, sign, 0⟩ * (fromAxis * thrust) else 0,
      along ⟨0, 0, sign⟩ * (offset.norm * thrust)⟩
  if s.isLocked || !OrderedNum.lt 0 thrust then noEstimate else ⟨sided 1, sided (-1)⟩

/-- 게임이 RCS의 회전력을 어림할 때 쓰는 것. -/
structure RcsEstimateInput (α : Type) where
  /-- RCS와 모듈이 켜져 있고, 추진제가 모자라거나 가려져서 막힌 상태가 아니다. -/
  isOn : Bool
  usesPitch : Bool
  usesRoll : Bool
  usesYaw : Bool
  /-- 지금의 회전 입력(`rcsTurn`의 값). -/
  turn : V3 α
  /-- 추력 제한(0~1). -/
  limit : α
  /-- 월드 좌표에서 본 기체의 좌표축. -/
  attitude : Axes α

/-- 양수인 축만 `one`의 값으로 바꾼 것. -/
def replacePositive (one before : V3 α) : V3 α :=
  onAxes₂ (fun new old => if OrderedNum.lt 0 new then new else old) one before

/-- RCS 모듈 하나의 어림. 피치, 롤, 요의 자리에 월드 좌표의 x, y, z 성분이 들어 있어 기체의 방향에 따라 달라진다.
축마다 노즐들의 회전력을 더하지 않고, 값이 양수인 노즐 가운데 맨 앞의 것 하나만 남긴다.
`r.nozzles`에는 부품 변형이 꺼 둔 노즐도 넣는다. -/
def rcsEstimate (r : Rcs α) (i : RcsEstimateInput α) : Estimate α :=
  let used (isUsed : Bool) : α := if isUsed then 1 else 0
  let command := i.attitude.toPart ⟨used i.usesPitch, used i.usesRoll, used i.usesYaw⟩
  let add (n : RcsNozzle α) (rest : Estimate α) : Estimate α :=
    let push := (-1 : α) • n.direction
    let around := command.cross (unit (ontoPlane n.offset i.turn))
    let sided (sign : α) : V3 α :=
      let share := least 1 (greatest 0 (push.dot (sign • around)))
      i.attitude.toVessel
        (sign • n.offset.cross ((r.maxThrust * i.limit * n.precision * share) • push))
    ⟨replacePositive (sided 1) rest.positive, replacePositive (sided (-1)) rest.negative⟩
  if !i.isOn || !(i.usesPitch || i.usesRoll || i.usesYaw) then noEstimate
  else r.nozzles.foldr add noEstimate

/-- 조종면과 에어브레이크의 어림. `offset`은 질량 중심에서 본 부품의 질량 중심, `limit`과 `deployAngle`은 게임이
조종면마다 적어 둔 조종 권한 제한과 마지막으로 펼친 각도이고, 에어브레이크이면 저마다 1과 0이다. 이때
`usesRoll`은 거짓이다. 가려진 면이면 `flow`의 동압을 0으로 준다. 회전력에 자리를 한 번 더 곱해 단위가 kN·m²이다. -/
def surfaceEstimate (c : ControlSurface α) (s : SurfaceSettings α) (flow : SurfaceFlow α)
    (offset : V3 α) (range limit deployAngle : α) : Estimate α :=
  let direction := unit flow.velocity
  let base := c.surface.liftAt flow c.surface.normal
    (c.surface.curveInput (direction.dot c.surface.normal))
  let gained (sign : α) : V3 α :=
    let normal := rotateAbout c.hinge (deployAngle + sign * range * limit) c.surface.normal
    c.movingFraction • c.surface.liftAt flow normal (Num.abs (direction.dot normal)) -
      c.movingFraction • base
  let sided (sign : α) : V3 α :=
    let t := onAxes₂ (· * ·) (offset.cross (gained sign)) offset
    ⟨if s.usesPitch then t.x else 0, if s.usesRoll then -t.y else 0, if s.usesYaw then t.z else 0⟩
  if isSame flow.pressure 0 then noEstimate else ⟨sided 1, sided (-1)⟩

def leastAcceleration : α := 0.0001

/-- SAS가 쓰는 축마다의 최대 각가속도(rad/s²). `inertia`는 게임이 축마다 적어 둔 관성이다. -/
def maxAcceleration (inertia : V3 α) (devices : List (Estimate α)) : V3 α :=
  let sum := sumEstimates devices
  onAxes (greatest leastAcceleration)
    (onAxes₂ (· / ·) (onAxes₂ greatest sum.positive sum.negative) inertia)

end AttitudeModel
