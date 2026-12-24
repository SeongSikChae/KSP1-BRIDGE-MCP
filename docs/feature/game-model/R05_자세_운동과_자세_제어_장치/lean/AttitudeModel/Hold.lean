module

public import AttitudeModel.Sas

/-! SAS가 붙잡은 기체의 한 축. 다른 축은 돌지 않고, 미리 멈추는 동작과 다시 붙잡는 동작은 없는 것으로 한다. -/

@[expose] public section

namespace AttitudeModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type} [AngleNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 따라가는 장치 하나로 한 축을 붙잡는 SAS. -/
structure AxisHold (α : Type) where
  gains : AxisGains α
  /-- 이득에 곱하는 배율. -/
  tuning : α
  /-- 출력을 자르는 한계에 곱하는 배율. -/
  widening : α
  /-- 장치가 입력 1을 다 따라갔을 때의 각가속도(rad/s²). -/
  authority : α
  /-- 장치가 1초에 입력을 따라가는 비율. -/
  responseSpeed : α
  /-- 장치가 정한 회전력이 다음 프레임에 걸린다. 짐벌이 그렇다. -/
  isDelayed : Bool
  /-- 프레임의 길이(s). -/
  dt : α

structure AxisState (α : Type) where
  /-- 장치가 따라간 입력. -/
  held : α
  /-- 각속도(rad/s). -/
  rate : α
  /-- 붙잡은 자세에서 벗어난 각도(rad). -/
  angle : α
  /-- 앞 프레임의 오차(rad). -/
  lastError : α

/-- 한 물리 프레임. 입력이 양수이면 장치는 각속도를 음의 쪽으로 바꾼다. -/
def AxisHold.next (h : AxisHold α) (s : AxisState α) : AxisState α :=
  let input := clampTo 1 (h.gains.response h.tuning h.widening h.dt s.lastError s.angle)
  let held := blend s.held input (h.responseSpeed * h.dt)
  let rate := s.rate - h.authority * (if h.isDelayed then s.held else held) * h.dt
  ⟨held, rate, s.angle + rate * h.dt, s.angle⟩

end AttitudeModel
