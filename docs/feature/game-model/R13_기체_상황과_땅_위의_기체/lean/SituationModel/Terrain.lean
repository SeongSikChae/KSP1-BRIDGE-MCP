module

public import OrbitModel.Real

/-! 지형 위 높이, 지형 높이의 상한, 지형 아래로 내려간 기체의 제거. -/

@[expose] public section

namespace SituationModel

open OrbitModel

variable {α : Type} [Num α]

/-! ## 지형 높이 -/

/-- 천체의 한 방향에서 지형을 만드는 단계 하나. -/
structure TerrainStep (α : Type) where
  /-- 이 단계가 표면을 올리는 높이(m). 낮추면 음수다. -/
  change : α
  /-- 이 단계가 스스로 말한 최고 높이(m, 게임 `GetVertexMaxHeight`). -/
  declared : α
  deriving Repr

/-- 그 방향의 표면 반지름(m). `radius`는 천체의 반지름이다. -/
def surfaceRadius (radius : α) (steps : List (TerrainStep α)) : α :=
  steps.foldl (fun height step => height + step.change) radius

/-- 게임이 지형의 최고 반지름으로 쓰는 값(m, 게임 `PQS.radiusMax`). -/
def highestRadius (radius : α) (steps : List (TerrainStep α)) : α :=
  steps.foldl (fun height step => height + step.declared) radius

/-! ## 지형 위 높이 -/

variable [LT α] [DecidableLT α]

/-- 게임이 높이를 구하지 못했다는 뜻으로 쓰는 값. -/
def missing : α := -Num.ofNat 1

/-- 높이가 `missing`이다. 게임은 실제로 −1 m인 높이와 가리지 않는다. -/
def IsMissing (height : α) : Prop := ¬height < missing ∧ ¬missing < height

instance (height : α) : Decidable (IsMissing height) := inferInstanceAs (Decidable (_ ∧ _))

/-- 높이를 구하는 데 보는 값. -/
structure HeightInput (α : Type) where
  isLoaded : Bool
  isPacked : Bool
  isLandedOrSplashed : Bool
  altitude : α
  /-- 기체에서 아래로 잰 지면까지의 거리(m). 닿지 않으면 `none`. -/
  measured : Option α
  /-- 기체 아래 지형의 고도(m). 지형이 없는 천체면 `none`. -/
  surface : Option α
  /-- 앞서 구한 `Heights.distance`. 저장에서 만든 기체의 첫 계산에서는 저장된 `heightFromTerrain`이다. -/
  previous : α

/-- 게임이 기체마다 적어 두는 높이. -/
structure Heights (α : Type) where
  /-- 게임 `heightFromTerrain`(m). -/
  distance : α
  /-- 기체 아래 지형의 고도(m, 게임 `terrainAltitude`). -/
  terrain : α
  /-- 지형이나 해수면 위의 높이(m, 게임 `radarAltitude`). -/
  radar : α
  deriving Repr

/-- 이번에 쓰는, 아래로 잰 거리. 구하지 못했으면 `missing`이다. -/
def HeightInput.reach (x : HeightInput α) : α :=
  if x.isLoaded && !x.isPacked then x.measured.getD missing
  else if x.isLandedOrSplashed then x.previous
  else missing

/-- 게임이 구한 높이. -/
def HeightInput.heights (x : HeightInput α) : Heights α :=
  if IsMissing x.reach then
    let terrain := x.surface.getD missing
    ⟨x.altitude, terrain,
      if terrain < Num.ofNat 0 then x.altitude else x.altitude - terrain⟩
  else
    ⟨x.reach, x.altitude - x.reach,
      if x.altitude < Num.ofNat 0 ∨ x.reach < x.altitude then x.reach else x.altitude⟩

/-! ## 지형 아래의 기체 -/

/-- 기체 하나가 지형 아래로 내려갔는지 보는 값. -/
structure DepthCheck (α : Type) where
  isLoaded : Bool
  isLandedOrSplashed : Bool
  /-- 기체가 장면에 만들어진 뒤 물리를 붙들어 두는 프레임이 끝났다. -/
  isHoldOver : Bool
  altitude : α
  /-- `Heights.terrain`. -/
  terrain : α

/-- 고도가 이보다 낮으면 제거된다(m). -/
def DepthCheck.lowest (x : DepthCheck α) : α :=
  if IsMissing x.terrain then
    if x.isLoaded then -Num.ofNat 250 else -decimal 1 1
  else x.terrain

/-- 지형 아래로 내려간 기체에 일어나는 일. -/
inductive Burial where
  | spared
  /-- 뿌리 부품이 터진다. -/
  | rootExplodes
  /-- 기체가 승무원과 함께 사라진다. -/
  | vesselRemoved
  deriving DecidableEq, Repr

def DepthCheck.burial (x : DepthCheck α) : Burial :=
  if !x.isLandedOrSplashed && x.isHoldOver && decide (x.altitude < x.lowest) then
    if x.isLoaded then .rootExplodes else .vesselRemoved
  else .spared

end SituationModel
