module

public import PropulsionModel

/-! 천체의 가림과 재진입 두절. 온도는 K, 공기 밀도는 kg/m³, 속도는 m/s다. -/

@[expose] public section

namespace CommModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-! ## 가림 -/

/-- 신호를 가리는 구. -/
structure Blocker (α : Type) where
  center : V3 α
  radius : α

/-- 천체가 신호를 가리는 구. `share`는 난이도의 가림 배수이고, 대기가 있는 천체와 없는 천체의 것이 다르다. -/
def bodyBlocker (center : V3 α) (bodyRadius share : α) : Blocker α := ⟨center, bodyRadius * share⟩

/-- 구가 두 곳 사이의 신호를 가린다. -/
def Blocker.blocks (ball : Blocker α) (a b : V3 α) : Bool :=
  let fromA := a - ball.center
  let fromB := b - ball.center
  let isNearerB := OrderedNum.lt (fromB.dot fromB) (fromA.dot fromA)
  let near := if isNearerB then fromB else fromA
  let far := if isNearerB then fromA else fromB
  let reach := far - near
  let inward := -(reach.dot near)
  let margin := near.dot near - ball.radius * ball.radius
  if OrderedNum.lt margin 0 then OrderedNum.lt 0 inward
  else OrderedNum.lt margin inward && OrderedNum.lt margin (inward * inward / reach.dot reach)

/-! ## 재진입 두절 -/

/-- 재진입하는 기체를 둘러싼 플라스마의 세기. 없으면 0이고 1을 넘을 수 있다. `isEnabled`는 난이도 설정 `plasmaBlackout`,
`isPhysical`은 기체를 불러왔고 물리가 켜져 있다는 뜻이며, `temperature`는 외부 온도, `speed`는 지면에 대한 속력이다. -/
def plasmaLevel (isEnabled isPhysical : Bool) (temperature density speed : α) : α :=
  let load := dynamicPressure density speed * speed
  if isEnabled && isPhysical && OrderedNum.lt 1100 temperature && OrderedNum.lt 0.00005 density &&
      OrderedNum.lt 500 load then
    (load - 500) / 2000
  else 0

/-- 플라스마에 싸인 기체가 링크의 세기에 곱하는 배수. `toOther`는 기체에서 상대까지, `velocity`는 지면에 대한 속도다. -/
def plasmaShare (plasma : α) (toOther velocity : V3 α) : α :=
  let along := (unit toOther).dot (unit velocity)
  let remaining := 1 - clampUnit ((along + 0.866) / 0.366) * plasma
  if OrderedNum.lt remaining 0.5 then 0 else least 1 ((remaining - 0.5) / 0.5)

end CommModel
