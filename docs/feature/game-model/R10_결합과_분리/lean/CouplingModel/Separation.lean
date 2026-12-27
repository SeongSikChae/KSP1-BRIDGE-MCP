module

public import CouplingModel.Basic

/-! 도킹 포트와 분리기가 떼면서 미는 힘, 벌어지는 속도, 발사 고정대. -/

@[expose] public section

namespace CouplingModel

open OrbitModel AeroModel PropulsionModel AttitudeModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 떼는 부품이 물리 프레임 하나 동안 주는 힘. -/
structure Separation (α : Type) where
  /-- 떼는 부품 자신이 받는 힘. -/
  own : List (Push α)
  /-- 떨어지는 부품마다 하나씩 받는 힘. -/
  others : List (Push α)

def Separation.ownForce (s : Separation α) : V3 α := sumVectors (s.own.map (·.force))

def Separation.otherForce (s : Separation α) : V3 α := sumVectors (s.others.map (·.force))

/-- `own`이 `force`를, `other`가 그 반대 힘을 저마다의 질량 중심에 받는다. -/
def oppositePushes (own other : PartPlace α) (force : V3 α) : Separation α :=
  ⟨[⟨own.center, force⟩], [⟨other.center, (-1 : α) • force⟩]⟩

/-- 도킹 포트를 뗄 때. `ejection`은 게임 `undockEjectionForce`, `forward`는 떼는 포트의 노드가 보는 방향이다. 두 포트가
서로 떨어질 때는 뿌리에서 먼 쪽 포트의 값을 쓰고, 편집기에서 붙여 둔 포트는 떼라고 한 포트의 값을 쓴다. -/
def portRelease (ejection : α) (forward : V3 α) (own other : PartPlace α) : Separation α :=
  oppositePushes own other ((-(ejection * 0.5)) • forward)

structure Decoupler (α : Type) where
  /-- 게임 `ejectionForce`(kN). -/
  ejection : α
  /-- 게임 `ejectionForcePercent`(%). -/
  percent : α
  /-- 게임 `automaticDir`. 두 부품의 자리에서 방향을 정한다. -/
  isAutomatic : Bool
  /-- 게임 `explosiveDir`을 부품의 자세로 돌린 것. -/
  direction : V3 α

def Decoupler.strength (d : Decoupler α) : α := d.ejection * (d.percent * 0.01)

/-- 분리기 자신이 밀리는 방향. -/
def Decoupler.away (d : Decoupler α) (own other : PartPlace α) : V3 α :=
  if d.isAutomatic then gameUnit (own.origin - other.origin) else d.direction

/-- 보통 분리기(`ModuleDecouple`). 분리할 노드에 붙은 부품이 없으면 힘을 주지 않는다. -/
def Decoupler.release (d : Decoupler α) (own : PartPlace α) : Option (PartPlace α) → Separation α
  | none => ⟨[], []⟩
  | some other => oppositePushes own other ((d.strength * 0.5) • d.away own other)

/-- 방사형 분리기(`ModuleAnchoredDecoupler`). 떨어지는 부품은 자기 질량 중심이 아니라 분리기의 자리에서 밀린다. 붙은
부품이 없어도 분리기 자신은 밀린다. -/
def Decoupler.radialRelease (d : Decoupler α) (own : PartPlace α) (hasOther : Bool) :
    Separation α :=
  let force := (d.strength * 0.5) • d.direction
  ⟨[⟨own.center, (-1 : α) • force⟩], if hasOther then [⟨own.origin, force⟩] else []⟩

/-- 모든 방향 분리기(`isOmniDecoupler`). 자식마다의 몫은 자식의 수에 1을 더한 것으로 나누고, 부모와의 몫은 자식의 수와
상관없이 절반이다. -/
def Decoupler.omniRelease (d : Decoupler α) (own : PartPlace α) (children : List (PartPlace α))
    (parent : Option (PartPlace α)) : Separation α :=
  let share := d.strength / Num.ofNat (children.length + 1)
  let pairs := children.map (fun child => oppositePushes own child (share • d.away own child)) ++
    [d.release own parent]
  ⟨pairs.flatMap (·.own), pairs.flatMap (·.others)⟩

/-- 떼는 부품이 든 기체와, 떨어지는 기체들이 힘을 받은 뒤. `others`의 차례는 `s.others`와 같다. -/
def Separation.apply (s : Separation α) (dt : α) (own : Side α) (others : List (Side α)) :
    Side α × List (Side α) :=
  (own.kicked dt s.ownForce,
    List.zipWith (fun side push => side.kicked dt push.force) others s.others)

/-- 떼는 기체와 떨어지는 기체들의 총운동량. -/
def totalMomentum (sides : Side α × List (Side α)) : V3 α :=
  sides.1.momentum + sumVectors (sides.2.map (·.momentum))

/-- 두 기체가 크기 `force`인 힘을 물리 프레임 하나 동안 서로 반대로 받아 벌어지는 속도. -/
def separationSpeed (force dt mass₁ mass₂ : α) : α := force * dt * (1 / mass₁ + 1 / mass₂)

/-- 발사 고정대를 놓은 뒤의 기체와 고정대. 접합만 풀고 힘을 주지 않는다. -/
def releaseClamp (clampMass : α) (whole : Side α) : Side α × Side α :=
  (⟨whole.mass - clampMass, whole.velocity⟩, ⟨clampMass, whole.velocity⟩)

end CouplingModel
