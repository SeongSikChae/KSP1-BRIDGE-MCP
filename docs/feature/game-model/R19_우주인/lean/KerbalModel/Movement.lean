module

public import WheelModel
public import DescentModel

/-! 걷기·뛰기·점프의 빠르기와 충격량, 넘어지고 일어나는 조건, 충돌로 죽는 조건. 충격량은 t·m/s다. -/

@[expose] public section

namespace KerbalModel

open OrbitModel AeroModel DescentModel WheelModel

/-- 우주인의 동작 상태. -/
inductive Posture
  /-- 땅에 서 있음 -/
  | standing
  /-- 걷거나 뛰거나 뛰어오르기를 준비함 -/
  | moving
  /-- 땅을 딛지 않고 떠 있음 -/
  | floating
  /-- 넘어짐 -/
  | stumbled
  /-- 반펼침인 낙하산에 매달림 -/
  | underSemiCanopy
  /-- 다 펴진 낙하산에 매달림 -/
  | underCanopy
  /-- 바깥 좌석에 앉음 -/
  | seated
  /-- 집게에 잡힘 -/
  | grabbed
  /-- 부품이나 땅의 턱에 손을 걸고 몸을 끌어올림 -/
  | clambering
  /-- 사다리, 헤엄처럼 이 모델이 더 나누지 않는 동작 -/
  | other
  deriving DecidableEq, Repr

variable {α : Type}

attribute [local instance] wholeLiteral decimalLiteral

/-! ## 걷기, 뛰기, 점프 -/

/-- 우주인 cfg의 빠르기(m/s)와, 걸을 수 있는 해수면 중력의 문턱(G). -/
structure Gait (α : Type) where
  walkSpeed : α
  strafeSpeed : α
  runSpeed : α
  boundSpeed : α
  minWalkingGee : α

inductive Stride
  | walk
  | run
  /-- 중력이 약한 천체에서 껑충껑충 뜀 -/
  | bound
  deriving DecidableEq, Repr

/-- 가려는 쪽. `along`과 `side`는 몸의 앞과 오른쪽 성분이다. -/
structure MoveInput (α : Type) where
  along : α
  side : α
  /-- 몸을 돌리지 않고 몸을 기준으로 움직이는 조종 방식. 아니면 가려는 쪽으로 몸을 돌려 앞으로 간다. -/
  isBodyRelative : Bool

section Speed

variable [OrderedNum α]

/-- 움직이는 걸음. `surfaceGee`는 천체의 해수면 중력(G)이다. -/
def Gait.stride (g : Gait α) (surfaceGee : α) (isRunHeld isPackOn : Bool) : Stride :=
  if !OrderedNum.lt g.minWalkingGee surfaceGee then .bound
  else if isRunHeld && !isPackOn then .run
  else .walk

def Gait.speedOf (g : Gait α) : Stride → α
  | .walk => g.walkSpeed
  | .run => g.runSpeed
  | .bound => g.boundSpeed

def Gait.targetSpeed (g : Gait α) (stride : Stride) (input : MoveInput α) : α :=
  let forward := clampUnit input.along
  let backward := clampUnit (-input.along)
  let sideways := clampUnit input.side + clampUnit (-input.side)
  if !input.isBodyRelative then g.speedOf stride
  else match stride with
    | .walk => g.walkSpeed * (forward + backward) + g.strafeSpeed * sideways
    | .run => g.runSpeed * forward + g.walkSpeed * backward + g.strafeSpeed * sideways
    | .bound => g.boundSpeed * (forward + backward) + g.strafeSpeed * sideways

/-- 점프의 충격량. `jumpForce`와 `forceScale`은 게임 `maxJumpForce`와 `massMultiplier`다. -/
def jumpImpulse (up forward : V3 α) (mass jumpForce forceScale targetSpeed : α) : V3 α :=
  (Num.pow (mass / 0.094) 0.5 * (jumpForce * forceScale)) • up +
    (targetSpeed * forceScale) • forward

/-- 껑충 뛰기 직전의 속도. `velocity`에서 몸의 위쪽(`up`, 길이 1) 성분을 0으로 한 것이다. -/
def boundStartVelocity (up velocity : V3 α) : V3 α := velocity - (velocity.dot up) • up

/-- 껑충 뛰며 수평으로 충격량을 주는 방향. 수평으로 움직이고 있으면 그쪽(길이 1)이고, 멈춰 있으면 가려는
쪽(`intended`, 길이 1)이다. -/
def boundHeading (up velocity intended : V3 α) : V3 α :=
  let level := boundStartVelocity up velocity
  if OrderedNum.lt 0 level.norm then unit level else intended

end Speed

/-- 중력이 약한 천체에서 한 번 뛰는 충격량. `heading`은 `boundHeading`이 정한 방향이다. -/
def boundImpulse [RoundNum α] (up heading : V3 α) (mass boundSpeed forceScale : α) : V3 α :=
  roundTo 100 (mass * 0.533) • up + (boundSpeed * forceScale) • heading

/-! ## 넘어짐과 죽음 -/

/-- 세게 부딪히면 넘어지는 동작 상태다. -/
def Posture.canStumble : Posture → Bool
  | .stumbled | .grabbed | .clambering => false
  | _ => true

/-- 우주인 cfg의 넘어짐과 충돌의 값. 속력은 m/s다. -/
structure Toughness (α : Type) where
  stumbleSpeed : α
  recoverSpeed : α
  /-- 넘어진 뒤 다시 부딪힌 우주인이 공중에서 일어나려면 그 충돌 뒤에 지나야 하는 시간(s). -/
  recoverTime : α
  crashTolerance : α

/-- 넘어져 있는 우주인. -/
structure Fallen (α : Type) where
  speed : α
  /-- 넘어진 뒤 지난 시간(s). -/
  sinceStumble : α
  /-- 넘어진 뒤 마지막으로 부딪히고 지난 시간(s). 다시 부딪히지 않았으면 `none`이다. -/
  sinceCollision : Option α
  isLandedOrSplashed : Bool
  /-- 플레이어가 조종하는 기체다. -/
  isActive : Bool
  hasMoveInput : Bool

variable [OrderedNum α]

def Toughness.stumblesOnImpact (t : Toughness α) (posture : Posture) (i : Impact α) : Bool :=
  posture.canStumble && OrderedNum.lt t.stumbleSpeed i.speed

/-- 떠 있거나 낙하산에 매달려 있다가 땅을 디디며 넘어진다. `speed`는 그때의 속력, `headward`는 몸의 위쪽과
몸에서 닿은 점으로 가는 방향(둘 다 길이 1)의 내적이다. -/
def Toughness.stumblesOnLanding (t : Toughness α) (speed headward : α) : Bool :=
  OrderedNum.lt t.stumbleSpeed speed || OrderedNum.lt 0.9 headward

/-- 떠 있다가 땅을 딛지 않고 물에 닿으며 넘어진다. `speed`는 그때의 속력이다. 낙하산에 매달려 있는 동안 물에 닿는
것은 이 판정의 대상이 아니며, 그때는 넘어지지 않는다. -/
def Toughness.stumblesOnSplash (t : Toughness α) (speed : α) : Bool :=
  !OrderedNum.lt speed t.stumbleSpeed

def Toughness.recovers (t : Toughness α) (f : Fallen α) : Bool :=
  (OrderedNum.lt f.speed t.recoverSpeed ||
    (!f.isLandedOrSplashed &&
      f.sinceCollision.all fun elapsed => OrderedNum.lt t.recoverTime elapsed)) &&
  (!f.isActive || f.hasMoveInput) && OrderedNum.lt 0.2 f.sinceStumble

/-- 충돌로 죽는다. 게임이 충돌을 보는 때의 판정이다. -/
def Toughness.dies (t : Toughness α) (i : Impact α) : Bool := i.breaks t.crashTolerance

end KerbalModel
