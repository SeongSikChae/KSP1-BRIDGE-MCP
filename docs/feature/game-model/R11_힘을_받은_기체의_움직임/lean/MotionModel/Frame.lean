module

public import CouplingModel.Merge

/-! 물리 프레임마다 바뀌는 속도와 위치, 자전 좌표계, 공기가 없는 곳에서 궤도로 옮기는 처리, 중력 완화. -/

@[expose] public section

namespace MotionModel

open OrbitModel AeroModel PropulsionModel AttitudeModel CouplingModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-! ## 가속도로 움직이는 프레임 -/

/-- 길이 `dt`인 물리 프레임 하나. 위치는 새 속도로 옮긴다. -/
def frameStep (dt : α) (a : V3 α) (s : State α) : State α :=
  let v := s.v + dt • a
  ⟨s.r + dt • v, v⟩

/-- `n`번째(0부터) 프레임의 길이가 `dt n`, 가속도가 `a n`일 때 `n`프레임 뒤의 위치와 속도. 가속도는 그 프레임을 시작할
때의 위치와 속도로 정한다. -/
def framePath (dt : Nat → α) (a : Nat → State α → V3 α) (s : State α) : Nat → State α
  | 0 => s
  | n + 1 => frameStep (dt n) (a n (framePath dt a s n)) (framePath dt a s n)

/-- 시각 `start`에서 `n`프레임이 지난 시각. -/
def frameTime (start : α) (dt : Nat → α) : Nat → α
  | 0 => start
  | n + 1 => frameTime start dt n + dt n

/-! ## 자전 좌표계 -/

/-- 게임이 힘과 따로 부품에 주는 가속도. `share`는 중력 완화 동안의 비율이고 평소에는 1이다. -/
def fallAcceleration (share mu : α) (omega : V3 α) (isRotating : Bool) (s : State α) : V3 α :=
  share • (if isRotating then rotatingAcceleration mu omega s else gravity mu s.r)

/-- Kerbin과 Mun에서 자전 좌표계를 쓰기 시작하는 고도(m). -/
def rotatingFrameHeight : α := 100000

/-- 활성 기체의 고도가 `altitude`일 때 자전 좌표계를 쓰는지. `isRotating`은 앞 프레임에 쓰고 있었는지다. -/
def usesRotatingFrame (bodyRotates : Bool) (height altitude : α) (isRotating : Bool) : Bool :=
  if !bodyRotates then isRotating
  else if OrderedNum.lt altitude height then true
  else if OrderedNum.lt height altitude then false
  else isRotating

/-- 좌표계를 `before`에서 `after`로 바꾼 뒤의 속도. `place`는 그 기체의 기준 부품의 자리이고, 게임은 거기서 구한 값
하나를 기체의 모든 부품에 쓴다. -/
def velocityAcrossFrames (omega place : V3 α) (before after : Bool) (v : V3 α) : V3 α :=
  if before == after then v
  else if after then v - omega.cross place
  else v + omega.cross place

/-- 쓰고 있는 좌표계의 위치와 속도에서 구한, 돌지 않는 좌표계에서 본 속도. -/
def inertialVelocity (omega : V3 α) (isRotating : Bool) (s : State α) : V3 α :=
  if isRotating then s.v + omega.cross s.r else s.v

/-! ## 궤도로 옮기는 프레임 -/

/-- 게임이 중력을 가속도로 주는 대신 기체를 궤도로 옮길지 정하는 데 보는 것. -/
structure OrbitCheck (α : Type) where
  /-- 게임 설정 `ORBIT_DRIFT_COMPENSATION`. -/
  isEnabled : Bool
  isOnRails : Bool
  isLandedOrSplashed : Bool
  /-- 기준 천체가 앞 프레임과 같다. -/
  hasSameBody : Bool
  /-- 기체 자리의 기압(kPa). -/
  pressure : α
  altitude : α
  /-- 천체에 대기가 있으면 대기 상한의 고도(m). -/
  airTop : Option α
  /-- 프레임을 시작할 때의 위치와 속도. -/
  now : State α
  /-- 그 위치와 속도로 정한 궤도에서 게임이 다시 구한 위치와 속도. -/
  recomputed : State α

/-- 끝수를 뺀, 게임이 다시 구한 위치와 속도. 자전 좌표계를 쓸 때 앞 프레임 뒤에 화면이 그려지지 않았으면, 게임은 궤도를 새
프레임의 좌표축으로 정하고 앞 프레임의 좌표축으로 다시 구해 한 프레임 동안 돈 만큼 어긋난다. `w`는 자전 각속도다. -/
def recomputedState (isRotating wasDrawn : Bool) (w dt : α) (s : State α) : State α :=
  if isRotating && !wasDrawn then ⟨rotateInto w (-dt) s.r, rotateInto w (-dt) s.v⟩ else s

/-- 오차를 볼 상태인지. -/
def OrbitCheck.isEligible (c : OrbitCheck α) : Bool :=
  c.isEnabled && !c.isOnRails && !c.isLandedOrSplashed && c.hasSameBody &&
    !OrderedNum.lt 0 c.pressure && !OrderedNum.lt c.pressure 0 &&
    (match c.airTop with
      | some top => OrderedNum.lt top c.altitude
      | none => true) &&
    OrderedNum.lt c.now.r.norm 400000000

/-- 벡터 길이의 제곱. -/
def lengthSquared (v : V3 α) : α := v.dot v

/-- 다시 구한 위치와 속도가 지금 것과 0.00001 m, 0.00001 m/s보다 가까운지. -/
def OrbitCheck.isAccurate (c : OrbitCheck α) : Bool :=
  OrderedNum.lt (lengthSquared (c.recomputed.r - c.now.r)) 0.0000000001 &&
    OrderedNum.lt (lengthSquared (c.recomputed.v - c.now.v)) 0.0000000001

/-- 이 프레임에 궤도로 옮기는지와, 다음 프레임에 남는 기다릴 프레임 수. 처음의 `waiting`은 0이다. -/
def OrbitCheck.decide (c : OrbitCheck α) (waiting : Nat) : Bool × Nat :=
  if !c.isEligible then (false, waiting)
  else if !c.isAccurate then (false, 5)
  else if waiting = 0 then (true, 0)
  else (false, waiting - 1)

/-- 프레임마다(0부터) 궤도로 옮기는지와, 그 뒤에 남는 기다릴 프레임 수. -/
def carryDecisions (check : Nat → OrbitCheck α) : Nat → Bool × Nat
  | 0 => (check 0).decide 0
  | n + 1 => (check (n + 1)).decide (carryDecisions check n).2

/-- 궤도로 옮기는 프레임 하나. `onOrbit`은 이 프레임을 시작할 때의 위치와 속도로 정한 궤도에서 이 프레임이 끝나는 시각의
위치와 속도이고, 쓰고 있는 좌표계의 그 시각의 것이다. `a`는 힘을 질량으로 나눈 것이고 중력은 들지 않는다. `share`는 중력
완화 동안의 비율이다. -/
def carriedStep (share dt : α) (onOrbit : State α) (a : V3 α) (s : State α) : State α :=
  ⟨s.r + dt • s.v + share • (onOrbit.r - s.r - dt • s.v) + (dt * dt) • a,
    s.v + share • (onOrbit.v - s.v) + dt • a⟩

/-! ## 중력 완화 -/

/-- 땅이나 물에서 레일에 있던 기체가 물리로 바뀌어 중력 완화를 시작하는 프레임인지. `isEnabled`는 게임 설정
`PHYSICS_EASE`다. 도킹한 뒤의 완화는 이 조건과 상관없이 시작한다. -/
def startsEasing (isEnabled isEasing wasLandedOnRails isPhysical : Bool) : Bool :=
  isEnabled && !isEasing && wasLandedOnRails && isPhysical

/-- 중력 완화를 시작한 프레임을 1로 센 번호에서 정한, 중력을 받는 비율. 완화하지 않으면 `none`이다. -/
def fallShare (easingFrame : Option Nat) : α :=
  match easingFrame with
  | some frame => gravityShare frame
  | none => 1

/-! ## 공력에 쓰는 속도 -/

/-- 게임이 마하수와 기체의 동압에 쓰는 속도: `frame`번째(0부터) 물리 프레임까지 최근 10프레임의 평균. 한 프레임에
속도가 1000 m/s² × 프레임 시간보다 많이 바뀌지 않고, 물리 계산을 시작한 지 10프레임이 지난 뒤의 것이다. -/
def airflowVelocity (velocity : Nat → V3 α) (frame : Nat) : V3 α :=
  (1 / 10 : α) • sumVectors ((List.range 10).map fun ago =>
    if ago ≤ frame then velocity (frame - ago) else zeroVector)

end MotionModel
