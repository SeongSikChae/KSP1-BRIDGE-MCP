module

public import StagingModel.Numbering

/-! 비행 중의 스테이지 번호와 스테이지 켜기. -/

@[expose] public section

namespace StagingModel

open OrbitModel AeroModel

/-- 비행 중인 기체의 부품 나무와 스테이지 번호. -/
structure StagedCraft where
  craft : Craft
  settings : Nat → StageSettings
  /-- 부품마다의 번호. 물려받은 번호도 적혀 있다. -/
  number : Nat → Int
  /-- 지금 스테이지(게임 `currentStage`). -/
  current : Int

/-- 자기 번호를 갖는 부품의 번호. -/
def StagedCraft.usedStages (v : StagedCraft) : List Int :=
  (v.craft.parts.filter fun part => (v.settings part).isStaged).map v.number

/-- 서로 다른 번호의 개수. -/
def StagedCraft.stageCount (v : StagedCraft) : Int := (v.usedStages.dedup.length : Int)

/-- 활성 기체에서 빈 번호를 지우고 당긴 뒤의 기체. 당긴 번호로 다시 물려받고 지금 스테이지도 맞춘다. -/
def StagedCraft.closeUp (v : StagedCraft) : StagedCraft where
  craft := v.craft
  settings := v.settings
  number := v.craft.inherit v.settings fun part => closedStage v.usedStages (v.number part)
  current := if v.stageCount ≤ v.current then v.stageCount else v.stageCount - 1

/-- 다음에 켜는 번호. -/
def StagedCraft.nextStage (v : StagedCraft) : Int := min (max 0 (v.current - 1)) (v.stageCount - 1)

/-- 스테이지를 켤 때 켜지는 부품. 물려받은 번호가 같은 부품도 든다. -/
def StagedCraft.litParts (v : StagedCraft) (isBlocked : Bool) : List Nat :=
  if isBlocked || v.current == 0 then []
  else v.craft.parts.filter fun part => v.number part == v.nextStage

/-- 부품 `part`의 모듈이 동작한다. `isStagingEnabled`는 그 모듈의 스테이지 동작이 켜졌는지(게임 `stagingEnabled`)다. -/
def StagedCraft.runsModule (v : StagedCraft) (isBlocked : Bool) (part : Nat)
    (isStagingEnabled : Bool) : Bool :=
  (v.litParts isBlocked).contains part && isStagingEnabled

section Blocking

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 순정 설정에서 스테이지를 켠 뒤 다음 켜기가 막히는 시간(s, 게임 `StagingCooldownTimer`). -/
def stockCooldown : α := 0.5625

/-- 앞 스테이지를 켠 지 `elapsed`초 뒤에 켜기가 막혀 있다. `isDrawnSince`는 막히는 시간이 지난 뒤 화면이 그려졌는지다. -/
def isStagingBlocked (cooldown elapsed : α) (isDrawnSince : Bool) : Bool :=
  OrderedNum.lt elapsed cooldown || !isDrawnSince

end Blocking

/-- 다음 스테이지를 켜 `cuts`의 부품이 부모에서 끊긴 뒤, 옛 뿌리가 있는 쪽에 남은 활성 기체. -/
def StagedCraft.afterStage (v : StagedCraft) (cuts : List Nat) : StagedCraft :=
  StagedCraft.closeUp
    { craft := v.craft.trimEach cuts
      settings := v.settings
      number := fun part =>
        if (v.settings part).isStaged && v.number part == v.nextStage then v.stageCount - 1
        else v.number part
      current := v.nextStage }

end StagingModel
