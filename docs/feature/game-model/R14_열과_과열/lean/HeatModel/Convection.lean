module

public import HeatModel.Capacity
public import DescentModel.Heat

/-! 공기에서 받는 열. 넓이는 m², 밀도는 kg/m³, 속력은 m/s다. -/

@[expose] public section

namespace HeatModel

open OrbitModel AeroModel DescentModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 천체와 난이도 설정이 열에 곱하는 수. -/
structure HeatRules (α : Type) where
  /-- 난이도의 재진입 열(게임 `ReentryHeatScale`). -/
  reentryScale : α
  /-- 천체의 `shockTemperatureMultiplier`. -/
  shockFactor : α
  /-- 천체의 `convectionMultiplier`. -/
  convectionFactor : α
  /-- 대기의 비열비. -/
  adiabaticIndex : α

/-- 기체 둘레의 공기와 기체의 속력. -/
structure Stream (α : Type) where
  /-- 표면 속도를 최근 물리 프레임 10개에서 평균한 것의 크기. -/
  speed : α
  /-- 0이면 진공이다. -/
  density : α
  mach : α
  temperature : α
  isSplashed : Bool

/-- 느릴 때의 식에서 빠를 때의 식으로 넘어간 비율. -/
def Stream.fastShare (s : Stream α) : α := Num.pow (clampUnit ((s.mach - 2) / (5 - 2))) 3

def Stream.shockTemperature (s : Stream α) (rules : HeatRules α) : α :=
  blend s.speed (21 * Num.pow s.speed 0.75) s.fastShare * rules.reentryScale * rules.shockFactor

/-- 밀도가 대류 계수에 곱하는 크기. -/
def densityFactor (density : α) : α :=
  if OrderedNum.lt 1 density then density else Num.pow density 0.5

/-- 대류 계수(W/(m²·K)). -/
def Stream.convectiveCoefficient (s : Stream α) (rules : HeatRules α) : α :=
  let slow := densityFactor s.density * (8.14 + s.speed) * 4
  let fast := 0.0000001 * 7 * densityFactor s.density * Num.pow s.speed 3
  (if s.isSplashed then (5000 * 8.14 + s.speed * 10) * 4 else blend slow fast s.fastShare) *
    rules.convectionFactor

/-- 진공에서는 우주 배경의 온도다. -/
def Stream.ambientTemperature (s : Stream α) : α :=
  if OrderedNum.lt 0 s.density then s.temperature else spaceTemperature

/-- 기체 둘레의 공기가 부품과 캐노피를 데우는 값. -/
def Stream.airflow (s : Stream α) (rules : HeatRules α) : Airflow α :=
  if OrderedNum.lt 0 s.density then
    ⟨s.density, s.mach, greatest s.temperature (s.shockTemperature rules),
      s.convectiveCoefficient rules⟩
  else ⟨0, 0, spaceTemperature, 0⟩

/-- 충격파가 부품의 대류에 곱하는 배수. 마하수가 1 이하이면 모두 1이고, 1보다 크면 맨 앞의 부품에도 1이 아닐 수 있다. -/
structure ShockCover (α : Type) where
  area : α
  temperature : α
  coefficient : α

/-- 기류가 닿는 넓이. `flow`는 부품에서 본 진행 방향(길이 1)이다. -/
def exposedArea (c : DragCurves α) (mach : α) (faces : Faces α) (flow : V3 α) : α :=
  sumSides fun side =>
    let coefficient := (faces side).coefficient
    let bluntness := if OrderedNum.lt 0.01 coefficient && OrderedNum.lt coefficient 1 then
      1 / coefficient else 1
    (faces side).area * c.directional mach (side.component flow) / evaluate c.overall mach *
      bluntness

/-- 표면의 넓이. 게임이 나누는 수로 쓰므로 0이 되지 않게 한다. -/
def surfaceArea (radiating : α) : α := greatest radiating 0.001

/-- 대류로 열을 받는 넓이. -/
def convectiveArea (radiating exposed mach : α) (cover : ShockCover α) : α :=
  blend (surfaceArea radiating) exposed (-0.2 + (mach - 0.8) / (1.5 - 0.8)) * cover.area

/-- 표면에서 기류에 노출된 비율. 기류에 노출되지 않은 부품은 `none`이다. -/
def exposedShare (isShielded : Bool) (density radiating convective : α) : Option α :=
  let share := convective / surfaceArea radiating
  if isShielded || !OrderedNum.lt 0 density then none
  else if !OrderedNum.lt share 0.999 then some 1
  else if OrderedNum.lt 0.001 share then some share
  else none

/-- 노출된 표면과 공기 사이의 대류. -/
structure Convection (α : Type) where
  /-- 충격 뒤 온도. -/
  temperature : α
  /-- 온도 차이 1 K마다 옮겨 가는 열(kW/K). -/
  coefficient : α

/-- `dragCoefficient`는 부품의 항력 계수(항력 면적 ÷ 넓이), `share`는 노출된 비율이다. -/
def HeatPart.convection (p : HeatPart α) (s : Stream α) (rules : HeatRules α)
    (cover : ShockCover α) (skinCapacity convective share dragCoefficient : α) : Convection α :=
  let air := s.airflow rules
  let turbulence := blend 1 50 ((s.density * s.speed * dragCoefficient - 100) / (200 - 100))
  { temperature := s.ambientTemperature +
      (air.externalTemperature - s.ambientTemperature) * cover.temperature
    coefficient := least
      (air.convectiveCoefficient * convective * 0.001 * p.convectivity * cover.coefficient *
        turbulence)
      (skinCapacity * share) }

/-- 온도 `skin`인 노출된 표면이 공기에서 받는 열(kW). -/
def Convection.heat (c : Convection α) (skin : α) : α := (c.temperature - skin) * c.coefficient

end HeatModel
