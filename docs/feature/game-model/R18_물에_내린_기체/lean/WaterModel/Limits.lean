module

public import WaterModel.Resistance

/-! 착수로 부서지는 한계, 잠긴 부품이 받는 압력, 흡기구와 엔진이 물속에서 받는 공기. 속도는 m/s, 압력은 kPa다. -/

@[expose] public section

namespace WaterModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 충돌 한계가 `tolerance`인 부품이 속도 `velocity`로 물에 처음 닿은 프레임에 부서진다. -/
def breaksOnEntry (tolerance : α) (up velocity : V3 α) : Bool :=
  OrderedNum.lt (tolerance * 1.2) (greatest (0.1 * velocity.norm) (-(velocity.dot up)))

/-- 원점이 물의 표면에서 `depth`(m, 0 이상) 내려간 부품이 받는 정압. `seaPressure`는 해수면의 기압이다. -/
def submergedPressure (seaPressure gravity density depth : α) : α :=
  seaPressure + gravity * depth * density

/-- 정압이 `limit`이 되는 깊이. -/
def limitDepth (seaPressure gravity density limit : α) : α :=
  (limit - seaPressure) / (gravity * density)

/-- 흡기구나 엔진의 식에 넣는 압력과 공기 밀도. -/
structure Surroundings (α : Type) where
  pressure : α
  airDensity : α

/-- 물속의 흡기구가 받는 것. 기체의 질량 중심의 고도에서 정한 공기 그대로이고 물은 들지 않는다. -/
def intakeSurroundings (a : Atmosphere α) (vesselAltitude offset : α) : Surroundings α :=
  ⟨a.pressure vesselAltitude, a.density vesselAltitude offset⟩

/-- 원점이 `depth`만큼 내려간 엔진이 받는 것. 압력에는 물이 들고 공기 밀도에는 들지 않는다. -/
def engineSurroundings (a : Atmosphere α) (vesselAltitude offset gravity density depth : α) :
    Surroundings α :=
  ⟨submergedPressure (a.pressure (-depth)) gravity density depth, a.density vesselAltitude offset⟩

end WaterModel
