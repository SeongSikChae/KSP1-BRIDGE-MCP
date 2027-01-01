module

public import HeatModel

/-! 기체에 오는 햇빛, 천체의 그림자, 낮밤 비율. 길이는 m, 햇빛은 W/m², 시간은 s다. -/

@[expose] public section

namespace PowerModel

open OrbitModel AeroModel HeatModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-! ## 그림자 -/

/-- 기체에서 단위 방향 `sunward`로 그은 반직선에 천체가 걸린다. `toBody`는 기체에서 천체의 중심까지다. -/
def isBehind (bodyRadius : α) (toBody sunward : V3 α) : Bool :=
  let along := toBody.dot sunward
  OrderedNum.lt 0 along &&
    OrderedNum.lt (toBody.dot toBody - along * along) (bodyRadius * bodyRadius)

/-- 기체와 태양의 중심 사이를 천체가 가린다. `toSun`은 기체에서 태양의 중심까지다. -/
def isShaded (bodyRadius : α) (toBody toSun : V3 α) : Bool :=
  isBehind bodyRadius toBody (unit toSun) &&
    OrderedNum.lt (toBody.dot (unit toSun)) toSun.norm

/-! ## 햇빛 -/

structure Sun (α : Type) where
  /-- W. -/
  luminosity : α
  radius : α

/-- 공기에 막히기 전의 햇빛. 거리는 태양의 표면까지다. -/
def Sun.light (sun : Sun α) (toSun : V3 α) (isShaded : Bool) : α :=
  if isShaded then 0 else solarFlux sun.luminosity (toSun.norm - sun.radius)

/-- 공기를 지난 햇빛. 게임은 햇빛을 화면을 그릴 때 새로 구하고, 공기를 지난 비율 `share`는 물리 프레임마다 그 값에 거듭
곱한다. `frames`는 마지막으로 화면을 그린 뒤 지난 물리 프레임의 수다(1부터). -/
def airLight (light share : α) : Nat → α
  | 0 => light
  | frames + 1 => airLight light share frames * share

/-! ## 낮밤 비율 -/

/-- `v`를 단위 방향 `axis` 둘레로 45° 돌린 것. 축의 끝에서 내려다보아 시계 방향이고, `isReversed`이면 반대다. -/
def turnEighth (axis v : V3 α) (isReversed : Bool) : V3 α :=
  let half := Num.sqrt 0.5
  let side := axis.cross v
  half • v + (if isReversed then half else -half) • side + ((1 - half) * axis.dot v) • axis

/-- 낮밤 비율. `axis`는 천체의 북쪽 방향, `place`는 천체의 중심에서 기체까지, `toSun`은 기체에서 태양의 중심까지다.
`spinsBackward`는 게임의 자전 주기가 음수라는 뜻이다. -/
def dayRatio (axis place toSun : V3 α) (spinsBackward : Bool) : α :=
  let north := unit axis
  let up := unit place
  let sunward := unit toSun
  let sunCos := sunward.dot north
  let upCos := up.dot north
  let sine (c : α) := Num.sqrt (greatest 0 (1 - c * c))
  let middle := (1 + sunCos * upCos) * 0.5
  let swing := sine sunCos * sine upCos
  let now := (1 + sunward.dot (turnEighth north up spinsBackward)) * 0.5
  let low := middle - swing * 0.5
  if OrderedNum.lt 0.001 swing then (now - low) / swing else low + swing * 0.5

end PowerModel
