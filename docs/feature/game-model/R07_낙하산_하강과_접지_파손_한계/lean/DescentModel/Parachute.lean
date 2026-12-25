module

public import DescentModel.Heat

/-! 낙하산의 상태, 펴지는 시간, 상태마다의 항력 상자. -/

@[expose] public section

namespace DescentModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

inductive ChutePhase
  /-- 접힘 -/
  | stowed
  /-- 대기: 펴라는 명령을 받고 조건을 기다린다. -/
  | armed
  /-- 반펼침 -/
  | semiDeployed
  /-- 펼침 -/
  | deployed
  /-- 잘림 -/
  | cut
  deriving DecidableEq, Repr

/-- 낙하산 부품의 값과 플레이어가 정하는 설정. -/
structure ChuteSettings (α : Type) where
  /-- 반펼침이 되는 기압(atm). -/
  minPressure : α
  /-- 펼침 고도(m). -/
  deployAltitude : α
  /-- 대칭 하나마다 벌어지는 각(°). -/
  spreadAngle : α
  /-- 펴도 되는 가장 위험한 판정(0 안전, 1 위험할 수 있음, 2 위험). -/
  allowedRisk : Nat
  /-- 착지했거나 물에 뜬 뒤 이보다 느리면 잘리는 속력(m/s). -/
  autoCutSpeed : α
  /-- 반펼침 애니메이션의 길이(s)와 재생 속도. -/
  semiLength : α
  semiSpeed : α
  /-- 펼침 애니메이션의 길이(s)와 재생 속도. -/
  fullLength : α
  fullSpeed : α
  heat : CanopyHeat α

/-- 낙하산 하나의 지금. -/
structure Chute (α : Type) where
  phase : ChutePhase
  /-- 반펼침과 펼침에서, 그 상태가 된 뒤 레일이 아닌 프레임에서 지난 시간(s). -/
  elapsed : α
  /-- 캐노피의 온도(K). -/
  temperature : α

/-- 물리 프레임 하나에서 낙하산이 보는 값. -/
structure ChuteSurroundings (α : Type) where
  /-- 부품 자리의 정압(kPa). -/
  staticPressure : α
  air : Airflow α
  /-- 부품 자리의 공기 밀도(kg/m³). -/
  partDensity : α
  /-- 물에 떠 있을 때 캐노피가 되는 온도(K). -/
  airTemperature : α
  /-- 부품의 표면 속력(m/s). -/
  speed : α
  /-- 부품의 해발 고도(m). -/
  altitude : α
  /-- 부품에서 바로 아래 지면이나 지상 구조물까지의 거리(m). 아래에 없으면 `none`이다. -/
  groundDistance : Option α
  isShielded : Bool
  isLanded : Bool
  isSplashed : Bool
  isOnRails : Bool
  /-- 레일에서 나온 때와 다른 기체로 갈라져 나온 때 가운데 늦은 때부터 지난 시간(s). -/
  sinceUnpackedOrSplit : α
  /-- 프레임의 길이(s). -/
  dt : α

/-- 펴라는 명령. 접힌 낙하산만, 공기 흐름에서 가려져 있지 않을 때 받는다. -/
def Chute.arm (c : Chute α) (isShielded : Bool) : Chute α :=
  if c.phase = .stowed ∧ isShielded = false then { c with phase := .armed, elapsed := 0 } else c

/-- 상태마다 애니메이션이 진행된 비율(0과 1 사이). -/
def ChuteSettings.progress (s : ChuteSettings α) (c : Chute α) : α :=
  match c.phase with
  | .semiDeployed => clampUnit (c.elapsed * s.semiSpeed / s.semiLength)
  | .deployed => clampUnit (c.elapsed * s.fullSpeed / s.fullLength)
  | _ => 0

/-- 지금 상태의 애니메이션이 끝났다. -/
def ChuteSettings.isDone (s : ChuteSettings α) (c : Chute α) : Bool :=
  !OrderedNum.lt (s.progress c) 1

/-- 해발 고도나 아래 지면까지의 거리가 펼침 고도 안이다. -/
def ChuteSettings.isLow (s : ChuteSettings α) (i : ChuteSurroundings α) : Bool :=
  OrderedNum.lt i.altitude s.deployAltitude ||
    i.groundDistance.any fun distance => !OrderedNum.lt s.deployAltitude distance

/-- 대기하는 낙하산이 이 프레임에 반펼침이 된다. -/
def ChuteSettings.opens (s : ChuteSettings α) (i : ChuteSurroundings α) (c : Chute α) : Bool :=
  (OrderedNum.lt s.minPressure (i.staticPressure / 101.325) || s.isLow i) &&
    OrderedNum.lt 1 (i.speed * i.speed) &&
    (s.heat.safety i.air i.sinceUnpackedOrSplit c.temperature).rank ≤ s.allowedRisk

def ChuteSurroundings.isGrounded (i : ChuteSurroundings α) : Bool := i.isLanded || i.isSplashed

/-- 반쯤이나 다 펴진 낙하산이 레일이 아닌 프레임에서 잘리지 않을 때, 그 프레임이 끝날 때의 캐노피 온도. -/
def ChuteSettings.temperatureAfter (s : ChuteSettings α) (i : ChuteSurroundings α) (c : Chute α) :
    α :=
  if i.isSplashed then i.airTemperature
  else if i.isShielded then c.temperature
  else s.heat.after i.air i.dt c.temperature

/-- 반쯤이나 다 펴진 낙하산이 이 프레임에 잘린다. -/
def ChuteSettings.cuts (s : ChuteSettings α) (i : ChuteSurroundings α) (c : Chute α) : Bool :=
  (OrderedNum.lt (i.speed * i.speed) (s.autoCutSpeed * s.autoCutSpeed) && i.isGrounded) ||
    isSame i.partDensity 0 ||
    (!i.isSplashed && !i.isShielded &&
      OrderedNum.lt s.heat.maxTemperature (s.temperatureAfter i c))

/-- 레일이 아닌 프레임에서 `elapsed`를 늘리고, 반펼침이 끝났고 펼침 고도 안이면 펼침으로 넘긴다. -/
def ChuteSettings.unfold (s : ChuteSettings α) (i : ChuteSurroundings α) (c : Chute α) : Chute α :=
  let later := { c with elapsed := c.elapsed + i.dt }
  if c.phase = .semiDeployed ∧ s.isDone later = true ∧ s.isLow i = true then
    { c with phase := .deployed, elapsed := 0 }
  else later

/-- 물리 프레임 하나 뒤의 낙하산. -/
def ChuteSettings.frame (s : ChuteSettings α) (i : ChuteSurroundings α) (c : Chute α) : Chute α :=
  match c.phase with
  | .armed =>
    if !i.isOnRails && s.opens i c then { c with phase := .semiDeployed, elapsed := 0 } else c
  | .semiDeployed | .deployed =>
    if i.isOnRails then if i.isGrounded then { c with phase := .cut } else c
    else if s.cuts i c then { c with phase := .cut }
    else { s.unfold i c with temperature := s.temperatureAfter i c }
  | _ => c

/-- 낙하산의 세 항력 상자. -/
structure ChuteBoxes (α : Type) where
  packed : Faces α
  semiDeployed : Faces α
  deployed : Faces α

/-- 세 항력 상자의 무게. -/
structure BoxWeights (α : Type) where
  packed : α
  semiDeployed : α
  deployed : α

/-- 애니메이션의 진행에서 정한 세 상자의 무게. -/
def ChuteSettings.weights (s : ChuteSettings α) (c : Chute α) : BoxWeights α :=
  let opened := Num.pow (s.progress c) 2.5
  match c.phase with
  | .semiDeployed => ⟨1 - opened, opened, 0⟩
  | .deployed => ⟨0, 1 - opened, opened⟩
  | _ => ⟨1, 0, 0⟩

/-- 노드에 붙은 부품이 낙하산을 가리는 넓이에 곱하는 수. -/
def Chute.coverScale (c : Chute α) : α :=
  match c.phase with
  | .semiDeployed => if OrderedNum.lt 0 c.elapsed then 0 else 1
  | .deployed => 0
  | _ => 1

/-- 무게를 준 세 상자의 여섯 면. 낙하산이 노드로 붙은 이웃 부품을 가리는 넓이도 이 면에서 구한다. -/
def ChuteSettings.blendedFaces (s : ChuteSettings α) (boxes : ChuteBoxes α) (c : Chute α) :
    Faces α :=
  let w := s.weights c
  blendFaces [(w.packed, boxes.packed), (w.semiDeployed, boxes.semiDeployed),
    (w.deployed, boxes.deployed)]

/-- 낙하산의 여섯 면에서 붙은 부품이 가린 곳을 뺀 것. -/
def ChuteSettings.faces (s : ChuteSettings α) (boxes : ChuteBoxes α) (contacts : List (Contact α))
    (c : Chute α) : Faces α :=
  coverFaces (s.blendedFaces boxes c)
    (contacts.map fun contact => { contact with area := contact.area * c.coverScale })

end DescentModel
