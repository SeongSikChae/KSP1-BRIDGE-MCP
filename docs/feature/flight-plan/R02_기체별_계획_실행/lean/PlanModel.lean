/-
R02 기체별 계획 실행 — 계획이 어느 기체에 묶이고 언제 시작하고 끝나는지의 규칙 모델.

이 파일은 요구사항을 Lean으로 옮긴 규칙이다. C# 구현이나 게임 동작을 증명하지 않는다.
단계와 감시가 하는 일은 다루지 않고, 그것으로 계획이 끝나는 것만 사건 하나(`endOwn`)로 둔다.
Lean 기본 라이브러리만 쓴다.
-/

namespace PlanModel

abbrev PartId := Nat
abbrev VesselId := Nat
abbrev PlanId := Nat

/-- 게임 시각. 앞뒤만 비교하므로 눈금 수로 둔다. -/
abbrev Time := Nat

inductive EndReason where
  | plannerAbort
  | startFailed
  | vesselChange
  | docked
  | outOfRange
  | sceneChange
  | newFlight
  | reload
  /-- 그 계획의 단계와 감시가 정한 사유(완료, 단계 실패, 부품 손실 등). -/
  | own
  deriving DecidableEq

inductive Phase where
  | waiting
  | running
  | ended (reason : EndReason)
  deriving DecidableEq

structure StartCondition where
  separatedFrom : PartId
  /-- 낸 시각 + `timeout_s`. 적지 않았으면 `none`. -/
  deadline : Option Time

def StartCondition.expired (c : StartCondition) (now : Time) : Prop :=
  ∃ t, c.deadline = some t ∧ t ≤ now

instance (c : StartCondition) (now : Time) : Decidable (c.expired now) :=
  match h : c.deadline with
  | none => isFalse (by rintro ⟨t, ht, _⟩; simp [h] at ht)
  | some t =>
    if le : t ≤ now then isTrue ⟨t, h, le⟩
    else isFalse (by rintro ⟨u, hu, hle⟩; rw [h] at hu; cases hu; exact le hle)

/-- 계획이 기체를 가리키는 세 모양. 시작 조건은 대상 부품이 있을 때만 적을 수 있다. -/
inductive Target where
  | activeVessel
  | part (part : PartId)
  | partAfterSplit (part : PartId) (start : StartCondition)

def Target.part? : Target → Option PartId
  | .activeVessel => none
  | .part p => some p
  | .partAfterSplit p _ => some p

structure Plan where
  id : PlanId
  target : Target
  /-- 계획의 기체. -/
  vessel : VesselId
  /-- 대상 부품과 기준 부품이 서로 다른 기체에 속한 때가 있었다. -/
  separated : Bool
  phase : Phase

def Plan.finish (p : Plan) (r : EndReason) : Plan := { p with phase := .ended r }

/-- 실행 중이거나 대기 중. -/
def Plan.isOpen (p : Plan) : Prop := p.phase = .running ∨ p.phase = .waiting

instance (p : Plan) : Decidable p.isOpen := inferInstanceAs (Decidable (_ ∨ _))

structure World where
  /-- 부품이 속한 로드된 기체. 파괴됐거나 로드된 기체에 없으면 `none`. -/
  vesselOf : PartId → Option VesselId
  controllable : VesselId → Bool
  active : VesselId
  now : Time

structure State where
  world : World
  plans : List Plan

/-! ## 물리 프레임 -/

def splitIn (w : World) : Target → Bool
  | .partAfterSplit p c =>
    match w.vesselOf p, w.vesselOf c.separatedFrom with
    | some a, some b => a != b
    | _, _ => false
  | _ => false

/-- 대상 부품을 따라 계획의 기체를 고치고 분리됨을 적는다. -/
def track (w : World) (p : Plan) : Plan :=
  if p.isOpen then
    { p with
      vessel := (p.target.part?.bind w.vesselOf).getD p.vessel
      separated := p.separated || splitIn w p.target }
  else p

/-- 대기 중인 계획 하나의 판정. `busy`는 실행 중인 계획이 있는 기체다. -/
def judgeStart (w : World) (busy : List VesselId) (p : Plan) : Plan :=
  match p.phase, p.target with
  | .waiting, .partAfterSplit part start =>
    if w.vesselOf part = none then p.finish .startFailed
    else if p.separated = false ∧ w.vesselOf start.separatedFrom = none then p.finish .startFailed
    else if start.expired w.now then p.finish .startFailed
    else if p.separated = true ∧ w.controllable p.vessel = true then
      if p.vessel ∈ busy then p.finish .startFailed else { p with phase := .running }
    else p
  | _, _ => p

def noteRunning (busy : List VesselId) (p : Plan) : List VesselId :=
  if p.phase = .running then p.vessel :: busy else busy

/-- 먼저 낸 계획부터 차례로 판정한다. -/
def startPass (w : World) : List VesselId → List Plan → List Plan
  | _, [] => []
  | busy, p :: ps =>
    judgeStart w busy p :: startPass w (noteRunning busy (judgeStart w busy p)) ps

def runningVessels (ps : List Plan) : List VesselId := ps.foldl noteRunning []

def frame (w : World) (s : State) : State :=
  let tracked := s.plans.map (track w)
  { world := w, plans := startPass w (runningVessels tracked) tracked }

/-! ## 계획을 끝내는 사건 -/

def finishWhere (cond : Plan → Prop) [DecidablePred cond] (r : EndReason) (ps : List Plan) :
    List Plan :=
  ps.map fun p => if p.isOpen ∧ cond p then p.finish r else p

/-- 단계나 감시가 그 계획을 끝낸다. -/
def endOwn (id : PlanId) (s : State) : State :=
  { s with plans := finishWhere (·.id = id) .own s.plans }

/-- 자동 전환: 누가 시켰든 기체가 나뉜 뒤, 또는 활성 기체가 파괴된 뒤 게임이 스스로 활성 기체를 바꾼다. -/
def autoSwitch (new : VesselId) (s : State) : State :=
  { world := { s.world with active := new }
    plans := finishWhere (fun p => p.phase = .running ∧ p.target.part? = none) .vesselChange s.plans }

/-- 플레이어나 도구가 활성 기체를 직접 바꾼다. 결합 때문에 바뀌는 것은 `dock`이다. -/
def otherSwitch (new : VesselId) (s : State) : State :=
  { world := { s.world with active := new }
    plans := finishWhere (fun _ => True) .vesselChange s.plans }

/-- 두 기체가 결합하고, 그 때문에 활성 기체가 `new`가 된다(그대로일 수 있다). -/
def dock (a b new : VesselId) (s : State) : State :=
  let docked := finishWhere (fun p => p.phase = .running ∧ (p.vessel = a ∨ p.vessel = b)) .docked s.plans
  { world := { s.world with active := new }
    plans := if new = s.world.active then docked
             else finishWhere (fun _ => True) .vesselChange docked }

def leaveRange (v : VesselId) (s : State) : State :=
  { s with plans := finishWhere (·.vessel = v) .outOfRange s.plans }

/-- 장면 전환, 새 비행, Mod 로직 다시 읽기. -/
def endAll (r : EndReason) (s : State) : State :=
  { s with plans := finishWhere (fun _ => True) r s.plans }

/-- `abort_plan`. `none`은 `bad_request`다. -/
def abort (id : Option PlanId) (s : State) : Option State :=
  match id with
  | none =>
    if ∃ p ∈ s.plans, p.isOpen then
      some { s with plans := finishWhere (fun _ => True) .plannerAbort s.plans }
    else none
  | some n =>
    if ∃ p ∈ s.plans, p.isOpen ∧ p.id = n then
      some { s with plans := finishWhere (·.id = n) .plannerAbort s.plans }
    else none

/-! ## 계획 내기 -/

structure Request where
  id : PlanId
  target : Target
  replace : Bool

def Request.valid (w : World) (r : Request) : Prop :=
  match r.target with
  | .activeVessel => True
  | .part p => w.vesselOf p ≠ none
  | .partAfterSplit p c =>
    w.vesselOf p ≠ none ∧ w.vesselOf c.separatedFrom ≠ none ∧ p ≠ c.separatedFrom

instance (w : World) (r : Request) : Decidable (r.valid w) := by
  unfold Request.valid; split <;> infer_instance

/-- 낸 계획의 처음 모양. -/
def Request.plan (w : World) (r : Request) : Plan :=
  track w { id := r.id, target := r.target, vessel := w.active, separated := false, phase := .waiting }

def startsNow (w : World) (p : Plan) : Prop :=
  match p.target with
  | .partAfterSplit _ _ => p.separated = true ∧ w.controllable p.vessel = true
  | _ => True

instance (w : World) (p : Plan) : Decidable (startsNow w p) := by
  unfold startsNow; split <;> infer_instance

def hasRunning (v : VesselId) (ps : List Plan) : Prop := ∃ p ∈ ps, p.phase = .running ∧ p.vessel = v

instance (v : VesselId) (ps : List Plan) : Decidable (hasRunning v ps) :=
  inferInstanceAs (Decidable (∃ p ∈ ps, _))

/-- `submit_plan`. `none`은 `bad_request`이고 아무 계획도 바뀌지 않는다. -/
def submit (r : Request) (s : State) : Option State :=
  let p := r.plan s.world
  if ¬ r.valid s.world then none
  else if startsNow s.world p then
    if hasRunning p.vessel s.plans ∧ r.replace = false then none
    else
      some { s with
        plans := finishWhere (fun q => q.phase = .running ∧ q.vessel = p.vessel) .plannerAbort s.plans
          ++ [{ p with phase := .running }] }
  else
    some { s with
      plans := (if r.replace = true then
          finishWhere (fun q => q.phase = .waiting ∧ q.target.part? = p.target.part?) .plannerAbort s.plans
        else s.plans) ++ [p] }

/-! ## 있을 수 있는 상태 -/

/-- 실행 중인 계획의 기체는 서로 다르다. -/
def OnePerVessel (ps : List Plan) : Prop :=
  ∀ (i j : Nat) (p q : Plan), ps[i]? = some p → ps[j]? = some q →
    p.phase = .running → q.phase = .running → p.vessel = q.vessel → i = j

/-- 결합이 아닌 프레임은 서로 다른 두 기체를 한 기체로 만들지 않는다. -/
def KeepsVesselsApart (w : World) (ps : List Plan) : Prop :=
  ∀ p ∈ ps, ∀ q ∈ ps, p.phase = .running → q.phase = .running → p.vessel ≠ q.vessel →
    (track w p).vessel ≠ (track w q).vessel

inductive Step : State → State → Prop where
  | frame (w s) (h : KeepsVesselsApart w s.plans) : Step s (frame w s)
  | endOwn (id s) : Step s (endOwn id s)
  | autoSwitch (v s) : Step s (autoSwitch v s)
  | otherSwitch (v s) : Step s (otherSwitch v s)
  | dock (a b v s) : Step s (dock a b v s)
  | leaveRange (v s) : Step s (leaveRange v s)
  | endAll (r s) : Step s (endAll r s)
  | abort (id s t) (h : abort id s = some t) : Step s t
  | submit (r s t) (h : submit r s = some t) : Step s t

inductive Reachable : State → Prop where
  | start (w) : Reachable ⟨w, []⟩
  | step {s t} (hs : Reachable s) (h : Step s t) : Reachable t

end PlanModel
