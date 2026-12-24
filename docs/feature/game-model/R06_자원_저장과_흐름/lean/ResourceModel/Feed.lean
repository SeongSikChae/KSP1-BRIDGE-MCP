module

public import PropulsionModel.Engine
public import ResourceModel.Flow

/-! 엔진이 탱크에서 추진제를 받는 한 프레임과, 든 자원으로 정하는 질량. -/

@[expose] public section

namespace ResourceModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral

/-- 엔진이 추진제 하나를 받는 길. -/
structure Feed (α : Type) where
  supply : Supply
  /-- 섞는 비율(부피). -/
  ratio : α
  /-- 1단위의 질량(t). -/
  density : α
  /-- 비추력에 드는 추진제다. -/
  countsForIsp : Bool
  /-- 쓰지 않고 남기는 양. -/
  reserve : α

/-- 탱크가 `tanks`일 때 엔진이 보는 추진제. -/
def Feed.propellant (tanks : List (Tank α)) (f : Feed α) : Propellant α :=
  ⟨f.ratio, f.density, f.countsForIsp, f.supply.stored tanks, f.reserve⟩

structure FedEngine (α : Type) where
  engine : Engine α
  input : EngineInput α
  state : EngineState α
  feeds : List (Feed α)

structure FedFrame (α : Type) where
  state : EngineState α
  /-- kN. -/
  thrust : α
  /-- 쓴 추진제의 질량(t). -/
  usedMass : α
  /-- 추진제마다 받은 양. -/
  taken : List α

/-- 탱크가 `tanks`일 때 엔진의 한 물리 프레임. -/
def FedEngine.frame (u : FedEngine α) (tanks : List (Tank α)) : FedFrame α :=
  let before := u.feeds.map (Feed.propellant tanks)
  let run := u.engine.frame u.input before u.state
  ⟨run.state, run.thrust, run.usedMass,
    List.zipWith (fun old new => old.stored - new.stored) before run.propellants⟩

/-- 추진제마다 `taken`만큼 요구한 뒤의 탱크. -/
def drawFeeds (feeds : List (Feed α)) (taken : List α) (tanks : List (Tank α)) : List (Tank α) :=
  (feeds.zip taken).foldl (fun left e => e.1.supply.draw e.2 left) tanks

/-- 엔진이 한 물리 프레임 동안 쓴 뒤의 탱크. -/
def FedEngine.after (u : FedEngine α) (tanks : List (Tank α)) : List (Tank α) :=
  drawFeeds u.feeds (u.frame tanks).taken tanks

/-- 엔진들의 한 물리 프레임. 주어진 차례로 요구하고, 뒤 엔진은 앞 엔진이 쓴 뒤의 탱크를 본다. 엔진마다의 결과와
남은 탱크를 낸다. -/
def framesInOrder : List (FedEngine α) → List (Tank α) → List (FedFrame α) × List (Tank α)
  | [], tanks => ([], tanks)
  | u :: rest, tanks =>
    let others := framesInOrder rest (u.after tanks)
    (u.frame tanks :: others.1, others.2)

/-- 추진제를 모두 받을 때 엔진이 추진제 `f`를 요구하는 양. -/
def FedEngine.request (u : FedEngine α) (f : Feed α) : α :=
  if u.state.isIgnited &&
      !OrderedNum.lt (u.engine.flowMultiplier u.input.airDensity u.input.mach) u.engine.flameoutBar then
    u.engine.unitsIn u.input (u.feeds.map (Feed.propellant [])) u.state * f.ratio
  else 0

/-- 추진제를 모두 받을 때 엔진이 자원 `resource`를 요구하는 양. -/
def FedEngine.requestOf (u : FedEngine α) (resource : String) : α :=
  total ((u.feeds.filter fun f => f.supply.resource == resource).map u.request)

/-- 자원을 뺀 질량이 `dry`(t)인 부품 `part`의 질량. -/
def partMass (tanks : List (Tank α)) (part : Nat) (dry : α) : α :=
  dry + total ((tanks.filter fun t => t.part == part).map fun t => t.amount * t.density)

/-- 기체의 질량(t). `parts`는 부품의 번호와 자원을 뺀 질량. -/
def craftMass (parts : List (Nat × α)) (tanks : List (Tank α)) : α :=
  total (parts.map fun p => partMass tanks p.1 p.2)

end ResourceModel
