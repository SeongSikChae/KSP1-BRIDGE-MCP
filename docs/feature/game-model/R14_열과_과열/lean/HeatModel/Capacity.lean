module

public import AeroModel

/-! 부품의 열 값과 열용량. 온도는 K, 열용량은 kJ/K, 열은 kW다. -/

@[expose] public section

namespace HeatModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 게임이 한 부품에 두는 세 온도. -/
structure Temperatures (α : Type) where
  inner : α
  /-- 기류에 노출된 표면. 노출된 곳이 없으면 표면 전체다. -/
  skin : α
  /-- 기류에 노출된 부품의 나머지 표면. -/
  shaded : α

/-- 부품 설정의 열 값. -/
structure HeatPart (α : Type) where
  /-- 자원을 뺀 질량(t). -/
  mass : α
  /-- 게임 `thermalMassModifier`. -/
  heatFactor : α
  skinMassPerArea : α
  /-- 게임 `skinThermalMassModifier`. -/
  skinHeatFactor : α
  conductivity : α
  /-- 게임 `heatConvectiveConstant`. -/
  convectivity : α
  emissivity : α
  absorptivity : α
  /-- 게임 `skinInternalConductionMult`. -/
  skinInnerFactor : α
  /-- 게임 `skinSkinConductionMult`. -/
  skinSkinFactor : α

/-- 열용량(kJ/K). -/
structure Capacities (α : Type) where
  inner : α
  /-- 표면 전체의 것. -/
  skin : α

/-- 부품 1 t의 온도를 1 K 올리는 열(kJ/(t·K)). -/
def standardSpecificHeat : α := 800

/-- 복사하는 넓이(m²). `faces`는 붙은 부품이 가린 뒤의 여섯 면이다. -/
def radiatingArea (faces : Faces α) : α := sumSides fun side => (faces side).area

/-- `contents`는 부품에 든 자원의 열용량이다. -/
def HeatPart.capacities (p : HeatPart α) (area contents : α) : Capacities α :=
  let specificHeat := standardSpecificHeat * p.heatFactor
  let skin := greatest 0.1 (least
    (0.001 * p.skinMassPerArea * p.skinHeatFactor * area * specificHeat)
    (p.mass * specificHeat * 0.5))
  ⟨greatest (p.mass * specificHeat + contents - skin) 0.1, skin⟩

end HeatModel
