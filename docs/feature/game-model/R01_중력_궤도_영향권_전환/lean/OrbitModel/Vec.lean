module

public import OrbitModel.Num

@[expose] public section

namespace OrbitModel

structure V3 (α : Type) where
  x : α
  y : α
  z : α
  deriving Repr

/-- 기준 천체의 중심에서 본 위치와 속도. -/
structure State (α : Type) where
  r : V3 α
  v : V3 α
  deriving Repr

variable {α : Type} [Num α]

instance : Add (V3 α) := ⟨fun a b => ⟨a.x + b.x, a.y + b.y, a.z + b.z⟩⟩
instance : Sub (V3 α) := ⟨fun a b => ⟨a.x - b.x, a.y - b.y, a.z - b.z⟩⟩
instance : SMul α (V3 α) := ⟨fun c a => ⟨c * a.x, c * a.y, c * a.z⟩⟩

def V3.dot (a b : V3 α) : α := a.x * b.x + a.y * b.y + a.z * b.z

def V3.cross (a b : V3 α) : V3 α :=
  ⟨a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x⟩

def V3.norm (a : V3 α) : α := Num.sqrt (a.dot a)

end OrbitModel
