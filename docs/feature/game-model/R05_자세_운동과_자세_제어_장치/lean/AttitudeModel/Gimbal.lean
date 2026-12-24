module

public import AttitudeModel.Motion

/-! 추력 방향을 기울이는 엔진 노즐(짐벌). -/

@[expose] public section

namespace AttitudeModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

structure Gimbal (α : Type) where
  /-- 기울지 않은 노즐의 좌표축. -/
  axes : Axes α
  /-- 노즐이 도는 중심의 자리. -/
  place : V3 α
  /-- 가장 큰 기울기(°). -/
  range : α
  /-- 노즐의 위쪽 축 둘레 기울기에 곱하는 수(게임 `yMult`). 한 축으로만 기우는 노즐이면 0이다. -/
  secondShare : α
  /-- 1초에 입력을 따라가는 비율(게임 `gimbalResponseSpeed`). `none`이면 곧바로 따른다. -/
  responseSpeed : Option α

/-- 노즐의 오른쪽 축과 위쪽 축 둘레의 기울기(°). -/
structure Tilt (α : Type) where
  x : α
  y : α

def level : Tilt α := ⟨0, 0⟩

/-- 플레이어가 노즐마다 정하는 것. -/
structure GimbalSettings (α : Type) where
  isLocked : Bool
  /-- 기울기 제한(0~1). -/
  limit : α
  usesPitch : Bool
  usesRoll : Bool
  usesYaw : Bool

/-- 노즐이 조종 기준 부품의 원점을 지나는 기체의 축에서 이보다 멀어야 롤 입력을 따르고, 질량 중심을 지나고 기체 앞
방향에 나란한 축에서 이보다 멀어야 롤의 어림이 있다(m). -/
def leastRollOffset : α := 0.1

/-- 축에서 `offset`만큼 떨어진 노즐이 롤 입력을 따르는 방향. -/
def rollSide (offset : α) : α :=
  if OrderedNum.lt leastRollOffset offset then 1
  else if OrderedNum.lt offset (-leastRollOffset) then -1
  else 0

/-- 입력 `command`가 정하는 기울기. `axes`는 입력을 옮겨 볼 노즐의 좌표축, `center`는 기체의 질량 중심이다. -/
def Gimbal.tiltFor (g : Gimbal α) (s : GimbalSettings α) (axes : Axes α) (center command : V3 α) :
    Tilt α :=
  let sign : α := if OrderedNum.lt center.y g.place.y then -1 else 1
  let roll := if s.usesRoll then command.y else 0
  let turned := axes.toPart ⟨command.x * sign + roll * rollSide g.place.x, command.y,
    command.z * sign + roll * rollSide g.place.z⟩
  ⟨clampTo 1 turned.x * g.range * s.limit, clampTo 1 turned.y * g.range * s.limit⟩

structure GimbalState (α : Type) where
  /-- 노즐의 지금 기울기. -/
  tilt : Tilt α
  /-- 따라가던 기울기. 노즐을 잠근 동안에도 남는다. -/
  held : Tilt α

/-- 한 물리 프레임 동안 짐벌이 받는 것. -/
structure GimbalInput (α : Type) where
  /-- 엔진이 한 번이라도 켜졌다. 엔진을 꺼도 참으로 남는다. -/
  isActive : Bool
  settings : GimbalSettings α
  /-- 기체의 질량 중심. -/
  center : V3 α
  control : V3 α
  /-- 프레임의 길이(s). -/
  dt : α

/-- 입력이 정한, 이 프레임에 따라갈 기울기. -/
def Gimbal.target (g : Gimbal α) (i : GimbalInput α) : Tilt α :=
  let used (isUsed : Bool) (input : α) := if isUsed then input else 0
  g.tiltFor i.settings g.axes i.center ⟨used i.settings.usesPitch i.control.x,
    used i.settings.usesRoll i.control.y, used i.settings.usesYaw i.control.z⟩

/-- 짐벌의 한 물리 프레임. 엔진은 같은 프레임에 이보다 먼저 추력을 내므로, 여기서 정한 기울기는 다음 프레임의
추력부터 쓰인다. -/
def Gimbal.next (g : Gimbal α) (i : GimbalInput α) (s : GimbalState α) : GimbalState α :=
  if !i.isActive then s
  else if i.settings.isLocked then { s with tilt := level }
  else
    let goal := g.target i
    match g.responseSpeed with
    | none => { s with tilt := goal }
    | some speed =>
      let held : Tilt α :=
        ⟨blend s.held.x goal.x (speed * i.dt), blend s.held.y goal.y (speed * i.dt)⟩
      ⟨held, held⟩

/-- 기울기 `tilt`인 노즐에 붙은 벡터 `v`(기울지 않았을 때의 값)의 방향. -/
def Gimbal.turn (g : Gimbal α) (tilt : Tilt α) (v : V3 α) : V3 α :=
  rotateAbout g.axes.right tilt.x (rotateAbout g.axes.up (tilt.y * g.secondShare) v)

def Gimbal.axesAt (g : Gimbal α) (tilt : Tilt α) : Axes α :=
  ⟨g.turn tilt g.axes.right, g.turn tilt g.axes.up, g.turn tilt g.axes.forward⟩

/-- 엔진이 추력 `thrust`(kN)를 내는 프레임에 노즐 하나가 기체를 미는 힘. `tilt`는 앞 프레임이 끝날 때의 기울기,
`exit`는 기울지 않은 노즐에서 추력이 걸리는 자리를 도는 중심에서 본 것이다. -/
def Gimbal.push (g : Gimbal α) (tilt : Tilt α) (nozzle : Nozzle α) (exit : V3 α) (thrust : α) :
    Push α :=
  ⟨g.place + g.turn tilt exit, (-(thrust * nozzle.share)) • g.turn tilt nozzle.direction⟩

/-- 엔진과 짐벌의 한 물리 프레임. 추력은 앞 프레임이 끝날 때의 기울기로 내고, 그 뒤에 이 프레임의 기울기를 정한다. -/
def Gimbal.frame (g : Gimbal α) (i : GimbalInput α) (nozzle : Nozzle α) (exit : V3 α) (thrust : α)
    (s : GimbalState α) : Push α × GimbalState α :=
  (g.push s.tilt nozzle exit thrust, g.next i s)

end AttitudeModel
