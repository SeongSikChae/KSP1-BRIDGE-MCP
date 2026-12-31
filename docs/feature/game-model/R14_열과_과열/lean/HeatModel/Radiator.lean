module

public import HeatModel.Capacity
public import PropulsionModel.Basic

/-! 라디에이터가 다른 부품에서 옮겨 오는 열. -/

@[expose] public section

namespace HeatModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral

/-- 켜져 있고, 접히는 것이면 펴진 라디에이터. -/
structure Radiator (α : Type) where
  /-- 내부의 열용량(kJ/K). -/
  capacity : α
  /-- 내부의 온도. -/
  temperature : α
  maxTemperature : α
  /-- 게임 `radiatorHeadroom`. -/
  headroom : α
  /-- 게임 `maxEnergyTransfer`. `Radiator.taken`에서는 식히는 부품 하나에서 물리 프레임 하나에 옮기는 열의 상한(kJ)이고
  부품마다 따로 건다. `CoreSettings.moved`에서는 1초마다의 열(kW)로 쓴다. -/
  maxTransfer : α
  /-- 게임 `energyTransferScale`. -/
  transferScale : α
  /-- 게임 `overcoolFactor`. -/
  overcool : α

/-- 라디에이터가 아닌 부품. -/
structure CooledPart (α : Type) where
  capacity : α
  temperature : α
  maxTemperature : α
  /-- 게임 `radiatorMax`. 이 비율까지 식힌다. -/
  keptRatio : α
  /-- 라디에이터가 식힐 수 있는 자리에 있다. 가까운 부품만 식히는 라디에이터에서는 부모, 부모의 부모, 같은 부모에 붙은
  부품이다. -/
  isReachable : Bool

/-- 라디에이터가 이 부품을 식힌다. `external`은 외부 온도다. -/
def Radiator.cools (r : Radiator α) (external : α) (p : CooledPart α) : Bool :=
  p.isReachable && OrderedNum.lt (p.maxTemperature * p.keptRatio) p.temperature &&
    OrderedNum.lt external p.temperature && OrderedNum.lt (r.temperature * r.overcool) p.temperature

/-- 길이 `dt`(s)인 물리 프레임에 부품들이 라디에이터에 내주는 열(kW). `radiators`는 기체에서 펴졌거나
접히지 않는 라디에이터의 수이고, 꺼진 것도 센다. -/
def Radiator.taken (r : Radiator α) (radiators : Nat) (dt external : α)
    (parts : List (CooledPart α)) : List α :=
  let cooled := (parts.filter (r.cools external)).length
  let room := least (r.capacity * r.maxTemperature * r.headroom - r.capacity * r.temperature)
    r.maxTransfer / dt
  parts.map fun p =>
    if r.cools external p then
      let excess := (p.capacity * p.temperature - p.capacity * p.maxTemperature * p.keptRatio) / dt
      greatest 0 (least room (excess / Num.ofNat (radiators + cooled)) * least 1 r.transferScale)
    else 0

/-- 라디에이터가 받는 열(kW). -/
def Radiator.received (r : Radiator α) (radiators : Nat) (dt external : α)
    (parts : List (CooledPart α)) : α :=
  PropulsionModel.total (r.taken radiators dt external parts)

/-- 부품들이 받는 열(kW). 내준 것이므로 0보다 크지 않다. -/
def Radiator.given (r : Radiator α) (radiators : Nat) (dt external : α)
    (parts : List (CooledPart α)) : List α :=
  (r.taken radiators dt external parts).map fun heat => -heat

end HeatModel
