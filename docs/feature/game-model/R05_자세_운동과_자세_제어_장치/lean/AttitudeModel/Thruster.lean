module

public import AttitudeModel.Motion

/-! RCS의 회전 입력, 회전력, 정밀 모드. -/

@[expose] public section

namespace AttitudeModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 플레이어가 RCS에 켜 둔 회전 축. -/
structure RcsAxes where
  usesPitch : Bool
  usesRoll : Bool
  usesYaw : Bool

/-- 기체의 조종 입력 `control`에서 정한, RCS의 회전 입력. -/
def rcsTurn (s : RcsAxes) (control : V3 α) : V3 α :=
  let followed (isUsed : Bool) (input : α) :=
    if isUsed && !OrderedNum.lt (Num.abs input) rcsDeadZone then input else 0
  ⟨followed s.usesPitch control.x, followed s.usesRoll control.y, followed s.usesYaw control.z⟩

/-- 질량 중심에서 `offset`에 있고 `direction`(길이 1)으로 분사하는 노즐의 지레 거리(m). -/
def leverDistance (offset direction : V3 α) : α :=
  let along := offset.dot direction / offset.norm
  Num.sqrt (1 - along * along) * offset.norm

/-- 정밀 모드가 노즐의 입력에 곱하는 배율. -/
def precisionShare (offset direction : V3 α) : α :=
  let lever := leverDistance offset direction
  if OrderedNum.lt 1 lever then 1 / lever else 1

/-- 질량 중심에서 `offset`에 있고 `direction`으로 분사하는 노즐. -/
def nozzleAt (isPrecise : Bool) (offset direction : V3 α) : RcsNozzle α :=
  ⟨direction, offset, if isPrecise then precisionShare offset direction else 1⟩

/-- 노즐들이 차례로 추진제를 받아 기체를 미는 힘. 자리는 질량 중심 `center`에 노즐의 자리를 더한 것이다. -/
def rcsPushesFrom (r : Rcs α) (i : RcsInput α) (center : V3 α) :
    List (RcsNozzle α) → List (Propellant α) → List (Push α)
  | [], _ => []
  | n :: rest, propellants =>
    let one := r.nozzleFrame i propellants (n.input i)
    ⟨center + n.offset, (-one.thrust) • n.direction⟩ ::
      rcsPushesFrom r i center rest one.propellants

def rcsPushes (r : Rcs α) (i : RcsInput α) (center : V3 α) (propellants : List (Propellant α)) :
    List (Push α) :=
  rcsPushesFrom r i center r.nozzles propellants

end AttitudeModel
