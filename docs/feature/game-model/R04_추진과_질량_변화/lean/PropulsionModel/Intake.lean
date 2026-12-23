module

public import PropulsionModel.Basic

/-! 공기 흡기구. -/

@[expose] public section

namespace PropulsionModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

structure Intake (α : Type) where
  /-- m². -/
  area : α
  /-- 서 있어도 빨아들이는 속력(m/s). -/
  ownSpeed : α
  /-- 게임 `unitScalar`. -/
  scale : α
  machCurve : List (Key α)
  /-- 이보다 낮은 기압(kPa)에서는 모으지 못한다. -/
  leastPressure : α

structure IntakeInput (α : Type) where
  isOpen : Bool
  isShielded : Bool
  /-- 비어 있어야 하는 노드에 부품이 붙어 있다. -/
  isBlocked : Bool
  hasOxygen : Bool
  /-- kPa. -/
  pressure : α
  airDensity : α
  mach : α
  /-- 표면에 대한 속력. -/
  speed : α
  /-- 표면에 대한 진행 방향과 흡기구 앞 방향의 내적. -/
  facing : α

/-- 공기가 들어올 길이 있다. -/
def IntakeInput.isClear (i : IntakeInput α) : Bool := i.isOpen && !i.isShielded && !i.isBlocked

/-- 바깥 공기를 쓸 수 있다. -/
def Intake.hasUsableAir (k : Intake α) (i : IntakeInput α) : Bool :=
  i.hasOxygen && !OrderedNum.lt i.pressure k.leastPressure

/-- 초당 모으는 양. `resourceDensity`는 공기 자원 1단위의 질량(t). -/
def Intake.rate (k : Intake α) (resourceDensity : α) (i : IntakeInput α) : α :=
  if i.isClear && k.hasUsableAir i then
    greatest 0 ((clampUnit i.facing * i.speed + k.ownSpeed) *
      (k.scale * k.area * evaluate k.machCurve i.mach) * i.airDensity / resourceDensity)
  else 0

/-- 한 프레임 뒤 흡기구에 든 공기. 길이 막히면 그대로이고, 막히지 않았는데 쓸 수 있는 공기가 없으면 빈다. -/
def Intake.storedAfter (k : Intake α) (resourceDensity capacity dt : α) (i : IntakeInput α)
    (stored : α) : α :=
  if !i.isClear then stored
  else if !k.hasUsableAir i then 0
  else least capacity (stored + k.rate resourceDensity i * dt)

end PropulsionModel
