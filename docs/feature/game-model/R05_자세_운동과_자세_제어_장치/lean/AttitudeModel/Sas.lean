module

public import AttitudeModel.Motion

/-! SAS가 자세의 오차를 조종 입력으로 바꾸는 식. 벡터의 `x`, `y`, `z`는 피치, 롤, 요이고 각도는 rad다. -/

@[expose] public section

namespace AttitudeModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type} [AngleNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-! ## 오차에서 입력으로 -/

/-- 한 축의 이득. 게임은 적분항의 이득을 0으로 둔다. -/
structure AxisGains (α : Type) where
  proportional : α
  derivative : α
  /-- 이 값의 출력이 입력 1이다. -/
  bound : α

def pitchYawGains : AxisGains α := ⟨15000, 2000, 1500⟩
def rollGains : AxisGains α := ⟨9000, 600, 2000⟩

/-- 한 축의 입력. `tuning`은 이득에 곱하는 배율, `widening`은 출력을 자르는 한계에 곱하는 배율이다. -/
def AxisGains.response (k : AxisGains α) (tuning widening dt lastError error : α) : α :=
  let output := k.proportional * tuning * error + k.derivative * tuning * ((error - lastError) / dt)
  clampTo (k.bound * widening) output / k.bound

/-- 최대 각가속도(rad/s²)에서 정한, 이득에 곱하는 배율. -/
def tuningFor (acceleration : α) : α :=
  let raw :=
    if !OrderedNum.lt 0 acceleration then 10
    else if !OrderedNum.lt 0.1 acceleration then 10 - 90 * acceleration
    else if !OrderedNum.lt 10 acceleration then 1
    else if !OrderedNum.lt 50 acceleration then 1.1667 - 0.0167 * acceleration
    else 0.5
  greatest 0.5 (least 10 raw)

/-! ## 오차 -/

def fullTurn : α := 2 * Num.pi

/-- Unity가 오일러 각에 한 바퀴를 더하지 않는 가장 작은 각도(rad). -/
def leastEulerAngle : α := -0.0001

/-- Unity의 오일러 각이 갖는 범위(`leastEulerAngle`부터 한 바퀴)로 옮긴 각도. −π와 π 사이의 각도를 받는다. -/
def eulerAngle (angle : α) : α :=
  if OrderedNum.lt angle leastEulerAngle then angle + fullTurn else angle

/-- π보다 큰 각도를 음수로 옮긴 것. -/
def signedAngle (angle : α) : α := if OrderedNum.lt Num.pi angle then angle - fullTurn else angle

/-- 붙잡은 자세 `locked`에서 지금 자세 `now`까지의 회전을 `z`, `x`, `y`축의 차례로 나눈 각도(`eulerAngle`의 범위).
두 자세는 돌지 않는 좌표에서 본 기체의 좌표축이다. -/
def lockedError (locked now : Axes α) : V3 α :=
  let right := locked.toPart now.right
  let up := locked.toPart now.up
  let forward := locked.toPart now.forward
  onAxes eulerAngle
    ⟨AngleNum.atan2 (-forward.y) (Num.sqrt (right.y * right.y + up.y * up.y)),
      AngleNum.atan2 forward.x forward.z, AngleNum.atan2 right.y up.y⟩

/-- 기체의 앞을 `direction`(돌지 않는 좌표)으로 돌리려 할 때의 피치와 요의 오차(−π~π). 롤은 0이다. -/
def directionError (now : Axes α) (direction : V3 α) : V3 α :=
  let seen := now.toPart direction
  ⟨-(signedAngle (Num.pi / 2 - AngleNum.atan2 seen.y seen.z)), 0, AngleNum.atan2 seen.x seen.y⟩

/-! ## 한 물리 프레임 -/

/-- SAS가 지키는 것. -/
inductive SasGoal (α : Type) where
  /-- 붙잡은 자세. -/
  | attitude
  /-- 기체의 앞이 향할 방향(길이 1, 돌지 않는 좌표). 롤은 붙잡은 자세를 지킨다. -/
  | direction (v : V3 α)

structure SasInput (α : Type) where
  goal : SasGoal α
  attitude : Axes α
  /-- 각속도(rad/s). -/
  spin : V3 α
  /-- 앞 프레임의 회전력 어림과 지금의 관성에서 정한 축마다의 최대 각가속도(rad/s²). -/
  maxAcceleration : V3 α
  /-- 플레이어의 조종 입력. -/
  pilot : V3 α
  /-- 플레이어가 그 축의 키를 누르고 있거나 스틱을 기울이고 있다. -/
  isPilotOn : V3 Bool
  /-- 물리 시간 가속의 배율. -/
  warp : α
  /-- 프레임의 길이(s). -/
  dt : α

structure SasState (α : Type) where
  /-- 붙잡은 자세. -/
  locked : Axes α
  /-- 앞 프레임의 자세. -/
  last : Axes α
  /-- 축마다의 앞 프레임 오차. -/
  lastError : V3 α
  /-- 기체에 준 입력. -/
  response : V3 α
  /-- 축마다 1에서 0.1까지 줄어드는, 잔 흔들림이 이어진 정도. -/
  calm : V3 α
  /-- 잔 흔들림이 이어져 자세를 다시 붙잡았고, 그 뒤로 계속 잔잔하다. -/
  isRelocked : Bool
  /-- 앞 프레임에 빠르게 돌아 회전만 줄였거나, 플레이어의 입력이 SAS의 입력을 대신했다. -/
  isYielding : Bool
  /-- 한 축만 잊는 동작이 끝날 때까지 남은 프레임. 플레이어의 입력이 SAS의 입력을 대신하면 20이 된다. -/
  cooldown : Nat

/-- 한 번도 켜지 않은 SAS. -/
def SasState.unused : SasState α where
  locked := baseAxes
  last := baseAxes
  lastError := zeroVector
  response := zeroVector
  calm := ⟨1, 1, 1⟩
  isRelocked := false
  isYielding := false
  cooldown := 20

/-- 자세 `attitude`에서 SAS를 켜거나 지킬 것을 바꾼 때의 상태. 나머지는 앞서 켜져 있던 때의 것이 남는다. -/
def SasState.engage (s : SasState α) (attitude : Axes α) : SasState α :=
  { s with locked := attitude, lastError := zeroVector }

/-- 게임이 보는 부호(음수, 0, 양수)가 다르다. -/
def isOpposed (a b : α) : Bool :=
  OrderedNum.lt a 0 != OrderedNum.lt b 0 || OrderedNum.lt 0 a != OrderedNum.lt 0 b

/-- 미리 멈추는 동작. 오차 쪽으로 돌고 있을 때, 오차가 멈추는 데 드는 시간 × 각속도보다 작으면 오차의 부호를 뒤집고, 그
두 배보다 작으면 오차를 0으로 한다. 둘 다 앞 프레임 오차를 0으로 한다. 답은 오차와 앞 프레임 오차다. -/
def coast (dt spin acceleration error lastError : α) : α × α :=
  let stopping := Num.abs (dt + spin / acceleration) * Num.abs spin
  if !isOpposed error spin then (error, lastError)
  else if OrderedNum.lt (Num.abs error) stopping then (-error, 0)
  else if OrderedNum.lt (Num.abs error) (2 * stopping) then (0, 0)
  else (error, lastError)

/-- 입력과 오차가 작으면 프레임마다 0.005씩 0.1까지 줄고, 아니면 0.1씩 1까지 는다. -/
def nextCalm (response error calm : α) : α :=
  if OrderedNum.lt (Num.abs response) 0.02 && OrderedNum.lt error 0.1 then
    greatest 0.1 (calm - 0.005)
  else least 1 (calm + 0.1)

/-- 플레이어의 입력이 SAS의 입력을 대신한다: 플레이어가 그 축을 조종하고, 부호가 다르거나 더 크다. -/
def isOverridden (isPilotOn : Bool) (pilot response : α) : Bool :=
  isPilotOn && if OrderedNum.lt pilot 0 then OrderedNum.lt pilot response
    else OrderedNum.lt 0 pilot && OrderedNum.lt response pilot

/-- 이보다 빠르게 도는 축이 있으면 회전만 줄인다(rad/s). -/
def brakingSpin : α := 0.1

structure SasFrame (α : Type) where
  state : SasState α
  /-- 기체의 조종 입력. -/
  control : V3 α
  /-- 이 프레임에 게임이 모든 부품의 각속도를 0으로 한다. 기체에 남는 각속도는 `spinAfterStop`이다. -/
  stopsPartSpin : Bool

/-- 이 프레임의 오차(미리 멈추는 동작까지)와, 앞 프레임 오차. -/
def SasState.errorIn (s : SasState α) (i : SasInput α) : V3 α × V3 α :=
  let held := lockedError s.locked i.attitude
  let (raw, coasts) := match i.goal with
    | .attitude => (held, !s.isYielding)
    | .direction v =>
      let e := directionError i.attitude v
      (⟨e.x, held.y, e.z⟩, true)
  if coasts then
    let x := coast i.dt i.spin.x i.maxAcceleration.x raw.x s.lastError.x
    let z := coast i.dt i.spin.z i.maxAcceleration.z raw.z s.lastError.z
    (⟨signedAngle x.1, signedAngle raw.y, signedAngle z.1⟩, ⟨x.2, s.lastError.y, z.2⟩)
  else (onAxes signedAngle raw, s.lastError)

/-- 축마다의 이득으로 구한 입력. -/
def sasResponse (i : SasInput α) (calm lastError error : V3 α) : V3 α :=
  let along (k : AxisGains α) (acceleration calm lastError error : α) :=
    k.response (tuningFor acceleration / i.warp) (i.warp / calm) i.dt lastError error
  ⟨along pitchYawGains i.maxAcceleration.x calm.x lastError.x error.x,
    along rollGains i.maxAcceleration.y calm.y lastError.y error.y,
    along pitchYawGains i.maxAcceleration.z calm.z lastError.z error.z⟩

/-- 입력을 정한 뒤, 플레이어의 입력과 각속도에 따라 다음 프레임이 지킬 자세를 다시 정한다. `error`는 이 프레임의
오차이고 `s`는 입력을 정할 때까지의 상태다. -/
def SasState.settle (s : SasState α) (i : SasInput α) (error : V3 α) : SasState α :=
  let isLocked := match i.goal with
    | .attitude => true
    | .direction _ => false
  let taken : V3 Bool := ⟨isOverridden i.isPilotOn.x i.pilot.x s.response.x,
    isOverridden i.isPilotOn.y i.pilot.y s.response.y,
    isOverridden i.isPilotOn.z i.pilot.z s.response.z⟩
  let isTaken := taken.x || taken.y || taken.z
  let cooldown := if isTaken then 20 else s.cooldown - 1
  let isFast (spin : α) := OrderedNum.lt brakingSpin (Num.abs spin)
  let fast : V3 Bool := ⟨isFast i.spin.x, isFast i.spin.y, isFast i.spin.z⟩
  let isBraking := fast.x || fast.y || fast.z
  let forgets : V3 Bool := ⟨fast.x && isLocked, fast.y, fast.z && isLocked⟩
  let forgetsAll := cooldown == 0 && (forgets.x || forgets.y || forgets.z)
  let kept (isTaken forgets : Bool) (error : α) := if isTaken || forgets || forgetsAll then 0 else error
  { s with
    locked := if isBraking then s.last else if isTaken then i.attitude else s.locked
    last := i.attitude
    lastError := ⟨kept taken.x forgets.x error.x, kept taken.y forgets.y error.y,
      kept taken.z forgets.z error.z⟩
    response := ⟨clampTo 1 (if taken.x then i.pilot.x else s.response.x),
      clampTo 1 (if taken.y then i.pilot.y else s.response.y),
      clampTo 1 (if taken.z then i.pilot.z else s.response.z)⟩
    isYielding := isBraking || isTaken
    cooldown := cooldown }

/-- SAS의 한 물리 프레임. -/
def SasState.frame (s : SasState α) (i : SasInput α) : SasFrame α :=
  let (error, lastError) := s.errorIn i
  let calm : V3 α := ⟨nextCalm s.response.x error.x s.calm.x, nextCalm s.response.y error.y s.calm.y,
    nextCalm s.response.z error.z s.calm.z⟩
  let isLow (c : α) := !OrderedNum.lt 0.1 c
  let isCalm := isLow calm.x && isLow calm.y && isLow calm.z
  let relocks := isCalm && !s.isRelocked
  let next := { s with
    locked := if relocks then i.attitude else s.locked
    response := sasResponse i calm (if relocks then zeroVector else lastError) error
    calm := calm
    isRelocked := isCalm }.settle i error
  ⟨next, next.response, relocks⟩

end AttitudeModel
