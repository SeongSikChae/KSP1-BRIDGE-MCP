module

public import ControlModel.Command

/-! SAS 모드에 필요한 등급과, 그 등급이 있는지를 게임 모드와 난이도에 따라 정하는 규칙. -/

@[expose] public section

namespace ControlModel

/-- SAS 모드(게임 `VesselAutopilot.AutopilotMode`). -/
inductive SasMode where
  | stabilityAssist
  | prograde
  | retrograde
  | normal
  | antinormal
  | radialIn
  | radialOut
  | target
  | antiTarget
  | maneuver
  deriving DecidableEq, Repr

def SasMode.requiredSkill : SasMode → Nat
  | .stabilityAssist => 0
  | .prograde | .retrograde => 1
  | .normal | .antinormal | .radialIn | .radialOut => 2
  | .target | .antiTarget | .maneuver => 3

inductive GameMode where
  | career
  | science
  | sandbox
  /-- Making History의 미션과 미션 편집. -/
  | mission
  /-- 시나리오와 훈련. -/
  | scenario
  deriving DecidableEq, Repr

/-- SAS 등급에 드는 게임 모드와 난이도 설정. -/
structure SkillRules where
  mode : GameMode
  /-- 승무원의 경험을 쓰는지(게임 `EnableKerbalExperience`). 정하지 않았으면 게임 모드가 정한다. -/
  experience : Option Bool
  /-- 게임 `EnableFullSASInSandbox`. -/
  hasFullSasInSandbox : Bool
  /-- 게임 `EnableFullSASInMissions`. -/
  hasFullSasInMissions : Bool

/-- 기체에 있는 등급마다 가장 높은 것. 그 등급을 가진 사람이나 장치가 없으면 없다. -/
structure SasSkills where
  pilot : Option Nat
  /-- 탐사선 코어와 항공 전자 장치 같은 SAS 장치(게임 `ModuleSAS`). -/
  device : Option Nat
  engineer : Option Nat
  scientist : Option Nat

/-- 정하지 않았으면 커리어와 미션에서만 쓴다. -/
def SkillRules.usesExperience (r : SkillRules) : Bool :=
  r.experience.getD (r.mode = .career || r.mode = .mission)

/-- 등급 가운데 하나가 그 모드에 필요한 등급 이상이다. -/
def SasMode.isCovered (m : SasMode) (skills : List (Option Nat)) : Bool :=
  skills.any fun s => s.any (m.requiredSkill ≤ ·)

/-- 등급이 있는 승무원이 타고 있다. -/
def SasSkills.hasCrew (s : SasSkills) : Bool :=
  s.pilot.isSome || s.engineer.isSome || s.scientist.isSome

/-- 등급으로 보아 그 모드를 쓸 수 있다. -/
def SkillRules.allows (r : SkillRules) (s : SasSkills) (m : SasMode) : Bool :=
  let isCovered := m.isCovered [s.pilot, s.device]
  match r.mode with
  | .mission => r.hasFullSasInMissions || isCovered
  | .career => !r.usesExperience || isCovered
  | .science | .sandbox =>
    if r.usesExperience then
      if r.hasFullSasInSandbox && !s.hasCrew then m.isCovered [s.device] else isCovered
    else r.hasFullSasInSandbox || s.hasCrew || m.isCovered [s.device]
  | .scenario => true

/-! ## SAS 장치의 등급 -/

/-- 같은 부품의 조종 장치를 따르는 SAS 장치. -/
structure CommandSas where
  level : Nat
  /-- 게임 `RequireCrew`. -/
  needsCrew : Bool
  isEnabled : Bool

/-- `status`는 그 조종 장치의 사정이다. -/
def CommandSas.skill (d : CommandSas) (status : CommandStatus) : Option Nat :=
  let isWorking := if d.needsCrew then status = .nominal else status ≠ .notEnoughResources
  if d.isEnabled && isWorking then some d.level else none

/-- 조종 장치 없이 스스로 도는 SAS 장치. -/
structure StandaloneSas (α : Type) where
  level : Nat
  /-- 플레이어가 켜 두었다. -/
  isSwitchedOn : Bool
  /-- SAS가 켜져 있을 때 쓰는 자원. -/
  resources : List (ResourceDraw α)

variable {α : Type} [Mul α] [LT α] [DecidableLT α] [OfScientific α]

/-- SAS가 꺼져 있으면 자원을 쓰지도 보지도 않는다. -/
def StandaloneSas.skill (d : StandaloneSas α) (isSasOn : Bool) : Option Nat :=
  if d.isSwitchedOn && !(isSasOn && d.resources.any (·.isShort 1.0)) then some d.level else none

end ControlModel
