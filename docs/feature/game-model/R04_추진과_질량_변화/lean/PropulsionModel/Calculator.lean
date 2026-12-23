module

public import PropulsionModel.Burn

/-! 게임의 Δv 계산기가 단계 하나에 쓰는 식. 어느 엔진이 언제 다 타는지는 입력으로 받는다. -/

@[expose] public section

namespace PropulsionModel

open OrbitModel AeroModel

variable {α : Type} [ExpNum α]

attribute [local instance] wholeLiteral

/-- 계산기가 보는 엔진. `vacuumIsp` 밖의 것은 진공, 해수면, 지금 가운데 한 상황의 값이다. -/
structure CalculatorEngine (α : Type) where
  /-- 계산기가 이 상황에서 보는 추력(kN). -/
  thrust : α
  isp : α
  vacuumIsp : α
  /-- 노즐의 분사 방향을 몫대로 더한 것. -/
  direction : V3 α

/-- 기압 `pressure`(kPa)에서 스로틀을 추력 제한까지 연 로켓 엔진. 계산기의 진공 값, 해수면 값, 그리고 게임의
지금 단계에서 점화하지 않은 것을 뺀 아직 타지 않는 엔진의 지금 값이다. -/
def Engine.inCalculator (e : Engine α) (limit pressure : α) : CalculatorEngine α where
  thrust := e.fullThrust pressure limit 1
  isp := e.isp pressure
  vacuumIsp := e.isp 0
  direction := sumVectors (e.nozzles.map fun n => n.share • n.direction)

def thrustSum (engines : List (CalculatorEngine α)) : α := total (engines.map (·.thrust))

def thrustVector (engines : List (CalculatorEngine α)) : V3 α :=
  sumVectors (engines.map fun e => e.thrust • e.direction)

/-- 엔진들이 초당 소모하는 질량(t/s). 제트의 공기는 들지 않는다. -/
def flowSum (engines : List (CalculatorEngine α)) : α :=
  total (engines.map fun e => flowFor e.thrust e.isp)

/-- 여러 엔진의 비추력을 하나로 합친 것. 진공 비추력이 모두 같으면 첫 엔진의 비추력을 그대로 쓴다. -/
def combinedIsp : List (CalculatorEngine α) → α
  | [] => 0
  | first :: rest =>
    if rest.all fun e => isSame e.vacuumIsp first.vacuumIsp then first.isp
    else thrustSum (first :: rest) / total ((first :: rest).map fun e => e.thrust / e.isp)

/-- 같은 엔진들이 타는 동안. -/
structure Segment (α : Type) where
  engines : List (CalculatorEngine α)
  endMass : α

/-- 구간 하나의 Δv. 추력이 없는 구간은 0이다. -/
def segmentDeltaV (start : α) (s : Segment α) : α :=
  if OrderedNum.lt 0 (thrustSum s.engines) then
    ((deltaV (combinedIsp s.engines) start s.endMass / thrustSum s.engines) •
      thrustVector s.engines).norm
  else 0

/-- 질량 `start`로 시작하는 단계의 Δv. -/
def stageDeltaV : α → List (Segment α) → α
  | _, [] => 0
  | start, s :: rest => segmentDeltaV start s + stageDeltaV s.endMass rest

/-- 구간들이 끝난 뒤의 질량. -/
def massAtEnd : α → List (Segment α) → α
  | start, [] => start
  | _, s :: rest => massAtEnd s.endMass rest

/-- 비행 중 맨 먼저 타는 단계 밖의 지금 Δv: 진공 값과 해수면 값 사이를 기압에 비례해 옮긴 값. -/
def deltaVAtPressure (vacuum seaLevel pressure seaLevelPressure : α) : α :=
  blend vacuum seaLevel (pressure / seaLevelPressure)

/-- 엔진끼리 분사 방향이 벌어져도 남는 분사 속도의 비율. -/
def exhaustEfficiency (engines : List (CalculatorEngine α)) : α :=
  let exhausts := (engines.filter fun e => OrderedNum.lt 0 e.thrust).map fun e =>
    (e.isp * standardGravity) • e.direction
  let sum := total (exhausts.map V3.norm)
  if OrderedNum.lt 0 sum then (sumVectors exhausts).norm / sum else 1

/-- 계산기가 말하는, 속도 변화 `dv`를 얻는 데 드는 시간(s). 지금 값이나 해수면 값을 쓸 때는 효율이 1이다. -/
def calculatorBurnTime (usesVacuumValues : Bool) (engines : List (CalculatorEngine α))
    (start dv : α) : α :=
  let efficiency := if usesVacuumValues then exhaustEfficiency engines else 1
  let finish := start /
    ExpNum.exp (dv / standardGravity / combinedIsp engines / efficiency)
  let thrust := (thrustVector engines).norm
  dv / Num.sqrt (thrust / start * (thrust / finish))

end PropulsionModel
