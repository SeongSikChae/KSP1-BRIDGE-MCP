module

public import PropulsionModel

/-! 기체의 안테나들을 합친 출력. -/

@[expose] public section

namespace CommModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 펴져 있는 안테나. -/
structure Antenna (α : Type) where
  power : α
  /-- 중계 안테나다. 아니면 보통 안테나(내장과 직접)다. -/
  isRelay : Bool
  /-- 다른 안테나와 합쳐진다(게임 `antennaCombinable`). -/
  isCombinable : Bool
  /-- 게임 `antennaCombinableExponent`. -/
  exponent : α

def strongest (antennas : List (Antenna α)) : α :=
  antennas.foldr (fun a most => greatest a.power most) 0

def powerSum (antennas : List (Antenna α)) : α := total (antennas.map (·.power))

/-- 합쳐지는 안테나들을 합친 출력. 지수는 출력으로 가중한 평균이다. -/
def combinedPower (antennas : List (Antenna α)) : α :=
  let most := strongest antennas
  let sum := powerSum antennas
  if OrderedNum.lt 0 most then
    most * Num.pow (sum / most) (total (antennas.map fun a => a.power * a.exponent) / sum)
  else 0

/-- 통신망이 보는 기체나 지상국의 두 출력. -/
structure Powers (α : Type) where
  /-- 보통 출력. 상대의 중계 출력과만 이어진다. -/
  direct : α
  /-- 중계 출력. -/
  relay : α

/-- 기체의 두 출력. `rangeModifier`는 난이도의 배수다. 보통 안테나가 하나도 없는 기체의 중계 안테나들은 지수 없이 더해진다. -/
def craftPowers (rangeModifier : α) (antennas : List (Antenna α)) : Powers α :=
  let directs := antennas.filter (!·.isRelay)
  let relays := antennas.filter (·.isRelay)
  let combinable (group : List (Antenna α)) := group.filter (·.isCombinable)
  let direct :=
    if directs.any (·.isCombinable) then
      greatest (combinedPower (combinable antennas)) (strongest directs)
    else strongest directs
  let joinedRelays :=
    if directs.isEmpty then powerSum (combinable relays) else combinedPower (combinable relays)
  ⟨direct * rangeModifier, greatest joinedRelays (strongest relays) * rangeModifier⟩

end CommModel
