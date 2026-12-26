import WarpModel.AutoWarp

namespace WarpModel

section
variable {α : Type} [NatCast α] [Add α] [Div α]

/-- 단 `i`에서 한 단씩 1배까지 내리는 동안 지나는 게임 시간(s)을 게임이 미리 어림한 값. -/
def stepDownTime : Nat → α
  | 0 => ((0 : Nat) : α)
  | i + 1 => stepDownTime i + (railsRate (i + 1) + railsRate i) / ((2 : Nat) : α)

end

section
variable {α : Type} [NatCast α] [Add α] [Sub α] [Mul α] [Div α] [LT α]

/-- 알람 시각이 배율 `rate`에서 가깝다. -/
def AlarmNear (alarm time rate : α) : Prop :=
  alarm < time + rate * (((6 : Nat) : α) / ((5 : Nat) : α))

open Classical in
/-- 레일 가속 방식일 때, 렌더 프레임에서 아직 울리지 않은 알람 하나를 보고 단을 낮춘다. `seenRate`는 그
렌더 프레임이 알람을 보기 시작할 때의 배율이고, `allowed`는 요청한 단마다 허용되는 단이다. -/
noncomputable def AutoWarp.approachAlarm (s : AutoWarp α) (alarm seenRate : α)
    (allowed : Nat → Nat) : AutoWarp α :=
  if s.step = 0 ∨ ¬ AlarmNear alarm s.clock.time seenRate then s
  else if alarm - s.clock.time < stepDownTime s.step then
    (s.setStep (grantedStep allowed (s.step - 1)) true).cancel
  else if s.clock.goal < s.clock.rate then s
  else (s.setStep (grantedStep allowed (s.step - 1)) false).cancel

/-- 알람이 울려 가속을 멈춘다. -/
def AutoWarp.ringAlarm (s : AutoWarp α) : AutoWarp α := (s.setStep 0 true).cancel

open Classical in
/-- 렌더 프레임에서 아직 울리지 않은 알람 하나를 본다. -/
noncomputable def AutoWarp.seeAlarm (s : AutoWarp α) (alarm seenRate : α)
    (allowed : Nat → Nat) : AutoWarp α :=
  if s.clock.time < alarm then s.approachAlarm alarm seenRate allowed else s.ringAlarm

end

end WarpModel
