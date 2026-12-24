module

public import ResourceModel.Reach

/-! 배출 밸브가 탱크의 자원을 버리며 내는 힘. -/

@[expose] public section

namespace ResourceModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral

/-- 배출 밸브로 버릴 수 있는 자원. -/
structure DrainableResource (α : Type) where
  kind : ResourceKind α
  /-- 버릴 때 내는 힘의 비추력(s). -/
  isp : α

def stockDrainables : List (DrainableResource α) :=
  (stockResources.filter fun k =>
    ["LiquidFuel", "Oxidizer", "MonoPropellant", "XenonGas", "Ore"].contains k.name).map (⟨·, 5⟩)

structure DrainValve (α : Type) where
  /-- 밸브가 붙은 부품. -/
  parent : Nat
  /-- 버리기로 고른 자원. -/
  chosen : List (DrainableResource α)
  /-- 1초에 버리는 양이 `parent`의 용량에서 차지하는 비율(%). -/
  percent : α
  /-- `parent`의 탱크만 쓴다(게임 `flowMode`가 거짓). 아니면 자원의 흐름 방식을 따른다. -/
  isParentOnly : Bool
  /-- 밸브의 앞 방향(길이 1). -/
  direction : V3 α

structure DrainInput (α : Type) where
  isOn : Bool
  /-- 기체가 레일이다(게임 `packed`). -/
  isOnRails : Bool
  /-- 프레임 동안 지난 게임 시간(s). -/
  dt : α

/-- 밸브가 붙은 부품에 자원 `r`이 들어가는 용량. -/
def DrainValve.parentCapacity (v : DrainValve α) (tanks : List (Tank α))
    (r : DrainableResource α) : α :=
  total ((tanks.filter fun t => t.part == v.parent && t.resource == r.kind.name).map (·.capacity))

/-- 켜진 밸브가 자원 `r`을 요구하는 빠르기(단위/s). -/
def DrainValve.rate (v : DrainValve α) (tanks : List (Tank α)) (r : DrainableResource α) : α :=
  v.parentCapacity tanks r * v.percent / 100

/-- 자원 `r`을 버릴 때 쓰는 탱크. -/
def DrainValve.supply (v : DrainValve α) (w : Plumbing) (r : DrainableResource α) : Supply :=
  (if v.isParentOnly then .ownPart else r.kind.mode).supply r.kind.name w v.parent

/-- 한 프레임에 자원 `r`을 요구하는 양. -/
def DrainValve.request (v : DrainValve α) (i : DrainInput α) (tanks : List (Tank α))
    (r : DrainableResource α) : α :=
  if i.isOn then v.rate tanks r * i.dt else 0

structure DrainFrame (α : Type) where
  /-- 기체를 미는 힘(kN). -/
  force : V3 α
  tanks : List (Tank α)

/-- `resources`를 차례로 버린 한 물리 프레임. -/
def DrainValve.frameFrom (v : DrainValve α) (w : Plumbing) (i : DrainInput α) :
    List (DrainableResource α) → List (Tank α) → DrainFrame α
  | [], tanks => ⟨zeroVector, tanks⟩
  | r :: rest, tanks =>
    let supply := v.supply w r
    let request := v.request i tanks r
    let thrust := if i.isOnRails then 0
      else r.isp * standardGravity * (supply.received request tanks * r.kind.density) / i.dt
    let others := v.frameFrom w i rest (supply.draw request tanks)
    ⟨thrust • v.direction + others.force, others.tanks⟩

/-- 밸브의 한 물리 프레임. -/
def DrainValve.frame (v : DrainValve α) (w : Plumbing) (i : DrainInput α)
    (tanks : List (Tank α)) : DrainFrame α :=
  v.frameFrom w i v.chosen tanks

/-- 프레임을 이어서 한 뒤의 탱크. -/
def DrainValve.after (v : DrainValve α) (w : Plumbing) (inputs : List (DrainInput α))
    (tanks : List (Tank α)) : List (Tank α) :=
  inputs.foldl (fun left i => (v.frame w i left).tanks) tanks

end ResourceModel
