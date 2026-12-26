module

public import ControlModel.Level

/-! 조종 장치(게임 `ModuleCommand`)의 상태. -/

@[expose] public section

namespace ControlModel

/-- 한 프레임에 장치가 자원 하나를 요청한 양과 받은 양. -/
structure ResourceDraw (α : Type) where
  /-- 동면하지 않을 때 요청하는 양. -/
  requested : α
  received : α

variable {α : Type} [Mul α] [LT α] [DecidableLT α] [OfScientific α]

/-- 요청한 양의 90%보다 적게 받았다. `share`는 요청하는 양에 곱하는 배율이다. -/
def ResourceDraw.isShort (d : ResourceDraw α) (share : α) : Bool :=
  d.received < d.requested * share * 0.9

/-- 부품 설정이 조종 장치마다 정하는 것. -/
structure CommandPart (α : Type) where
  minimumCrew : Nat
  crewCapacity : Nat
  /-- 게임 `requiresPilot`. -/
  needsPilot : Bool
  /-- 신호로 조종할 수 있다(게임 `remoteControl`). -/
  isRemote : Bool
  /-- 게임 `requiresTelemetry`. -/
  needsTelemetry : Bool
  /-- 동면할 때 자원 요청에 곱하는 배율(게임 `hibernationMultiplier`). -/
  hibernationShare : α

/-- 상태를 정할 때 조종 장치와 그 기체가 놓인 형편. -/
structure CommandUse (α : Type) where
  crew : List CrewMember
  /-- 플레이어가 동면시켰다. -/
  hibernates : Bool
  /-- 플레이어가 시간 가속 동안 동면하게 했다. -/
  hibernatesOnWarp : Bool
  /-- 배율이 1보다 큰 레일 가속 중이거나 부품의 물리가 꺼져 있다. -/
  isOnRails : Bool
  resources : List (ResourceDraw α)

/-- 조종 장치가 자기 상태가 그렇게 된 까닭으로 적어 두는 값, 곧 사정(게임 `ModuleCommand.ModuleControlState`). -/
inductive CommandStatus where
  | notEnoughCrew
  | notEnoughResources
  | partialManned
  | noControlPoint
  | touristCrew
  | partialProbe
  | nominal
  deriving DecidableEq, Repr

structure CommandReport where
  status : CommandStatus
  state : SourceState
  deriving DecidableEq, Repr

def CommandUse.isHibernating (u : CommandUse α) : Bool :=
  u.hibernates || u.hibernatesOnWarp && u.isOnRails

/-- 관광객이 아닌 승무원. -/
def CommandUse.staff (u : CommandUse α) : List CrewMember := u.crew.filter (!·.isTourist)

/-- 관광객이 아니고 깨어 있는 승무원의 수. -/
def CommandUse.ableCrew (u : CommandUse α) : Nat := u.staff.countP (!·.isInactive)

/-- 조종사가 필요한데 깨어 있는 조종사가 없다. 사람이 타지 못하는 부품은 조종사가 필요하지 않다. -/
def CommandPart.lacksPilot (p : CommandPart α) (u : CommandUse α) : Bool :=
  p.needsPilot && !u.crew.any (fun c => c.isPilot && !c.isInactive) && 0 < p.crewCapacity

/-- 통신망 때문에 전부 조종하지 못할 때의 상태. 통신망이 막지 않으면 없다. -/
def CommandPart.signalLimit (p : CommandPart α) (u : CommandUse α) (signal : Signal) :
    Option CommandReport :=
  let isLinked := signal.hasNode && signal.isConnected
  if !signal.usesNetwork then none
  else if p.lacksPilot u && !(p.isRemote && isLinked) then some ⟨.partialManned, .kerbalPartial⟩
  else if isLinked || !u.staff.isEmpty then none
  else if signal.isRequired || !p.isRemote then some ⟨.noControlPoint, .probe⟩
  else if p.needsTelemetry then some ⟨.partialProbe, .probePartial⟩
  else none

/-- 조종 장치의 상태. 자원, 인원, 신호, 동면의 차례로 보고 먼저 걸린 것이 정한다. -/
def CommandPart.report (p : CommandPart α) (u : CommandUse α) (signal : Signal) : CommandReport :=
  let isManned := 0 < p.minimumCrew
  let isShort := u.resources.any fun d =>
    d.isShort (if u.isHibernating then p.hibernationShare else 1.0)
  if isShort then ⟨.notEnoughResources, if isManned then .kerbal else .probe⟩
  else if u.ableCrew < p.minimumCrew then
    ⟨if u.crew.any (·.isTourist) then .touristCrew else .notEnoughCrew, .kerbal⟩
  else match p.signalLimit u signal with
    | some limited => limited
    | none =>
      if u.isHibernating then
        if isManned then ⟨.partialManned, .kerbalPartial⟩ else ⟨.partialProbe, .probePartial⟩
      else ⟨.nominal, if isManned then .kerbalFull else .probeFull⟩

end ControlModel
