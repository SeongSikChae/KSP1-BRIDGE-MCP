module

public import AttitudeModel.Motion

/-! 리액션 휠. 회전력과 입력의 `x`, `y`, `z`는 피치, 롤, 요다. -/

@[expose] public section

namespace AttitudeModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 플레이어가 정하는, 휠이 따르는 입력. -/
inductive WheelMode where
  | normal
  | sasOnly
  | pilotOnly
  deriving DecidableEq

structure Wheel (α : Type) where
  /-- 축마다의 가장 큰 회전력(kN·m). -/
  torque : V3 α
  /-- 1초에 입력을 따라가는 비율(게임 `torqueResponseSpeed`). -/
  responseSpeed : α

/-- 한 물리 프레임 동안 휠이 받는 것. -/
structure WheelInput (α : Type) where
  isOn : Bool
  mode : WheelMode
  /-- 회전력 제한(0~1). -/
  limit : α
  isSasOn : Bool
  /-- 전력을 필요한 양의 90% 이상 받는다. -/
  hasPower : Bool
  /-- 플레이어와 SAS의 입력을 합친 기체의 조종 입력. -/
  control : V3 α
  /-- 플레이어의 조종 입력. 조종하고 있지 않은 기체에서는 0이다. -/
  pilot : V3 α
  /-- 프레임의 길이(s). -/
  dt : α

/-- 휠이 따라가려는 회전력. -/
def Wheel.target (w : Wheel α) (i : WheelInput α) : V3 α :=
  let command := match i.mode with
    | .normal => i.control
    | .sasOnly => i.control - i.pilot
    | .pilotOnly => i.pilot
  i.limit • onAxes₂ (· * ·) command w.torque

structure WheelFrame (α : Type) where
  /-- 따라가던 회전력. -/
  held : V3 α
  /-- 기체에 거는 회전력(kN·m). -/
  torque : V3 α

/-- 한 물리 프레임. `held`는 앞 프레임까지 따라간 회전력이다. -/
def Wheel.frame (w : Wheel α) (i : WheelInput α) (held : V3 α) : WheelFrame α :=
  if !i.isOn || (i.mode == .sasOnly && !i.isSasOn) then ⟨held, zeroVector⟩
  else
    let next := onAxes₂ (fun now goal => blend now goal (w.responseSpeed * i.dt)) held (w.target i)
    let used := (Num.abs i.control.x + Num.abs i.control.y + Num.abs i.control.z) * i.limit
    ⟨next, if OrderedNum.lt 0 used && i.hasPower then (-1 : α) • next else zeroVector⟩

end AttitudeModel
