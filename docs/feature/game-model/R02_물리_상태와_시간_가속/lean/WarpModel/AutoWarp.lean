import WarpModel.RateChange
import WarpModel.Control

namespace WarpModel

section
variable {α : Type} [NatCast α] [Div α] [LT α]

open Classical in
/-- 남은 시간을 배율로 나눈 값이 `shortest` 이하가 되는 가장 낮은 단. 없으면 가장 높은 단이다. -/
noncomputable def lowestShortStep (remaining shortest : α) : Nat :=
  ((List.range 8).find? fun i => decide ¬ shortest < remaining / railsRate i).getD 7

open Classical in
/-- 정한 시각까지 `remaining`초 남았을 때 자동 가속이 고르는 단. `enough`와 `shortest`는 게임 `TimeWarp.WarpTo`의
`maxTimeWarping`과 `minTimeWarping`이다. -/
noncomputable def autoWarpStep (remaining enough shortest : α) : Nat :=
  if remaining < enough then 0
  else
    let i := lowestShortStep remaining shortest
    if remaining / railsRate i < enough then i - 1 else i

end

/-- 단 `requested`로 바꾸려 할 때 되는 단. `allowed`는 요청한 단마다 허용되는 단이고, 단 0은 늘 허용된다. -/
def grantedStep (allowed : Nat → Nat) (requested : Nat) : Nat :=
  if requested = 0 then 0 else allowed requested

/-- 자동 가속이 어디까지 갔는지. -/
inductive AutoWarpPhase where
  /-- 단을 올리거나 목표 시각을 기다린다. -/
  | warping
  /-- 목표 시각에 맞춰 1배로 내린다. -/
  | braking
  /-- 목표 시각에 맞춰 내리기를 마쳤다. -/
  | finished
  /-- 목표 시각에 맞추지 않고 끝냈거나 취소했거나, 자동 가속을 하고 있지 않다. -/
  | stopped
  deriving DecidableEq, Repr

/-- 자동 가속의 상태. -/
structure AutoWarp (α : Type) where
  clock : RateClock α
  step : Nat
  phase : AutoWarpPhase

/-- `AutoWarp.frame`이 물리 프레임 하나마다 입력으로 받는 값. -/
structure AutoWarpFrame (α : Type) where
  /-- 배율을 바꾼 뒤 지난 시간이 이 물리 프레임에 늘어난 양(s). -/
  advance : α
  /-- 비행 장면이고 활성 기체가 떠 있다. -/
  flying : Bool
  /-- 배율을 맞추기 전에 본, 요청한 단마다 허용되는 단. -/
  allowedBefore : Nat → Nat
  /-- 허용 단을 마지막으로 낮춘 까닭이 대기나 고도다. 이때는 즉시 낮춘다. -/
  lowersAtOnce : Bool
  /-- 배율을 맞춘 뒤에 본, 요청한 단마다 허용되는 단. -/
  allowedAfter : Nat → Nat

section
variable {α : Type} [NatCast α] [LT α]

/-- 단을 `step`으로 바꾼다. -/
def AutoWarp.setStep (s : AutoWarp α) (step : Nat) (instant : Bool) : AutoWarp α :=
  { s with clock := s.clock.change (railsRate step) instant, step := step }

open Classical in
/-- 지금 단을 허용 단으로 낮춘다. -/
noncomputable def AutoWarp.cap (s : AutoWarp α) (f : AutoWarpFrame α) : AutoWarp α :=
  if f.flying = true ∧ ((1 : Nat) : α) < s.clock.rate ∧
      grantedStep f.allowedBefore s.step ≠ s.step then
    s.setStep (grantedStep f.allowedBefore s.step) f.lowersAtOnce
  else s

/-- 지금 단이 고른 단보다 낮으면 고른 단의 허용 단까지 올린다. -/
def AutoWarp.raise (s : AutoWarp α) (chosen : Nat) (f : AutoWarpFrame α) : AutoWarp α :=
  if s.step < chosen ∧ s.step < f.allowedAfter chosen then
    s.setStep (f.allowedAfter chosen) false
  else s

/-- 자동 가속을 취소한다. 목표 시각에 맞춰 이미 마쳤으면 그대로다. -/
def AutoWarp.cancel (s : AutoWarp α) : AutoWarp α :=
  { s with phase := if s.phase = .finished then .finished else .stopped }

/-- 배율 버튼을 누른 뒤. 받아들이면 단을 `step`으로 바꾸고 자동 가속을 취소한다. -/
def AutoWarp.clickButton (s : AutoWarp α) (canTimeWarpHigh canTimeWarpLow : Bool) (step : Nat)
    (instant : Bool) : AutoWarp α :=
  if WarpControl.button.accepted canTimeWarpHigh canTimeWarpLow then (s.setStep step instant).cancel
  else s

/-- 자동 가속 중인 물리 프레임이 증감 키를 눌린 것으로 읽었을 때. `up`은 올리는 키다. 요청한 단이 그대로
허용되면 자동 가속을 취소한다. 단 0에서 내리는 키는 아무것도 하지 않는다. -/
def AutoWarp.pressKey (s : AutoWarp α) (up : Bool) (allowed : Nat → Nat) : AutoWarp α :=
  if up = false ∧ s.step = 0 then s
  else
    let requested := if up then s.step + 1 else s.step - 1
    let pressed := s.setStep (grantedStep allowed requested) false
    if grantedStep allowed requested = requested then pressed.cancel else pressed

end

section
variable {α : Type} [NatCast α] [Add α] [Sub α] [Mul α] [Div α] [LT α] [DecidableEq α]

/-- `target`에 1배가 되려면 내리기 시작해야 한다고 게임이 어림한 시각. -/
def brakeTime (target rate : α) : α := target - estimatedChangeTime rate ((1 : Nat) : α)

/-- 1배로 내리기 시작한다. 시각을 고쳐 놓고, 실제 배율에서 내린다. -/
def RateClock.brake (s : RateClock α) (target : α) : RateClock α :=
  ⟨brakeTime target s.rate - railsFrameStep * s.rate / ((2 : Nat) : α),
    s.rate, s.rate, ((1 : Nat) : α), ((0 : Nat) : α)⟩

open Classical in
/-- 물리 프레임의 끝에서 자동 가속을 끝낼지, 내리기 시작할지 본다. -/
noncomputable def AutoWarp.check (s : AutoWarp α) (target : α) : AutoWarp α :=
  if s.step = 0 then { s with phase := .stopped }
  else if s.clock.time < brakeTime target s.clock.rate then s
  else
    ⟨s.clock.brake target, 0, if s.clock.rate = ((1 : Nat) : α) then .finished else .braking⟩

/-- 단을 올리거나 목표 시각을 기다리는 물리 프레임에서, 자동 가속을 끝낼지, 내리기 시작할지 보기 전까지.
시각이 지나고, 지금 단을 허용 단으로 낮추고, 배율을 맞추고, 고른 단의 허용 단까지 올린다. -/
noncomputable def AutoWarp.driven (s : AutoWarp α) (chosen : Nat) (f : AutoWarpFrame α) :
    AutoWarp α :=
  let capped := { s with clock := s.clock.tick f.advance }.cap f
  { capped with clock := capped.clock.settle }.raise chosen f

/-- 물리 프레임 하나. 다른 조작이 없을 때다. -/
noncomputable def AutoWarp.frame (target : α) (chosen : Nat) (s : AutoWarp α)
    (f : AutoWarpFrame α) : AutoWarp α :=
  match s.phase with
  | .warping => (s.driven chosen f).check target
  | .braking =>
    let clock := s.clock.frame f.advance
    ⟨clock, s.step, if clock.rate = clock.goal then .finished else .braking⟩
  | _ =>
    let capped := { s with clock := s.clock.tick f.advance }.cap f
    { capped with clock := capped.clock.settle }

/-- 증감 키 하나가 눌린 것으로 읽히는 물리 프레임. `up`은 올리는 키다. 내리기 시작하기 전이면 키를 처리하고, 그것으로
취소하지 않았을 때만 끝낼지, 내리기 시작할지 본다. 그 밖에는 키를 보지 않는다. -/
noncomputable def AutoWarp.frameWithKey (target : α) (chosen : Nat) (s : AutoWarp α)
    (f : AutoWarpFrame α) (up : Bool) : AutoWarp α :=
  match s.phase with
  | .warping =>
    let pressed := (s.driven chosen f).pressKey up f.allowedAfter
    if pressed.phase = .warping then pressed.check target else pressed
  | _ => s.frame target chosen f

/-- 물리 프레임을 차례로 지난다. -/
noncomputable def AutoWarp.frames (target : α) (chosen : Nat) (s : AutoWarp α)
    (frames : List (AutoWarpFrame α)) : AutoWarp α :=
  frames.foldl (AutoWarp.frame target chosen) s

/-- 단 `step`에서 자동 가속을 요청한다. `allowed`는 그때 요청한 단마다 허용되는 단이다. -/
def AutoWarp.request (clock : RateClock α) (step chosen : Nat) (allowed : Nat → Nat) : AutoWarp α :=
  AutoWarp.setStep ⟨clock, step, .warping⟩ (grantedStep allowed (min (step + 1) chosen)) false

/-- 난이도 설정이 있는 게임에서 자동 가속 중이 아닐 때 자동 가속을 요청한다. 받아들이지 않으면 `none`이다.
-/
def AutoWarp.start (canTimeWarpHigh canTimeWarpLow : Bool) (clock : RateClock α)
    (step chosen : Nat) (allowed : Nat → Nat) : Option (AutoWarp α) :=
  if WarpSource.autoWarp.accepted canTimeWarpHigh canTimeWarpLow then
    some (AutoWarp.request clock step chosen allowed)
  else none

/-- 자동 가속이 단이 0이어서 끝나지 않고 도중에 단 0으로 떨어지지도 않으며, 배율을 바꾼 뒤 지난 시간이 물리
프레임마다 늘며 1배로 내리는 동안에는 정확히 `railsFrameStep`씩 는다. -/
def AutoWarp.Undisturbed (target : α) (chosen : Nat) :
    AutoWarp α → List (AutoWarpFrame α) → Prop
  | _, [] => True
  | s, f :: rest =>
    (s.phase = .warping → ((0 : Nat) : α) < f.advance ∧ (s.step ≠ 0 → (s.cap f).step ≠ 0)) ∧
    (s.phase = .braking → f.advance = railsFrameStep) ∧
    (s.frame target chosen f).phase ≠ .stopped ∧
    AutoWarp.Undisturbed target chosen (s.frame target chosen f) rest

end

end WarpModel
