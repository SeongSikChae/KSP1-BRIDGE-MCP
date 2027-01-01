module

public import PropulsionModel

/-! 두 안테나의 출력과 거리에서 정하는 세기, 지상국의 출력. 거리는 m이고 세기는 0과 1 사이다. -/

@[expose] public section

namespace CommModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

def maximumRange (powerA powerB : α) : α := Num.sqrt (powerA * powerB)

/-- 순정 안테나와 지상국의 세기 곡선. 가로는 `1 - 거리 / 최대 거리`다. -/
def strengthKeys : List (Key α) := [⟨0, 0, 0, 0⟩, ⟨1, 1, 0, 0⟩]

/-- 출력이 `powerA`, `powerB`인 두 안테나가 잇는 세기. 가림과 두 쪽의 배수는 넣지 않은 것이다. -/
def strength (powerA powerB distance : α) : α :=
  let range := maximumRange powerA powerB
  if OrderedNum.lt distance range then evaluate strengthKeys (1 - distance / range) else 0

/-- 추적소의 단계를 따르는 지상국의 출력. Making History의 사막 발사장과 `Larkes`의 지상국은 여기에 들지 않는다(`R17` 전제 8).
`trackingLevel`은 추적소의 단계를 0(첫 단계)과 1(마지막 단계) 사이로 적은 것이고, 시설 단계가 없는 게임에서는
1이다. `dsnModifier`는 난이도의 배수다. -/
def stationPower (trackingLevel dsnModifier : α) : α :=
  let power : α :=
    if OrderedNum.lt 0.5 trackingLevel then 250000000000
    else if OrderedNum.lt 0 trackingLevel then 50000000000
    else 2000000000
  power * dsnModifier

end CommModel
