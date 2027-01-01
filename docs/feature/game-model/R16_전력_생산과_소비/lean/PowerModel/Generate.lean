module

public import PowerModel.Sunlight

/-! 전력을 만드는 장치. 전력의 양은 `ElectricCharge` 단위, `rate`는 1초의 양, `frame`은 프레임의 길이(s)다. -/

@[expose] public section

namespace PowerModel

open OrbitModel AeroModel DescentModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-! ## 태양 전지 -/

/-- 평평한 태양 전지. -/
structure Panel (α : Type) where
  /-- 햇빛 1360 W/m²을 곧게 받을 때의 발전량(게임 `chargeRate`). -/
  rate : α
  /-- 늘 곱하는 배수(게임 `efficiencyMult`). -/
  efficiency : α
  /-- 부품이 견디는 깊이(m, 게임 `maxDepth`). -/
  maxDepth : α
  /-- 노출된 표면의 온도(K)에 따른 배수. -/
  heatCurve : List (Key α)
  /-- 발사한 뒤 지난 날(86400초)에 따른 배수. -/
  ageCurve : List (Key α)

/-- cfg가 배수와 곡선을 따로 정하지 않은 전지. 순정 전지가 모두 이렇다. -/
def stockPanel (rate maxDepth : α) : Panel α where
  rate := rate
  efficiency := 1
  maxDepth := maxDepth
  heatCurve := [⟨4, 1.2, 0, -0.0006⟩, ⟨300, 1, -0.0008, -0.0008⟩,
    ⟨1200, 0.134, -0.00035, -0.00035⟩, ⟨1900, 0.02, -0.0000372, -0.0000372⟩,
    ⟨2500, 0.01, 0, 0⟩]
  ageCurve := [⟨0, 1, 0, 0⟩]

/-- 태양 전지가 놓인 형편. -/
structure PanelUse (α : Type) where
  isExtended : Bool
  /-- 천체나 지형, 부품이 전지에서 태양을 가린다. -/
  isBlocked : Bool
  /-- 전지의 면이 보는 방향과 태양 방향이 이루는 각의 코사인. -/
  facing : α
  /-- 기체에 오는 햇빛(W/m²). -/
  light : α
  /-- 부품의 노출된 표면의 온도(K, 게임 `skinTemperature`). -/
  temperature : α
  /-- 발사한 뒤 지난 날(86400초). -/
  age : α
  /-- 부품이 물에 잠긴 비율. -/
  submerged : α
  /-- 전지의 깊이(m). 물 위이면 음수다. -/
  depth : α
  /-- 천체의 바다의 밀도(게임 `oceanDensity`). -/
  oceanDensity : α

/-- 물이 줄이는 배수. -/
def Panel.waterShare (p : Panel α) (u : PanelUse α) : α :=
  let wet := 1 / (1 + greatest 0.5 ((u.depth * 3 + p.maxDepth) * 0.25) * u.oceanDensity)
  if OrderedNum.lt 0 u.submerged then blend 1 wet u.submerged else 1

/-- 태양 전지의 발전량. -/
def Panel.output (p : Panel α) (u : PanelUse α) : α :=
  if !u.isExtended || u.isBlocked then 0
  else p.rate * clampUnit u.facing * (u.light / 1360) *
    (evaluate p.heatCurve u.temperature * evaluate p.ageCurve u.age * p.efficiency) * p.waterShare u

/-! ## 다른 장치 -/

/-- 입력 자원 없이 켜진 발전기(원자력 전지, 발사 고정대)가 한 프레임에 만드는 양. -/
def generatorMakes (rate frame : α) : α := rate * frame

/-- 엔진 발전기가 한 프레임에 만드는 양. `maxThrust`는 엔진의 설정값이다. -/
def alternatorMakes (rate thrust maxThrust frame : α) : α :=
  let made := rate * (thrust / maxThrust) * frame
  if OrderedNum.lt 0.0001 made then made else 0

/-- 자원을 1초에 `rate`씩 `available`까지만 쓰거나 채울 수 있을 때, `time` 가운데 일하는 시간. -/
def limitTime (time rate available : α) : α :=
  if OrderedNum.lt available (rate * time) then
    let left := time * (available / (rate * time))
    if OrderedNum.lt 0.000000001 left then left else 0
  else time

/-- 연료 전지의 1초의 입력과 출력. -/
structure FuelCell (α : Type) where
  fuel : α
  oxidizer : α
  charge : α
  /-- 이 비율까지 찬 배터리는 더 채우지 않는다(게임 `FillAmount`). -/
  fillShare : α

/-- 연료 전지가 한 프레임에 일하는 시간. `room`은 배터리마다 용량 × `fillShare`에서 든 양을 뺀 것(0보다 작으면 0)의
합이다. -/
def FuelCell.runTime (c : FuelCell α) (fuel oxidizer room frame : α) : α :=
  limitTime (limitTime (limitTime frame c.fuel fuel) c.oxidizer oxidizer) c.charge room

/-- 연료 전지가 한 프레임에 만드는 양. -/
def FuelCell.makes (c : FuelCell α) (fuel oxidizer room frame : α) : α :=
  c.charge * c.runTime fuel oxidizer room frame

end PowerModel
