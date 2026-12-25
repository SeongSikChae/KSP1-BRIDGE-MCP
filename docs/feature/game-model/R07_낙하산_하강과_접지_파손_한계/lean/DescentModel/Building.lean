module

public import AeroModel

/-! 발사대·활주로 같은 건물 조각이 충돌로 받는 피해와 무너짐. -/

@[expose] public section

namespace DescentModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 건물에 부딪힌 부품. 속도는 강체의 속도다. -/
structure StrikingPart (α : Type) where
  /-- 게임이 충돌 알림을 받은 때의 속도. 부딪히기 전의 속도와 같다고 두지 않는다. -/
  velocity : V3 α
  /-- 게임이 기체에 저장해 둔 속도. 충돌로 갈라져 나온 기체가 아니면 그 물리 계산보다 앞서 구한 것이다. -/
  craftVelocity : V3 α
  /-- 기체 전체의 질량(t). -/
  craftMass : α

/-- 건물 조각이 겪은 충돌. -/
structure BuildingImpact (α : Type) where
  /-- 충돌 알림에 든 상대 속도(Unity `Collision.relativeVelocity`). -/
  relativeVelocity : V3 α
  /-- 닿은 점마다의 법선(길이 1). -/
  normals : List (V3 α)
  /-- 부딪힌 강체의 질량(t). -/
  mass : α
  /-- 부딪힌 것이 부품이 아니면 `none`이다. -/
  part : Option (StrikingPart α)
  /-- 난이도 설정의 건물 피해 배수. -/
  difficulty : α

/-- 닿은 점의 법선 가운데 상대 속도와 가장 나란한 것. -/
def BuildingImpact.normal (i : BuildingImpact α) : V3 α :=
  let along (n : V3 α) : α := Num.abs (n.dot (unit i.relativeVelocity))
  (i.normals.foldr (fun n (best : α × V3 α) =>
    if OrderedNum.lt best.1 (along n) then (along n, n) else best) (-1, zeroVector)).2

/-- 피해를 정하는 빠르기와 그 방향. 앞의 것은 상대 속력의 제곱에서 시작해, 4배가 부품의 속력보다 크면 부품의 속력으로,
이어 4배가 기체 속력의 제곱보다 크면 기체 속력의 제곱으로 바뀐다. -/
def BuildingImpact.severity (i : BuildingImpact α) : α × V3 α :=
  let relative := (i.relativeVelocity.dot i.relativeVelocity, i.relativeVelocity)
  match i.part with
  | none => relative
  | some p =>
    let byPart := if OrderedNum.lt p.velocity.norm (relative.1 * 4) then
      (p.velocity.norm, p.velocity) else relative
    if OrderedNum.lt (p.craftVelocity.dot p.craftVelocity) (byPart.1 * 4) then
      (p.craftVelocity.dot p.craftVelocity, p.craftVelocity) else byPart

/-- 부딪힌 각도의 배수. `along`은 속도의 방향과 법선의 내적이다. -/
def angleFactor (along : α) : α :=
  let angle := Num.abs along * 1.5707
  let sine := Num.sin angle
  let cosine := Num.cos angle
  (sine * sine * sine + (1 - cosine * cosine * cosine)) / 2

/-- 충돌 한 번의 피해. `isDamaged`는 앞서 받은 피해가 남아 있다는 뜻이다. -/
def BuildingImpact.damage (i : BuildingImpact α) (isDamaged : Bool) : α :=
  let (amount, velocity) := i.severity
  let factor := angleFactor (i.normal.dot (unit velocity)) * i.difficulty
  match i.part, isDamaged with
  | some p, true => p.craftVelocity.dot p.craftVelocity * p.craftMass * factor
  | _, _ => amount * i.mass * factor

/-- 건물 조각의 지금. -/
structure Building (α : Type) where
  /-- 조각의 값 `impactMomentumThreshold`. -/
  limit : α
  /-- 무너지지 않을 가장 큰 피해가 모두 사라지는 데 걸리는 시간(s). -/
  decayTime : α
  damage : α
  isIntact : Bool
  /-- 충돌을 무시하는 남은 시간(s). -/
  ignoring : α

/-- 피해가 이보다 크면 무너진다. -/
def Building.collapseDamage (b : Building α) : α := b.limit * 0.75

/-- 건물이 피해를 받는지. -/
structure Protection (α : Type) where
  /-- 난이도 설정 "무너지지 않는 시설". -/
  isIndestructible : Bool
  /-- 비행 장면에서 조종하는 기체가 처음 레일에서 나온 뒤 지난 시간(s). 아직이면 `none`이다. -/
  sinceOffRails : Option α

def Protection.isOn (p : Protection α) : Bool :=
  p.isIndestructible || p.sinceOffRails.all fun time => OrderedNum.lt time 1

/-- 피해 `amount`를 받은 뒤의 건물. 100 이하의 피해는 쌓이지 않는다. -/
def Building.hurt (b : Building α) (isProtected : Bool) (amount : α) : Building α :=
  if isProtected || !OrderedNum.lt 100 amount then b
  else
    let damage := b.damage + amount
    { b with
      damage
      isIntact := b.isIntact && !OrderedNum.lt b.collapseDamage damage }

/-- 충돌 하나 뒤의 건물. -/
def Building.strike (b : Building α) (p : Protection α) (i : BuildingImpact α) : Building α :=
  if i.normals.isEmpty || OrderedNum.lt 0 b.ignoring then b
  else b.hurt p.isOn (i.damage (OrderedNum.lt 0 b.damage))

/-- 길이 `dt`(s)인 물리 프레임 하나 동안 피해가 줄어든 건물. -/
def Building.rest (b : Building α) (dt : α) : Building α :=
  { b with
    ignoring := if OrderedNum.lt 0 b.ignoring then b.ignoring - dt else b.ignoring
    damage := if OrderedNum.lt 0 b.damage then
      greatest 0 (b.damage - b.collapseDamage / b.decayTime * dt) else b.damage }

/-- 조종하는 기체가 착지했거나 물에 뜬 채 물리가 켜졌거나 도킹한 때의 건물. 2초 동안 충돌을 무시한다. 물리가 켜진 때는
게임 설정 `PHYSICS_EASE`가 켜져 있을 때만 든다. -/
def Building.ease (b : Building α) : Building α := { b with ignoring := greatest b.ignoring 2 }

/-- 물리 프레임 하나와 그 프레임의 충돌들. -/
structure BuildingFrame (α : Type) where
  dt : α
  protection : Protection α
  impacts : List (BuildingImpact α)

def Building.frame (b : Building α) (f : BuildingFrame α) : Building α :=
  f.impacts.foldl (fun b i => b.strike f.protection i) (b.rest f.dt)

def Building.after (b : Building α) (frames : List (BuildingFrame α)) : Building α :=
  frames.foldl Building.frame b

end DescentModel
