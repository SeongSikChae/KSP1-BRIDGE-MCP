module

public import PropulsionModel.Engine

/-! 질량이 줄며 얻는 속도와 드는 시간. 추력의 방향, 비추력, 소모량이 일정한 연소다. -/

@[expose] public section

namespace PropulsionModel

open OrbitModel AeroModel

section Mass

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral

/-- 추진제가 아닌 질량 `rest`와 추진제로 정한 기체의 질량(t). -/
def vesselMass (rest : α) (propellants : List (Propellant α)) : α :=
  rest + total (propellants.map fun p => p.stored * p.density)

/-- `flow`(t/s)로 `time`초 태운 뒤의 질량. -/
def massAfter (mass flow time : α) : α := mass - flow * time

/-- 비추력 `isp`로 추력 `thrust`(kN)를 내는 소모량(t/s). -/
def flowFor (thrust isp : α) : α := thrust / (isp * standardGravity)

end Mass

variable {α : Type} [ExpNum α]

attribute [local instance] wholeLiteral

/-- 질량이 `start`에서 `finish`로 줄 때까지 추력이 더하는 속도(m/s). -/
def deltaV (isp start finish : α) : α := isp * standardGravity * ExpNum.log (start / finish)

/-- 속도 변화 `dv`를 얻은 뒤의 질량. -/
def massAfterDeltaV (isp start dv : α) : α := start / ExpNum.exp (dv / (isp * standardGravity))

/-- 속도 변화 `dv`를 얻는 데 드는 시간(s). -/
def burnTime (thrust isp start dv : α) : α :=
  (start - massAfterDeltaV isp start dv) / flowFor thrust isp

end PropulsionModel
