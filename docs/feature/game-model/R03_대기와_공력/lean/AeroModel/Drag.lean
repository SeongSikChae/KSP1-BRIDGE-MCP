module

public import AeroModel.Atmosphere

/-! 부품의 여섯 면이 받는 항력. 넓이는 m², 힘은 kN이다. -/

@[expose] public section

namespace AeroModel

open OrbitModel

/-- 부품 좌표축에 나란한 여섯 면. -/
inductive Side
  | right | left | up | down | forward | back

/-- 면 하나의 넓이와 항력 계수. -/
structure Face (α : Type) where
  area : α
  coefficient : α

/-- 부품의 여섯 면(게임의 항력 상자). -/
abbrev Faces (α : Type) := Side → Face α

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

def sumSides (f : Side → α) : α := f .right + f .left + f .up + f .down + f .forward + f .back

/-- 벡터의 그 면 바깥쪽 성분. -/
def Side.component (v : V3 α) : Side → α
  | .right => v.x
  | .left => -v.x
  | .up => v.y
  | .down => -v.y
  | .forward => v.z
  | .back => -v.z

def Side.normal : Side → V3 α
  | .right => ⟨1, 0, 0⟩
  | .left => ⟨-1, 0, 0⟩
  | .up => ⟨0, 1, 0⟩
  | .down => ⟨0, -1, 0⟩
  | .forward => ⟨0, 0, 1⟩
  | .back => ⟨0, 0, -1⟩

/-- 무게를 가진 항력 상자 여럿의 가중 평균. -/
def blendFaces (cubes : List (α × Faces α)) : Faces α := fun side =>
  let total := cubes.foldr (fun c sum => c.1 + sum) 0
  let mean (f : Face α → α) := cubes.foldr (fun c sum => c.1 * f (c.2 side) + sum) 0 / total
  if isSame total 0 then ⟨0, 0⟩ else ⟨mean Face.area, mean Face.coefficient⟩

/-- 방향 `direction`을 보는 넓이. -/
def facingArea (faces : Faces α) (direction : V3 α) : α :=
  sumSides fun side => (faces side).area * clampUnit (side.component direction)

/-- 노드에 붙은 부품이 가리는 곳. `direction`은 가려지는 부품에서 본 노드의 방향이다. -/
structure Contact (α : Type) where
  direction : V3 α
  area : α

/-- 붙은 부품이 가리는 넓이. `towardNode`는 붙은 부품에서 본, 그 노드 쪽 방향이다. `hasFaceDrag`는 붙은 부품이 여섯
면의 항력을 받는다는 것이다. -/
def contactArea (hasFaceDrag : Bool) (overrideArea : Option α) (attached : Faces α)
    (towardNode : V3 α) : α :=
  let usableOverride := overrideArea.filter fun area => !OrderedNum.lt area 0
  if hasFaceDrag then usableOverride.getD (facingArea attached towardNode) else 0

/-- 노드에 붙은 부품들이 그 면에서 가리는 넓이. -/
def coveredArea (contacts : List (Contact α)) (side : Side) : α :=
  contacts.foldr (fun c sum => c.area * clampUnit (side.component c.direction) + sum) 0

/-- 넓이 `covered`가 가려진 면. -/
def Face.cover (face : Face α) (covered : α) : Face α :=
  let area := greatest 0 (face.area - covered)
  if OrderedNum.lt 0 area then
    ⟨area, greatest 0 ((face.coefficient * face.area - (face.area - area)) / area)⟩
  else ⟨0, 0.00001⟩

def coverFaces (faces : Faces α) (contacts : List (Contact α)) : Faces α := fun side =>
  (faces side).cover (coveredArea contacts side)

/-- 마하수에 따른 항력 곡선. 계수 곡선만 가로축이 항력 계수다. -/
structure DragCurves (α : Type) where
  tip : List (Key α)
  surface : List (Key α)
  tail : List (Key α)
  overall : List (Key α)
  coefficient : List (Key α)
  coefficientPower : List (Key α)

/-- 진행 방향의 바깥쪽 성분이 `component`인 면의 배수. -/
def DragCurves.directional (c : DragCurves α) (mach component : α) : α :=
  let position := (component + 1) * 0.5
  let blend (a b s : α) := a + (b - a) * s
  let middle := evaluate c.surface mach
  (if OrderedNum.lt 0.5 position then
    blend middle (evaluate c.tip mach) (clampUnit ((position - 0.5) * 2))
  else blend (evaluate c.tail mach) middle (clampUnit (position * 2))) * evaluate c.overall mach

def DragCurves.effectiveCoefficient (c : DragCurves α) (mach coefficient : α) : α :=
  if OrderedNum.lt coefficient 1 then
    Num.pow (evaluate c.coefficient coefficient) (evaluate c.coefficientPower mach)
  else coefficient

/-- 부품의 항력 면적. `flow`는 부품에서 본 진행 방향(길이 1)이다. -/
def dragArea (c : DragCurves α) (mach : α) (faces : Faces α) (flow : V3 α) : α :=
  sumSides fun side => (faces side).area * c.directional mach (side.component flow) *
    c.effectiveCoefficient mach (faces side).coefficient

/-- 밀도 × 속력에 따른 항력 보정. -/
def densitySpeedFactor (curve : List (Key α)) (density speed : α) : α :=
  evaluate curve (density * speed)

/-- 항력 면적에 동압과 밀도·속도 보정을 곱하고 더 곱하는 수. -/
def dragScale : α := 0.1 * 8

def gameDragCurves : DragCurves α where
  tip := [⟨0, 1, 0, 0⟩, ⟨0.85, 1.19, 0.6960422, 0.6960422⟩, ⟨1.1, 2.83, 0.730473, 0.730473⟩,
    ⟨5, 4, 0, 0⟩]
  surface := [⟨0, 0.02, 0, 0⟩, ⟨0.85, 0.02, 0, 0⟩, ⟨0.9, 0.0152439, -0.07942077, -0.07942077⟩,
    ⟨1.1, 0.0025, -0.005279571, -0.001936768⟩,
    ⟨2, 0.002083333, -0.00002314833, -0.00002314833⟩,
    ⟨5, 0.003333333, -0.000180556, -0.000180556⟩, ⟨25, 0.001428571, -0.0000714286, 0⟩]
  tail := [⟨0, 1, 0, 0⟩, ⟨0.85, 1, 0, 0⟩, ⟨1.1, 0.25, -0.02215106, -0.02487721⟩,
    ⟨1.4, 0.22, -0.03391732, -0.03391732⟩, ⟨5, 0.15, -0.001198566, -0.001198566⟩,
    ⟨25, 0.14, 0, 0⟩]
  overall := [⟨0, 0.5, 0, 0⟩, ⟨0.85, 0.5, 0, 0⟩, ⟨1.1, 1.3, 0, -0.008100224⟩,
    ⟨2, 0.7, -0.1104858, -0.1104858⟩, ⟨5, 0.6, 0, 0⟩, ⟨10, 0.85, 0.02198264, 0.02198264⟩,
    ⟨14, 0.9, 0.007694946, 0.007694946⟩, ⟨25, 0.95, 0, 0⟩]
  coefficient := [⟨0.05, 0.0025, 0.15, 0.15⟩, ⟨0.4, 0.15, 0.3963967, 0.3963967⟩,
    ⟨0.7, 0.35, 0.9066986, 0.9066986⟩, ⟨0.75, 0.45, 3.213604, 3.213604⟩,
    ⟨0.8, 0.66, 3.49833, 3.49833⟩, ⟨0.85, 0.8, 2.212924, 2.212924⟩, ⟨0.9, 0.89, 1.1, 1.1⟩,
    ⟨1, 1, 1, 1⟩]
  coefficientPower := [⟨0, 1, 0, 0.00715953⟩, ⟨0.85, 1.25, 0.7780356, 0.7780356⟩,
    ⟨1.1, 2.5, 0.2492796, 0.2492796⟩, ⟨5, 3, 0, 0⟩]

def gameDensitySpeedCurve : List (Key α) := [⟨0, 4, 0, -2975.412⟩,
  ⟨0.0001, 3, -251.1479, -251.1479⟩, ⟨0.01, 2, -19.63584, -19.63584⟩,
  ⟨0.1, 1.2, -0.7846036, -0.7846036⟩, ⟨1, 1, 0, 0⟩, ⟨100, 1, 0, 0⟩, ⟨200, 0.82, 0, 0⟩,
  ⟨500, 0.86, 0.0001932119, 0.0001932119⟩, ⟨1000, 0.9, 0.0000154299, 0.0000154299⟩,
  ⟨10000, 0.95, 0, 0⟩]

end AeroModel
