module

public import PropulsionModel.Propellant

/-! 엔진 하나의 비추력·소모·추력과 스로틀 반응, 여러 엔진의 합. -/

@[expose] public section

namespace PropulsionModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 늦게 반응하는 엔진이 1초에 따라가는 비율. -/
structure ThrottleLag (α : Type) where
  rising : α
  falling : α

/-- 공기로 유량이 바뀌는 엔진(제트)의 곡선. -/
structure AirResponse (α : Type) where
  /-- 가로축은 공기 밀도 / 1.225. -/
  densityCurve : List (Key α)
  machCurve : List (Key α)
  /-- 유량 배수가 이 값을 넘으면 넘은 만큼을 줄인다. `none`이면 줄이지 않는다. -/
  cap : Option α
  capSharpness : α

structure Nozzle (α : Type) where
  /-- 분사 방향(길이 1). -/
  direction : V3 α
  /-- 엔진 추력 가운데 이 노즐의 몫. -/
  share : α

structure Engine (α : Type) where
  /-- 게임 `maxThrust`(kN). -/
  maxThrust : α
  /-- 비추력(s). 가로축은 기압(atm). -/
  ispCurve : List (Key α)
  /-- `none`이면 스로틀을 곧바로 따른다. -/
  lag : Option (ThrottleLag α)
  /-- `none`이면 유량이 공기와 상관없다. -/
  air : Option (AirResponse α)
  /-- 유량 배수가 이보다 작으면 꺼진다. -/
  flameoutBar : α
  /-- 추진제가 필요한 양의 이 비율보다 적으면 꺼진다. -/
  ignitionThreshold : α
  isLimitedByLeast : Bool
  /-- 점화하면 메인 스로틀과 상관없이 요구값이 추력 제한이다. -/
  isThrottleLocked : Bool
  canShutDown : Bool
  nozzles : List (Nozzle α)

/-- 고체 부스터: 스로틀이 잠겨 있고 끌 수 없는 엔진. -/
def Engine.IsSolidBooster (e : Engine α) : Prop :=
  e.isThrottleLocked = true ∧ e.canShutDown = false

/-- 스로틀 1, 유량 배수 1일 때의 소모량(t/s). -/
def Engine.maxFlow (e : Engine α) : α := e.maxThrust / (evaluate e.ispCurve 0 * standardGravity)

/-- 기압 `pressure`(kPa)에서의 비추력(s). -/
def Engine.isp (e : Engine α) (pressure : α) : α := evaluate e.ispCurve (inAtmospheres pressure)

def AirResponse.multiplier (a : AirResponse α) (airDensity mach : α) : α :=
  let raw := evaluate a.densityCurve (airDensity * 0.8163265147242933) * evaluate a.machCurve mach
  match a.cap with
  | none => raw
  | some cap =>
    if OrderedNum.lt cap raw then cap + (raw - cap) / (a.capSharpness + (raw - cap) / cap) else raw

def leastFlowMultiplier : α := 0.00001

/-- 공기 때문에 소모량에 곱하는 배수. -/
def Engine.flowMultiplier (e : Engine α) (airDensity mach : α) : α :=
  greatest leastFlowMultiplier <| match e.air with
    | none => 1
    | some air => air.multiplier airDensity mach

/-- 초당 소모하는 추진제 질량(t/s). 제트의 공기는 들지 않는다. -/
def Engine.flow (e : Engine α) (throttle multiplier : α) : α := e.maxFlow * throttle * multiplier

/-- 추진제를 모두 받을 때의 추력(kN). -/
def Engine.fullThrust (e : Engine α) (pressure throttle multiplier : α) : α :=
  e.flow throttle multiplier * (e.isp pressure * standardGravity)

structure EngineState (α : Type) where
  isIgnited : Bool
  isFlamedOut : Bool
  /-- 엔진이 따라가는 요구값. -/
  requested : α
  throttle : α

def EngineState.activate (s : EngineState α) : EngineState α := { s with isIgnited := true }

def Engine.shutDown (e : Engine α) (s : EngineState α) : EngineState α :=
  if e.canShutDown then { s with isIgnited := false } else s

def EngineState.flameOut (s : EngineState α) : EngineState α :=
  { s with isFlamedOut := true, throttle := 0 }

/-- 한 물리 프레임 동안 엔진이 받는 것. -/
structure EngineInput (α : Type) where
  /-- 엔진 부품이 받는 기압(kPa). -/
  pressure : α
  airDensity : α
  mach : α
  mainThrottle : α
  /-- 추력 제한(0~1). -/
  limit : α
  isControllable : Bool
  /-- 플레이어가 이 엔진에 독립 스로틀을 켰을 때의 그 비율(0~1). `none`이면 켜지 않은 것이다. -/
  independentThrottle : Option α
  /-- 프레임의 길이(s). -/
  dt : α

/-- 요구값. 메인 스로틀을 따르는 점화한 엔진은 기체를 조종할 수 없으면 앞 프레임의 요구값을 지킨다. -/
def Engine.requestedThrottle (e : Engine α) (i : EngineInput α) (s : EngineState α) : α :=
  if !s.isIgnited then 0
  else if e.isThrottleLocked then i.limit
  else match i.independentThrottle with
    | some own => own * i.limit
    | none => if i.isControllable then i.mainThrottle * i.limit else s.requested

/-- 요구값과의 차이가 이 이하이면 요구값이 된다. -/
def settleGap : α := 0.0001

/-- 다음 프레임의 스로틀. -/
def nextThrottle (lag : Option (ThrottleLag α)) (requested dt throttle : α) : α :=
  match lag with
  | none => requested
  | some k =>
    if !OrderedNum.lt settleGap (Num.abs (throttle - requested)) then requested
    else if OrderedNum.lt throttle requested then blend throttle requested (k.rising * dt)
    else blend throttle requested (k.falling * dt)

structure EngineFrame (α : Type) where
  state : EngineState α
  /-- kN. -/
  thrust : α
  /-- 이 프레임에 쓴 추진제 질량(t). -/
  usedMass : α
  propellants : List (Propellant α)

/-- 이 프레임의 스로틀. -/
def Engine.throttleIn (e : Engine α) (i : EngineInput α) (s : EngineState α) : α :=
  nextThrottle e.lag (e.requestedThrottle i s) i.dt s.throttle

/-- 이 프레임에 태우려는, 섞은 추진제의 단위 수. -/
def Engine.unitsIn (e : Engine α) (i : EngineInput α) (propellants : List (Propellant α))
    (s : EngineState α) : α :=
  mixtureUnits propellants
    (e.flow (e.throttleIn i s) (e.flowMultiplier i.airDensity i.mach) * i.dt)

/-- 한 물리 프레임. -/
def Engine.frame (e : Engine α) (i : EngineInput α) (propellants : List (Propellant α))
    (s : EngineState α) : EngineFrame α :=
  let followed := { s with requested := e.requestedThrottle i s, throttle := e.throttleIn i s }
  let multiplier := e.flowMultiplier i.airDensity i.mach
  let units := e.unitsIn i propellants s
  if !s.isIgnited then ⟨followed, 0, 0, propellants⟩
  else if OrderedNum.lt multiplier e.flameoutBar then ⟨followed.flameOut, 0, 0, propellants⟩
  else if isSame units 0 then ⟨followed, 0, 0, propellants⟩
  else if isDeprived e.ignitionThreshold units propellants then
    ⟨followed.flameOut, 0, 0, propellants⟩
  else
    let drawn := draw e.isLimitedByLeast units propellants
    ⟨{ followed with isFlamedOut := false },
      e.fullThrust i.pressure followed.throttle multiplier * drawn.share, drawn.usedMass,
      drawn.remaining⟩

/-- 추력 `thrust`를 내는 엔진이 기체를 미는 힘. -/
def Engine.force (e : Engine α) (thrust : α) : V3 α :=
  sumVectors (e.nozzles.map fun n => (-(thrust * n.share)) • n.direction)

/-- 엔진마다 낸 추력으로 정한 기체의 힘. -/
def vesselForce (engines : List (Engine α × α)) : V3 α :=
  sumVectors (engines.map fun entry => entry.1.force entry.2)

/-- 기체가 초당 소모하는 질량(t/s). 제트의 공기는 들지 않는다. `engines`는 엔진과 그 스로틀·유량 배수. -/
def vesselFlow (engines : List (Engine α × α × α)) : α :=
  total (engines.map fun entry => entry.1.flow entry.2.1 entry.2.2)

end PropulsionModel
