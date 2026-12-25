module

public import AeroModel

/-! 펼친 낙하산 캐노피의 온도와, 낙하산을 펴도 되는지의 판정. 온도는 K다. -/

@[expose] public section

namespace DescentModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- `a`에서 `b`로 `share`만큼 간 값. `share`는 0과 1 사이로 자른다. -/
def blend (a b share : α) : α := (1 - clampUnit share) * a + clampUnit share * b

/-- 캐노피의 열 값. -/
structure CanopyHeat (α : Type) where
  /-- 다 펴졌을 때의 넓이(m²). -/
  area : α
  /-- 이보다 뜨거우면 낙하산이 잘린다. -/
  maxTemperature : α
  /-- 넓이 1 m²의 온도를 1 K 올리는 열(kJ/K). -/
  heatCapacityPerArea : α
  /-- 충격 온도의 식에서 마하수에 더하는 값(게임 `machHeatMultBase`). -/
  machOffset : α

/-- 게임이 캐노피의 온도를 구할 때 쓰는 넓이. `deployed`는 다 펴진 낙하산의 여섯 면이다. -/
def canopyArea (deployed : Faces α) : α :=
  sumSides (fun side => (deployed side).area *
    gameDragCurves.directional 0 (side.component ⟨0, -1, 0⟩) * (deployed side).coefficient) *
      dragScale

/-- 기체 둘레 공기가 캐노피를 데우는 값. -/
structure Airflow (α : Type) where
  /-- kg/m³. -/
  density : α
  mach : α
  externalTemperature : α
  /-- 대류 계수(W/(m²·K)). -/
  convectiveCoefficient : α

/-- 우주 배경의 온도. -/
def spaceTemperature : α := 4

/-- W/(m²·K⁴). -/
def stefanBoltzmann : α := 0.00000005670373

/-- 마하수와 밀도에 따라 외부 온도와 대류에 곱하는 배수. -/
def CanopyHeat.airflowFactor (c : CanopyHeat α) (air : Airflow α) : α :=
  let fast := Num.pow (c.machOffset + air.mach) 1.5
  let atMach := blend 1 fast ((air.mach * 1.75 - 0.8) / (1.5 - 0.8))
  blend 1 atMach air.density

/-- 충격 온도. -/
def CanopyHeat.shockTemperature (c : CanopyHeat α) (air : Airflow α) : α :=
  if OrderedNum.lt 0 air.density then air.externalTemperature * c.airflowFactor air
  else spaceTemperature

/-- 캐노피와 충격 온도의 차이 1 K마다 들어오는 열(kW/K). -/
def CanopyHeat.convection (c : CanopyHeat α) (air : Airflow α) : α :=
  if OrderedNum.lt 0 air.density then
    0.001 * air.convectiveCoefficient * c.area * c.airflowFactor air
  else 0

/-- 캐노피의 온도를 1 kJ가 올리는 크기(K/kJ). -/
def CanopyHeat.heatingRate (c : CanopyHeat α) : α := 1 / (c.area * c.heatCapacityPerArea)

/-- 온도 `temperature`인 캐노피가 `dt`초 뒤에 되는 온도. 들어오는 열과 나가는 복사를 지금 온도에서 구한다. -/
def CanopyHeat.halfStep (c : CanopyHeat α) (air : Airflow α) (dt temperature : α) : α :=
  let radiating := least temperature c.maxTemperature
  let square := radiating * radiating
  let radiation := 0.001 * stefanBoltzmann * c.area * 0.2 * square * square
  temperature + (c.convection air * (c.shockTemperature air - temperature) - radiation) *
    c.heatingRate * dt

/-- 물리 프레임 하나 뒤의 캐노피 온도. -/
def CanopyHeat.after (c : CanopyHeat α) (air : Airflow α) (dt temperature : α) : α :=
  let start := if OrderedNum.lt temperature spaceTemperature then 200 else temperature
  let twice := c.halfStep air dt (c.halfStep air dt start)
  greatest spaceTemperature ((start + twice) * 0.5)

/-- 낙하산을 펴도 되는지의 판정. -/
inductive Safety
  | safe | risky | dangerous
  /-- 공기가 없거나 이미 펴진 낙하산. -/
  | unrated
  deriving DecidableEq, Repr

/-- 게임이 판정에 매긴 차례. 클수록 위험하다. -/
def Safety.rank : Safety → Nat
  | .safe => 0
  | .risky => 1
  | .dangerous => 2
  | .unrated => 3

/-- 펴면 0.35초 동안 데워질 만큼 데워진 캐노피의 온도. -/
def CanopyHeat.openedTemperature (c : CanopyHeat α) (air : Airflow α) (temperature : α) : α :=
  temperature + (c.shockTemperature air - temperature) *
    clampUnit (c.convection air * c.heatingRate * 0.35)

/-- 접혔거나 대기하는 낙하산의 안전 판정. `sinceUnpackedOrSplit`은 레일에서 나온 때와 다른 기체로
갈라져 나온 때 가운데 늦은 때부터 지난 시간(s)이다. -/
def CanopyHeat.safety (c : CanopyHeat α) (air : Airflow α)
    (sinceUnpackedOrSplit temperature : α) : Safety :=
  if !OrderedNum.lt 0 air.density then .unrated
  else if OrderedNum.lt sinceUnpackedOrSplit 1 then .dangerous
  else if !OrderedNum.lt (c.maxTemperature * 0.95) (c.shockTemperature air) then .safe
  else if !OrderedNum.lt c.maxTemperature (c.openedTemperature air temperature) then .risky
  else .dangerous

end DescentModel
