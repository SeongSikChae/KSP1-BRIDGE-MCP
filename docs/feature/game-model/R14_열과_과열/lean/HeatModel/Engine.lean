module

public import HeatModel.Capacity
public import ResourceModel.Transfer

/-! 엔진이 내는 열과, 자원을 따라 옮겨 가는 열. -/

@[expose] public section

namespace HeatModel

open OrbitModel AeroModel ResourceModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-! ## 엔진 -/

/-- 엔진 설정의 열 값. -/
structure EngineHeat (α : Type) where
  /-- 게임 `heatProduction`. -/
  production : α
  /-- 이보다 빠르면 더 뜨거워지는 마하수. -/
  machLimit : α
  machFactor : α
  /-- 게임 `normalizeHeatForFlow`. -/
  isNormalized : Bool

/-- 엔진이 자기 부품의 내부에 주는 열(kW). `thrustShare`는 추력 ÷ 최대 추력, `flowFactor`는 게임 `flowMultiplier`,
`vesselFactor`는 기체에 매겨진 배수(보통 1)다. -/
def EngineHeat.heat (e : EngineHeat α) (mach density flowFactor thrustShare vesselFactor
    capacity : α) : α :=
  let fast := if OrderedNum.lt e.machLimit mach then
    1 + (mach - e.machLimit) * density * e.machFactor else 1
  let flow := if e.isNormalized then 1 else 1 / flowFactor
  fast * e.production * flow * thrustShare * vesselFactor * 0.025 * capacity

/-! ## 자원을 따라 옮겨 가는 열 -/

/-- 온도가 `temperature`이고 열용량이 `capacity`인 부품의 내부에, 열용량이 `added`이고 온도가 `source`인 자원이 섞인 온도. -/
def mixedTemperature (capacity temperature added source : α) : α :=
  (temperature * capacity + added * source) / (capacity + added)

/-- 자원의 단위 질량(t)과 비열(kJ/(t·K)). -/
structure ResourceHeat (α : Type) where
  density : α
  specificHeat : α

def ResourceHeat.capacity (r : ResourceHeat α) (amount : α) : α :=
  amount * r.density * r.specificHeat

/-- 부품 창에서 다른 부품 하나(`giver`)가 자원 하나를 옮겨 주는 한 프레임 뒤에 받는 부품의 온도. 게임은 주는 쪽과 받는 쪽에서
한 번씩, 같은 양을 두 번 섞는다. 주는 부품의 온도는 그대로다. -/
def pouredTemperature (r : ResourceHeat α) (sharers dt : α) (giver receiver : Store α)
    (capacity temperature source : α) : α :=
  let added := r.capacity (pourAmount sharers dt giver receiver)
  mixedTemperature capacity (mixedTemperature capacity temperature added source) added source

/-- 부품이 다른 부품에서 끌어온 자원 한 몫. -/
structure Draw (α : Type) where
  resource : ResourceHeat α
  amount : α
  /-- 자원을 내준 부품의 내부 온도. -/
  source : α

/-- 엔진처럼 자원을 쓰는 부품이 다른 부품들에서 차례로 끌어온 뒤의 내부 온도. -/
def fedTemperature (capacity temperature : α) (draws : List (Draw α)) : α :=
  draws.foldl (fun now d => mixedTemperature capacity now (d.resource.capacity d.amount) d.source)
    temperature

end HeatModel
