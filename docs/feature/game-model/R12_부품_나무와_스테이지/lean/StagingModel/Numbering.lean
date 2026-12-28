module

public import StagingModel.Tree

/-! 부품 나무에서 스테이지 번호를 매기는 규칙. -/

@[expose] public section

namespace StagingModel

/-- 부품이 번호에 주는 것. 앞의 여섯은 부품 설정의 값이다. -/
structure StageSettings where
  /-- 스테이지 목록에 아이콘이 있는 부품이다. -/
  hasIcon : Bool
  /-- 자기 번호에 더하는 값(게임 `stageOffset`). -/
  ownOffset : Int
  /-- 자식의 번호에 더하는 값(게임 `childStageOffset`). -/
  childOffset : Int
  /-- 자기 번호 앞에 하나를 더 센다(게임 `stageBefore`). -/
  countsBefore : Bool
  /-- 자기 번호 뒤에 하나를 더 센다(게임 `stageAfter`). -/
  countsAfter : Bool
  /-- 게임 `inverseStageCarryover`. -/
  passesDown : Bool
  /-- 스테이지가 켜져 있다(게임 `stagingOn`). -/
  isOn : Bool

/-- 자기 번호를 갖는 부품이다. 그 밖의 부품은 위에서 물려받는다. -/
def StageSettings.isStaged (s : StageSettings) : Bool := s.hasIcon && s.isOn

/-- 위에서 `arriving`이 내려온 부품의 기본 번호. -/
def StageSettings.ownDefault (s : StageSettings) (arriving : Int) : Int :=
  max 0 (arriving + if s.hasIcon then s.ownOffset else 0) +
    if s.hasIcon && s.countsBefore then 1 else 0

/-- 위에서 `arriving`이 내려온 부품이 자식에게 내려보내는 값. -/
def StageSettings.sendsDown (s : StageSettings) (arriving : Int) : Int :=
  max 0 (s.ownDefault arriving + (if s.hasIcon && s.countsAfter then 1 else 0) +
    if s.hasIcon then s.childOffset else 0)

/-- 뿌리까지의 부품이 `path`인 부품이 자식에게 내려보내는 값. 뿌리에는 -1이 내려온다. -/
def sentDown (settings : Nat → StageSettings) : List Nat → Int
  | [] => -1
  | part :: above => (settings part).sendsDown (sentDown settings above)

/-- 뿌리까지의 부품이 `path`인 부품의 기본 번호(게임 `defaultInverseStage`). -/
def defaultStage (settings : Nat → StageSettings) : List Nat → Int
  | [] => -1
  | part :: above => (settings part).ownDefault (sentDown settings above)

/-- `path`에서 가장 가까운, 아이콘이 있고 스테이지가 켜졌고 번호를 물려주는 부품의 번호. 없으면 -1이다. -/
def passedStage (settings : Nat → StageSettings) (number : Nat → Int) : List Nat → Int
  | [] => -1
  | part :: above =>
    if (settings part).isStaged && (settings part).passesDown then number part
    else passedStage settings number above

/-- 자기 번호를 갖는 부품의 번호가 `number`일 때 기체의 모든 부품의 번호. -/
def Craft.inherit (c : Craft) (settings : Nat → StageSettings) (number : Nat → Int) (part : Nat) :
    Int :=
  if (settings part).isStaged then number part else passedStage settings number (c.path part)

/-- 부품마다의 번호(게임 `inverseStage`). `placed`는 아이콘이 놓인 스테이지의 번호이고, 없으면 기본 번호를 쓴다. -/
def Craft.stageOf (c : Craft) (settings : Nat → StageSettings) (placed : Nat → Option Int) :
    Nat → Int :=
  c.inherit settings fun part => (placed part).getD (defaultStage settings (c.path part))

/-- 빈 번호를 지우고 당긴 번호: `used` 가운데 `number`보다 작은 서로 다른 번호의 개수. -/
def closedStage (used : List Int) (number : Int) : Int :=
  ((used.dedup.filter fun other => other < number).length : Int)

end StagingModel
