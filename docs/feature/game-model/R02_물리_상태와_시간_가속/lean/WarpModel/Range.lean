import WarpModel.Tracking

namespace WarpModel

/-- 게임이 나눈 기체의 상황. -/
inductive Situation where
  | prelaunch
  | landed
  | splashed
  | flying
  | subOrbital
  | orbiting
  | escaping
  deriving DecidableEq, Repr

/-- 활성 기체에서 이보다 멀면 레일로 바뀌는 거리(m). -/
def packDistance : Situation → Nat
  | .flying => 25000
  | .subOrbital => 10000
  | _ => 350

/-- 활성 기체에서 이보다 가까우면 물리로 바뀌는 거리(m). -/
def unpackDistance : Situation → Nat
  | .flying => 2000
  | _ => 200

/-- 활성 기체에서 이보다 멀면 기체를 내리며 레일로 바꾸는 거리(m). -/
def unloadDistance : Situation → Nat
  | .flying => 22500
  | .subOrbital => 15000
  | _ => 2500

/-- 활성 기체가 아닌 기체 하나와 그때의 가속. -/
structure Neighbor (α : Type) where
  /-- 활성 기체까지의 거리(m). -/
  distance : α
  situation : Situation
  /-- 1배가 넘는 레일 가속 중이다. -/
  railsWarp : Bool
  /-- 1배가 넘는 물리 가속 중이다. -/
  physicsWarp : Bool
  /-- 게임 `FlightGlobals.overrideOrbit`. 참인 동안 게임은 배율과 레일·물리 거리로 상태를 바꾸지 않고, 기체를
  제거하지 않는다. -/
  overrideOrbit : Bool

variable {α : Type} [NatCast α] [LT α]

/-- 레일로 바뀌는 거리보다 멀다. -/
def Neighbor.Far (n : Neighbor α) : Prop :=
  ((packDistance n.situation : Nat) : α) < n.distance

/-- 내리는 거리보다 멀다. -/
def Neighbor.BeyondUnload (n : Neighbor α) : Prop :=
  ((unloadDistance n.situation : Nat) : α) < n.distance

/-- 물리로 바뀌는 거리보다 가깝다. -/
def Neighbor.Near (n : Neighbor α) : Prop :=
  n.distance < ((unpackDistance n.situation : Nat) : α)

open Classical in
/-- 활성 기체가 아닌 기체의 다음 상태. 내리는 거리보다 먼 기체는 `overrideOrbit`이 참이어도 레일이 된다. -/
noncomputable def Neighbor.nextMode (n : Neighbor α) (mode : Mode) : Mode :=
  if n.overrideOrbit = true then (if n.BeyondUnload then .rails else mode)
  else if n.railsWarp = true ∨ n.Far ∨ n.BeyondUnload then .rails
  else if n.Near ∧ n.physicsWarp = false then .physics
  else mode

/-- 활성 기체의 다음 상태. `overrideOrbit`은 `Neighbor.overrideOrbit`과 같은 값이다. -/
def activeMode (overrideOrbit railsWarp : Bool) (mode : Mode) : Mode :=
  if overrideOrbit then mode else if railsWarp then .rails else .physics

/-- 활성 기체가 아닌 기체가 대기에서 제거된다. `pressure`는 그 기체 고도의 기압(kPa)이고, `inFlightScene`은
비행 장면이며 활성 기체가 있다는 것이다. -/
def Neighbor.Removed (n : Neighbor α) (mode : Mode) (landedOrSplashed inFlightScene : Bool)
    (pressure : α) : Prop :=
  mode = .rails ∧ n.overrideOrbit = false ∧ landedOrSplashed = false ∧ ((1 : Nat) : α) < pressure ∧
    ¬ (inFlightScene = true ∧
      n.distance < ((packDistance n.situation : Nat) : α))

end WarpModel
