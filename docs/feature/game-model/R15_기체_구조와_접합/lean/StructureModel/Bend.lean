module

public import StructureModel.Joint

/-! 한 줄로 이어진 부품이 한 평면에서 옆으로 받는 힘에 휘는 것과, 그 휜 모양이 흔들리는 대략의 주기. 힘은 kN, 회전력은 kN·m,
질량은 t, 관성은 t·m², 길이는 m, 각도는 rad, 시간은 s다. -/

@[expose] public section

namespace StructureModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 한 줄로 이어진 부품 하나와, 그것을 안쪽 부품이나 붙들린 곳에 잇는 접합. 자리는 줄을 따라 바깥쪽으로 잰다. -/
structure Link (α : Type) where
  hold : Hold α
  /-- 접합의 자리. 접점이 한 곳에 있으면 그곳이다. -/
  jointAt : α
  /-- 질량 중심의 자리. -/
  center : α
  mass : α
  /-- 휘는 평면에서 질량 중심 둘레로 도는 관성. -/
  inertia : α
  /-- 질량 중심에 줄과 직각으로 받는 힘. -/
  force : α
  /-- 휘는 평면에서 부품을 돌리는 회전력. 안쪽에서 바깥쪽을 `force`의 양의 쪽으로 돌리는 것이 양이다. -/
  torque : α

/-- `links`가 받는 것이 자리 `place`를 꺾는 회전력. -/
def momentAt (place : α) (links : List (Link α)) : α :=
  total (links.map fun l => l.force * (l.center - place) + l.torque)

/-- 휜 부품 하나. -/
structure Bent (α : Type) where
  /-- 안쪽 접합을 꺾는 회전력. -/
  moment : α
  /-- 안쪽 접합이 꺾인 각도. -/
  kink : α
  /-- 곧은 줄에서 기운 각도. -/
  tilt : α
  /-- 질량 중심이 힘의 쪽으로 처진 거리. -/
  drop : α

/-- 안쪽에서 이미 `tilt`만큼 기운 줄의 나머지. 안쪽 접합들의 꺾인 각도 × 자리의 합이 `offset`이다. -/
def bendFrom (tilt offset : α) : List (Link α) → List (Bent α)
  | [] => []
  | l :: rest =>
    let moment := momentAt l.jointAt (l :: rest)
    let kink := l.hold.give moment
    let tilt := tilt + kink
    let offset := offset + kink * l.jointAt
    ⟨moment, kink, tilt, tilt * l.center - offset⟩ :: bendFrom tilt offset rest

/-- 첫 접합이 붙들린 줄의 휨. 목록은 안쪽부터 적는다. -/
def bend (links : List (Link α)) : List (Bent α) := bendFrom 0 0 links

/-- 가장 바깥 부품의 기울기. -/
def tipTilt (links : List (Link α)) : α := ((bend links).getLast?.map Bent.tilt).getD 0

/-! ## 붙들리지 않은 기체 -/

/-- 줄 전체의 질량, 질량 중심의 자리, 그 둘레의 관성. -/
structure Whole (α : Type) where
  mass : α
  center : α
  inertia : α

def whole (links : List (Link α)) : Whole α :=
  let mass := total (links.map (·.mass))
  let center := total (links.map fun l => l.mass * l.center) / mass
  ⟨mass, center, total (links.map fun l =>
    l.mass * (l.center - center) * (l.center - center) + l.inertia)⟩

/-- 붙들리지 않은 줄에서 부품을 휘게 하는 것만 남긴 줄. 받는 힘과 회전력에서 줄 전체를 함께 밀고 돌리는 몫을 뺀다. 첫 부품에는
안쪽 접합이 없다. -/
def afloat (links : List (Link α)) : List (Link α) :=
  let w := whole links
  let push := total (links.map (·.force)) / w.mass
  let spin := momentAt w.center links / w.inertia
  let relieved := links.map fun l =>
    { l with
      force := l.force - l.mass * (push + spin * (l.center - w.center))
      torque := l.torque - l.inertia * spin }
  match relieved with
  | [] => []
  | first :: rest => { first with hold := .fixed } :: rest

/-! ## 흔들림의 주기 -/

/-- 휜 모양에서 줄 전체가 함께 옮겨 가고 돈 몫을 뺀 것. 뺀 모양대로 흔들리면 줄 전체의 운동량과 각운동량이 0이다. -/
def recentered (links : List (Link α)) (shape : List (Bent α)) : List (Bent α) :=
  let w := whole links
  let shift := total (List.zipWith (fun l b => l.mass * b.drop) links shape) / w.mass
  let spin := total (List.zipWith
    (fun l b => l.mass * b.drop * (l.center - w.center) + l.inertia * b.tilt) links shape) / w.inertia
  List.zipWith (fun l b =>
    { b with
      tilt := b.tilt - spin
      drop := b.drop - (shift + spin * (l.center - w.center)) }) links shape

/-- 모양 `shape`로 흔들리는 줄의 주기의 어림(레일리). 접합에 든 것과 움직임에 든 것의 비로 정한다. 꺾인 접합이 없으면 없다. -/
def shapePeriod (links : List (Link α)) (strain : α) (shape : List (Bent α)) : Option α :=
  let motion := total (List.zipWith
    (fun l b => l.mass * b.drop * b.drop + l.inertia * b.tilt * b.tilt) links shape)
  if OrderedNum.lt 0 strain then some (2 * Num.pi * Num.sqrt (motion / strain)) else none

/-- 접합마다 꺾는 회전력 × 꺾인 각도의 합. -/
def strainOf (shape : List (Bent α)) : α := total (shape.map fun b => b.kink * b.moment)

/-- 첫 접합이 붙들린 줄의 가장 느린 흔들림의 주기를, `links`가 받는 힘에 휜 모양으로 어림한 것. -/
def heldPeriod (links : List (Link α)) : Option α :=
  let shape := bend links
  shapePeriod links (strainOf shape) shape

/-- 붙들리지 않은 줄의 가장 느린 흔들림의 주기를, `links`가 받는 힘에 휜 모양으로 어림한 것. -/
def freePeriod (links : List (Link α)) : Option α :=
  let shape := bend (afloat links)
  shapePeriod links (strainOf shape) (recentered links shape)

end StructureModel
