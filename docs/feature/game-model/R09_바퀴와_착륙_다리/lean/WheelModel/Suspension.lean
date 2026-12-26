module

public import WheelModel.Basic

/-! 게임이 프레임마다 다시 정하는 완충의 용수철과 감쇠. -/

@[expose] public section

namespace WheelModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type} [RoundNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 완충 부품의 값. -/
structure SuspensionPart (α : Type) where
  springRatio : α
  damperRatio : α
  boostRatio : α
  /-- 넘으면 게임이 세기 배수를 다시 정하는 하중(t). 0이면 다시 정하지 않는다. -/
  maximumLoad : α
  /-- 부품의 크기 배율을 곱하기 전의 이동 거리(m). -/
  configuredTravel : α
  /-- 이동 거리(m). -/
  travel : α
  /-- 충돌체의 중심이 부품의 기준점에서 아래로 내려간 길이(m). -/
  colliderDrop : α
  sharesLoad : Bool
  usesAutoBoost : Bool
  adjustsForHighGee : Bool

/-- 완충이 놓인 기체와 천체. -/
structure SuspensionSite (α : Type) where
  /-- 기체의 총질량(t). -/
  mass : α
  /-- 천체의 해수면 중력(G). -/
  surfaceGee : α
  /-- 기체에 걸린 중력 배수. -/
  gravityMultiplier : α
  /-- 모든 천체 가운데 가장 센 해수면 중력(G). -/
  strongestGee : α
  isLanded : Bool
  /-- 지면에 닿은 완충의 수. -/
  touching : Nat
  /-- 프레임의 길이(s). -/
  dt : α

/-- 게임이 완충마다 이어서 가지는 값. -/
structure SuspensionState (α : Type) where
  springTweak : α
  damperTweak : α
  isAutomatic : Bool
  isTweakSet : Bool
  autoBoost : α
  /-- 앞 프레임에 구한 용수철(kN/m). -/
  spring : α
  /-- 바퀴 충돌체에 넘긴 용수철(kN/m)과 감쇠(kN·s/m). -/
  passedSpring : α
  passedDamper : α

/-- 완충 하나가 나누어 받는 질량(t). -/
def SuspensionSite.loadShare (s : SuspensionSite α) : α :=
  let mass := if s.isLanded then roundTo 10 (s.mass * s.gravityMultiplier * s.surfaceGee) else s.mass
  let count : α := if s.touching = 0 then 1 else Num.ofNat s.touching
  greatest 0.5 (mass * (RoundNum.round (100 / count) / 100))

/-- `base ^ power`를 y라 할 때 1 / |1 − 2 / y|를 0.1 단위로 반올림한 배수. y가 0이면 0, 2이면 상한이다. -/
def boostCurve (base power : α) : α :=
  let y := Num.pow (clampBetween 0 2 base) (clampBetween 0.01 1 power)
  roundTo 10 (if OrderedNum.lt y 2 then clampBetween 0.01 10000000 (y / (2 - y)) else 10000000)

/-- 눌린 길이 `depth`(m)에서 게임이 읽는 눌린 비율. -/
def SuspensionPart.compression (p : SuspensionPart α) (depth : α) : α :=
  (depth - p.colliderDrop) / p.travel

/-- 눌린 비율에 따라 세지는 배수. -/
def SuspensionPart.boost (p : SuspensionPart α) (s : SuspensionSite α) (autoBoost depth : α) : α :=
  let compression := p.compression depth
  boostCurve
    (1 + clampBetween (-1) 0.5 (compression * boostCurve (s.surfaceGee * s.gravityMultiplier) 1))
    (p.boostRatio + autoBoost)

def SuspensionPart.nextAutoBoost (p : SuspensionPart α) (dt autoBoost depth : α) : α :=
  let compression := p.compression depth
  if !p.usesAutoBoost then 0
  else if OrderedNum.lt 0.8 compression then clampBetween 0.85 2 (autoBoost + 0.2 * dt)
  else if OrderedNum.lt compression 0.4 then greatest 0 (autoBoost - 0.2 * dt)
  else autoBoost

/-- 용수철과, 감쇠의 제곱근 안의 상한. -/
def strengthLimit (mass : α) : α := blend 5000 10000 (shareBetween 50 200 mass)

/-- 게임이 용수철에 쓰는 하중(t). -/
def SuspensionPart.sprungLoad (p : SuspensionPart α) (s : SuspensionSite α) (depth : α) : α :=
  if p.sharesLoad then s.loadShare else s.mass * p.compression depth

/-- 상한과 반올림을 거치기 전의 용수철(kN/m). -/
def SuspensionPart.rawSpring (p : SuspensionPart α) (s : SuspensionSite α)
    (springTweak autoBoost depth : α) : α :=
  springTweak * p.springRatio * p.sprungLoad s depth * p.boost s autoBoost depth

def SuspensionPart.isHighGee (p : SuspensionPart α) (s : SuspensionSite α) : Bool :=
  p.adjustsForHighGee && OrderedNum.lt 1.5 s.surfaceGee

/-- 상한과 반올림을 거치지 않고 고중력 배수만 곱한 용수철(kN/m). -/
def SuspensionPart.uncappedSpring (p : SuspensionPart α) (s : SuspensionSite α)
    (springTweak autoBoost depth : α) : α :=
  let raw := p.rawSpring s springTweak autoBoost depth
  if p.isHighGee s then raw * 3 else raw

/-- 상한으로 자른 용수철(kN/m). -/
def SuspensionPart.limitedSpring (p : SuspensionPart α) (s : SuspensionSite α)
    (springTweak autoBoost depth : α) : α :=
  clampBetween 0.01 (strengthLimit s.mass) (p.rawSpring s springTweak autoBoost depth)

/-- 게임이 구하는 용수철(kN/m). -/
def SuspensionPart.spring (p : SuspensionPart α) (s : SuspensionSite α)
    (springTweak autoBoost depth : α) : α :=
  let limited := p.limitedSpring s springTweak autoBoost depth
  greatest 0.1 (RoundNum.round (if p.isHighGee s then limited * 3 else limited))

/-- 게임이 구하는 감쇠(kN·s/m). -/
def SuspensionPart.damper (p : SuspensionPart α) (s : SuspensionSite α)
    (springTweak damperTweak autoBoost depth : α) : α :=
  let fudge := blend 1 15 (shareBetween 10 100 (s.mass * p.compression depth))
  let root := Num.sqrt (clampBetween 0.01 (strengthLimit s.mass)
    (p.limitedSpring s springTweak autoBoost depth * p.damperRatio * fudge))
  greatest 0.1 (RoundNum.round
    (if p.isHighGee s then root * damperTweak * 1.2 else root * damperTweak))

/-- 이 프레임에 게임이 세기 배수를 다시 정한다. -/
def SuspensionState.retunes (h : SuspensionState α) (p : SuspensionPart α) (s : SuspensionSite α)
    (depth : α) : Bool :=
  h.isAutomatic && (!h.isTweakSet ||
    (OrderedNum.lt 0 p.maximumLoad &&
      OrderedNum.lt p.maximumLoad (s.mass * p.compression depth)))

def retunedDamperTweak (s : SuspensionSite α) : α :=
  if OrderedNum.lt s.surfaceGee 1 then 1.1
  else roundTo 100 (blend 1 2 (shareBetween 1 s.strongestGee s.surfaceGee))

def SuspensionPart.retunedSpringTweak (p : SuspensionPart α) (previousSpring : α) : α :=
  roundTo 100
    (blend 1 3 (shareBetween 0 (p.maximumLoad * 2) (p.configuredTravel * previousSpring / 9.80665)))

/-- 넘긴 값 `passed`는 새 값 `next`와의 차이가 `threshold`보다 클 때만 바뀐다. -/
def passOver (threshold passed next : α) : α :=
  if OrderedNum.lt threshold (Num.abs (next - passed)) then next else passed

/-- 지면에 닿은 프레임 하나를 지난 뒤의 값. `depth`는 눌린 길이(m)다. -/
def SuspensionState.frame (h : SuspensionState α) (p : SuspensionPart α) (s : SuspensionSite α)
    (depth : α) : SuspensionState α :=
  let autoBoost := p.nextAutoBoost s.dt h.autoBoost depth
  let retunes := h.retunes p s depth
  let hasSpring := OrderedNum.lt 0 h.spring
  let damperTweak := if retunes then retunedDamperTweak s else h.damperTweak
  let springTweak := if retunes && hasSpring then p.retunedSpringTweak h.spring else h.springTweak
  let spring := p.spring s springTweak autoBoost depth
  let damper := p.damper s springTweak damperTweak autoBoost depth
  { springTweak, damperTweak, isAutomatic := h.isAutomatic
    isTweakSet := h.isTweakSet || (retunes && hasSpring)
    autoBoost, spring
    passedSpring := passOver 3 h.passedSpring spring
    passedDamper := passOver 1.05 h.passedDamper damper }

end WheelModel
