module

public import HeatModel.Capacity
public import PropulsionModel.Basic

/-! 자원 변환기와 채굴기의 코어 열. 코어의 열은 kJ다. -/

@[expose] public section

namespace HeatModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 코어를 데우는 변환기나 채굴기. -/
structure Converter (α : Type) where
  /-- 코어의 온도에 따라 내는 열(kW). -/
  heat : List (Key α)
  /-- 이번 프레임에 일한 비율(게임 `lastTimeFactor`). -/
  workFactor : α
  /-- 승무원이 줄여 주는 열의 비율. -/
  crewRelief : α
  isOn : Bool
  /-- 설정의 `GeneratesHeat`. -/
  isHeating : Bool
  /-- 설정의 `AutoShutdown`. -/
  stopsByPart : Bool
  /-- 설정의 `DefaultShutoffTemp`. -/
  stopRatio : α

/-- 코어를 가진 부품의 설정. -/
structure CoreSettings (α : Type) where
  /-- 이 온도를 지키려 한다. -/
  goal : α
  shutdown : α
  /-- 코어의 온도에 따라 스스로 내는 열(kW). -/
  passive : List (Key α)
  /-- 게임 `CoreEnergyMultiplier`와 `CoreToPartRatio`의 곱. -/
  exchange : α
  /-- 코어가 부품보다 뜨거울 때 부품으로 가는 비율(게임 `HeatRadiantMultiplier`). -/
  toPart : α
  /-- 코어가 부품보다 뜨거울 때 코어에서 없어지는 비율(게임 `CoolantTransferMultiplier`). -/
  coreLoss : α
  /-- 코어가 부품보다 차가울 때 부품에서 빠지는 비율(게임 `CoolingRadiantMultiplier`). -/
  fromPart : α
  /-- 코어가 부품보다 차가울 때 코어에 생기는 비율(게임 `HeatTransferMultiplier`). -/
  coreGain : α
  maxCoolant : α
  /-- 게임 `radiatorCoolingFactor`. -/
  coolingFactor : α
  /-- 게임 `radiatorHeatingFactor`. -/
  heatingFactor : α

/-- 코어를 가진 부품의 지금 상태. -/
structure CoreState (α : Type) where
  /-- 부품 내부의 열용량. -/
  capacity : α
  /-- 부품 내부의 온도. -/
  temperature : α
  /-- 코어의 열. -/
  energy : α

def CoreState.coreTemperature (s : CoreState α) : α := s.energy / s.capacity

/-- 5 K보다 차가운 코어는 부품의 온도로 맞춘다. -/
def CoreState.started (s : CoreState α) : CoreState α :=
  if OrderedNum.lt s.coreTemperature 5 then { s with energy := s.capacity * s.temperature } else s

/-- 코어가 부품에 주는 열(kW). 부품이 더 뜨거우면 0보다 작다. -/
def CoreSettings.partHeat (c : CoreSettings α) (s : CoreState α) : α :=
  let excess := s.energy - s.capacity * s.temperature
  if OrderedNum.lt 0 excess then excess * c.exchange * c.toPart
  else excess * c.exchange * c.fromPart

/-- 부품과 이어져 코어의 열이 바뀌는 빠르기(kW). -/
def CoreSettings.coreHeat (c : CoreSettings α) (converters : List (Converter α))
    (s : CoreState α) : α :=
  let excess := s.energy - s.capacity * s.temperature
  let isWorking := converters.any fun v => v.isOn && OrderedNum.lt 0.000000001 v.workFactor
  let loss := s.energy * c.exchange * c.coreLoss
  if OrderedNum.lt 0 excess then
    -(if isWorking then least loss (s.energy - s.capacity * c.goal) else loss)
  else if OrderedNum.lt excess 0 then s.energy * c.exchange * c.coreGain
  else 0

/-- 변환기가 코어에 주는 열(kW). -/
def Converter.coreHeat (v : Converter α) (c : CoreSettings α) (temperature : α) : α :=
  if v.isOn && v.isHeating && !OrderedNum.lt v.workFactor 0.000000001 then
    let made := evaluate v.heat temperature / greatest v.workFactor 1
    if OrderedNum.lt c.goal temperature then made - made * v.crewRelief else made
  else 0

/-- `dt`초 동안 라디에이터에 내주기 전까지의 코어. 5 K보다 차가우면 먼저 부품의 온도로 맞춘다. -/
def CoreSettings.heated (c : CoreSettings α) (converters : List (Converter α)) (dt : α)
    (s : CoreState α) : CoreState α :=
  let s := s.started
  let temperature := s.coreTemperature
  { s with energy := s.energy + (evaluate c.passive temperature + c.coreHeat converters s +
      PropulsionModel.total (converters.map fun v => v.coreHeat c temperature)) * dt }

/-! ## 라디에이터 -/

/-- 기체에 있는 코어 하나가 라디에이터에 바라는 몫을 정하는 값. -/
structure CoreDemand (α : Type) where
  maxCoolant : α
  heatingFactor : α
  /-- 코어가 자기 부품보다 뜨겁고, 지키려는 온도보다 차갑지 않다. -/
  isHot : Bool
  /-- 열을 내주는 코어를 식히는 라디에이터가 모두 이 부품도 식힐 수 있다. 열을 내주는 코어 자신은 늘 참이다. -/
  isReachedByAll : Bool

/-- 몫은 정수로 나누어, 열을 내주는 코어를 식히는 라디에이터 가운데 이 부품을 식힐 수 없는 것이 하나라도 있으면 0이 된다. -/
def CoreDemand.share (d : CoreDemand α) : α :=
  if d.isHot && d.isReachedByAll then d.maxCoolant * d.heatingFactor else 0

/-- 라디에이터에 내줄 열(kJ): 지키려는 온도를 넘은 열, 켜진 변환기가 없으면 부품보다 뜨거운 만큼의 열. -/
def CoreSettings.excess (c : CoreSettings α) (converters : List (Converter α))
    (s : CoreState α) : α :=
  let goal := s.capacity * c.goal
  let part := s.capacity * s.temperature
  if OrderedNum.lt goal s.energy then s.energy - goal
  else if OrderedNum.lt part s.energy && !converters.any Converter.isOn then s.energy - part
  else 0

/-- 라디에이터들이 `dt`초 동안 코어에서 덜어 내는 열(kJ). `transfers`는 이 코어를 식히는 라디에이터들의 `maxTransfer`이고,
`cores`는 이 코어까지 넣은 기체의 코어들이다. -/
def CoreSettings.moved (c : CoreSettings α) (converters : List (Converter α))
    (cores : List (CoreDemand α)) (transfers : List α) (dt : α) (s : CoreState α) : α :=
  let wanted := PropulsionModel.total (cores.map CoreDemand.share)
  let own := if OrderedNum.lt s.coreTemperature c.goal then 0 else c.maxCoolant * c.heatingFactor
  if transfers.isEmpty || OrderedNum.lt wanted 0.000000001 then 0
  else least (least (PropulsionModel.total transfers * (own / wanted) * dt)
    (c.maxCoolant * 50 * dt)) (c.excess converters s)

/-- `dt`초 뒤의 코어. -/
def CoreSettings.after (c : CoreSettings α) (converters : List (Converter α))
    (cores : List (CoreDemand α)) (transfers : List α) (dt : α) (s : CoreState α) : CoreState α :=
  let warm := c.heated converters dt s
  { warm with
    energy := warm.energy - c.moved converters cores transfers dt warm * c.coolingFactor }

/-- 덜어 낸 열 `moved`에서 `maxTransfer`가 `transfer`인 라디에이터가 받는 열(kW). `frame`은 물리 프레임의 길이다. 코어의 계산이
한 프레임보다 짧지 않으면 라디에이터는 받지 않는다. `isFirst`는 기체의 온도를 아직 갱신한 적이 없다는 것이다. -/
def CoreSettings.radiatorHeat (c : CoreSettings α) (transfers : List α) (isFirst : Bool)
    (frame dt moved transfer : α) : α :=
  if !isFirst && OrderedNum.lt (frame - 0.000000001) dt then 0
  else moved * c.heatingFactor * (transfer / 50 / PropulsionModel.total transfers) / dt

/-! ## 멈추는 온도 -/

/-- 뜨거워서 변환기가 멈춘다. `maxTemperature`는 부품 내부의 한계다. -/
def Converter.stops (v : Converter α) (c : CoreSettings α) (maxTemperature : α)
    (s : CoreState α) : Bool :=
  if v.stopsByPart then v.isHeating && OrderedNum.lt (maxTemperature * v.stopRatio) s.temperature
  else OrderedNum.lt c.shutdown s.coreTemperature

end HeatModel
