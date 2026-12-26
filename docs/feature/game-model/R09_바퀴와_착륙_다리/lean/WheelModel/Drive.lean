module

public import WheelModel.Tire

/-! 바퀴의 모터, 제동, 조향. -/

@[expose] public section

namespace WheelModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type} [RoundNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-! ## 모터 -/

/-- 모터 부품의 값과 플레이어가 고른 설정. -/
structure Motor (α : Type) where
  /-- 부품에 적힌 반지름으로 구한 바퀴 둘레의 속력(m/s)에 대한 최대 회전력(kN·m). -/
  torqueCurve : List (Key α)
  tractionControl : α
  isAutomatic : Bool
  /-- 자동이 아닐 때 플레이어가 고른 출력 제한(%). -/
  driveLimiter : α

/-- 프레임 하나에 모터가 읽는 값. -/
structure MotorDrive (α : Type) where
  /-- 앞으로 미는 입력. −1과 1 사이다. -/
  input : α
  /-- 바퀴의 각속도(rad/s)와, 부품에 적힌 반지름(m). 부품의 크기 배율을 곱하기 전의 값이라 실제 바퀴의 반지름과 다를 수
  있다. -/
  spin : α
  radius : α
  /-- 부품에 적힌 반지름으로 구한, 바퀴가 앞뒤로 미끄러지는 속력(m/s). -/
  forwardSlip : α
  dt : α
  surfaceGee : α
  /-- 필요한 자원 가운데 받은 비율. 0.1 이하이면 모터가 멈춘다. -/
  resourceShare : α

/-- 이 속력에서 낼 수 있는 가장 큰 회전력(kN·m). -/
def Motor.maxTorque (m : Motor α) (d : MotorDrive α) : α :=
  roundTo 100 (evaluate m.torqueCurve (Num.abs (d.spin * d.radius)))

/-- 최대 회전력에 곱하는 비율. -/
def Motor.throttle (m : Motor α) (d : MotorDrive α) : α :=
  let input := clampBetween (-1) 1 d.input
  let (traction, limiter) :=
    if m.isAutomatic then
      (1 - Num.abs (d.forwardSlip * d.dt * m.tractionControl),
        blend 1 d.surfaceGee (m.tractionControl / 2) * 100)
    else (1, m.driveLimiter)
  let share := if OrderedNum.lt 0.1 d.resourceShare then d.resourceShare else 0
  input * traction * (limiter * 0.01) * share

/-- 모터의 반응이 끝난 뒤 바퀴에 주는 회전력(kN·m). -/
def Motor.torque (m : Motor α) (d : MotorDrive α) : α := m.throttle d * m.maxTorque d

/-! ## 제동 -/

/-- 제동 부품의 값과 플레이어가 고른 세기. -/
structure Brake (α : Type) where
  /-- 가장 큰 제동 회전력(kN·m). -/
  maxTorque : α
  /-- 1초에 따라가는 제동 상태. -/
  response : α
  /-- 플레이어가 고른 제동 세기(%). -/
  strength : α

/-- 제동 상태가 다가가는 값. `spin`은 바퀴의 각속도(rad/s)다. -/
def Brake.goal (b : Brake α) (input surfaceGee spin : α) : α :=
  input * (b.strength * 0.01) * least 1 (blend 1 surfaceGee (Num.abs spin))

/-- 프레임 하나 뒤의 제동 상태. -/
def Brake.nextState (b : Brake α) (state goal dt : α) : α :=
  moveToward state goal ((if isSame goal 0 then 100 else b.response) * dt)

/-- 제동 상태가 `state`일 때의 제동 회전력(kN·m). -/
def Brake.torque (b : Brake α) (state : α) : α :=
  if OrderedNum.lt state 1 then state * b.maxTorque else state * 1000

/-- 제동하는 바퀴. -/
structure BrakingWheel (α : Type) where
  /-- 마찰 곡선. 게임이 비율에 곱하는 배수까지 곱한 것이다. -/
  tire : Tire α
  /-- 타이어의 마찰을 정하는 하중(kN). -/
  load : α
  /-- 제동 회전력(kN·m). -/
  torque : α
  /-- 실제 바퀴의 반지름(m). -/
  radius : α

/-- 바퀴의 마찰이 기체를 늦추는 힘의 상한(kN). -/
def BrakingWheel.forceLimit (w : BrakingWheel α) : α :=
  least (w.torque / w.radius) (w.tire.peak.grip * w.load)

/-- 질량이 `mass`(t)인 기체를 바퀴들의 제동이 늦추는 가속도의 상한(m/s²). -/
def brakingLimit (wheels : List (BrakingWheel α)) (mass : α) : α :=
  total (wheels.map BrakingWheel.forceLimit) / mass

/-- 바퀴가 미끄러지지 않을 때 기체를 늦추는 힘(kN). `share`는 제동 회전력 / 반지름 가운데 지면에 전해지는 비율이다. -/
def BrakingWheel.rollingForce (w : BrakingWheel α) (share : α) : α := w.torque / w.radius * share

/-- 모든 바퀴가 미끄러지지 않을 때 질량이 `mass`(t)인 기체를 제동이 늦추는 가속도(m/s²). -/
def rollingBraking (wheels : List (BrakingWheel α)) (share mass : α) : α :=
  total (wheels.map fun w => w.rollingForce share) / mass

/-- 늘 가속도 `limit`(m/s²)으로 늦출 때 속력 `speed`(m/s)에서 멈출 때까지 가는 거리(m). -/
def stoppingDistance (limit speed : α) : α := speed * speed / (2 * limit)

/-! ## 조향 -/

/-- 조향 부품의 값과 플레이어가 고른 각. -/
structure Steering (α : Type) where
  /-- 플레이어가 고른 가장 큰 각(°). -/
  angle : α
  /-- 속력(m/s)에 대한 각의 비율. 없는 부품도 있다. -/
  angleCurve : Option (List (Key α))
  isAutomatic : Bool

/-- 앞으로 가는 속력이 `forwardSpeed`(m/s)일 때 꺾을 수 있는 가장 큰 각(°). `sidewaysSlip`은 물리 엔진이 내는 바퀴의
옆 미끄러짐이다. -/
def Steering.maxAngle (s : Steering α) (forwardSpeed sidewaysSlip : α) : α :=
  if s.isAutomatic then
    let speed := Num.abs forwardSpeed * (1 - sidewaysSlip)
    roundTo 100 (s.angle * match s.angleCurve with
      | some keys => clampUnit (evaluate keys speed)
      | none => 1)
  else s.angle

end WheelModel
