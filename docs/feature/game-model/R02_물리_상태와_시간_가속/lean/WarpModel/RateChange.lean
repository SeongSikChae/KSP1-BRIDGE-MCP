import WarpModel.Warp

namespace WarpModel

section
variable {α : Type} [NatCast α]

/-- 레일 가속의 단 `i`의 배율. 표를 넘는 단은 가장 높은 단으로 본다. -/
def railsRate (i : Nat) : α := ((railsRates.getD i 100000 : Nat) : α)

end

section
variable {α : Type} [NatCast α] [Add α] [Sub α] [Mul α] [Div α] [DecidableEq α]

/-- 배율이 `v0`에서 `v`로 바뀌는 동안 지나는 게임 시간(s)을 게임이 미리 어림한 값. 실제로 지나는 시간과 다를 수
있다. -/
def estimatedChangeTime (v0 v : α) : α :=
  if v0 = v then ((0 : Nat) : α)
  else (v * v - v0 * v0) / (((2 : Nat) : α) * (v - v0))

end

section
variable {α : Type} [NatCast α] [Div α]

/-- 레일 가속에서 배율이 1일 때 물리 프레임 하나에 지나는 게임 시간(s). -/
def railsFrameStep : α := ((1 : Nat) : α) / ((50 : Nat) : α)

end

/-- 게임 시각과 바뀌는 중일 수 있는 배율. -/
structure RateClock (α : Type) where
  /-- 게임 시각(s). -/
  time : α
  /-- 지금 실제 배율. -/
  rate : α
  /-- 마지막 변화가 시작하는 배율. -/
  start : α
  /-- 마지막 변화의 목표 배율. -/
  goal : α
  /-- 마지막 변화 뒤 게임이 잰 시간(s). -/
  elapsed : α

section
variable {α : Type} [NatCast α] [LT α]

open Classical in
/-- 변화 뒤 `elapsed`초가 지났을 때 변화가 진행된 비율. 1초에 끝난다. -/
noncomputable def changeProgress (elapsed : α) : α :=
  if elapsed < ((0 : Nat) : α) then ((0 : Nat) : α)
  else if ((1 : Nat) : α) < elapsed then ((1 : Nat) : α)
  else elapsed

/-- 배율을 `goal`로 바꾸기 시작한다. 실제 배율이 아니라 앞서 목표로 하던 배율에서 시작한다. -/
def RateClock.change (s : RateClock α) (goal : α) (instant : Bool) : RateClock α :=
  ⟨s.time, if instant then goal else s.rate, s.goal, goal, ((0 : Nat) : α)⟩

end

section
variable {α : Type} [NatCast α] [Add α] [Sub α] [Mul α] [Div α] [LT α]

/-- 물리 프레임의 앞부분. 시각이 지금 배율로 지난다. `advance`는 변화 뒤 지난 시간이 이 물리 프레임에 늘어난
양(s)이다. -/
def RateClock.tick (s : RateClock α) (advance : α) : RateClock α :=
  { s with time := s.time + railsFrameStep * s.rate, elapsed := s.elapsed + advance }

open Classical in
/-- 물리 프레임의 뒷부분. 배율을 지난 시간에 맞춘다. -/
noncomputable def RateClock.settle (s : RateClock α) : RateClock α :=
  if s.rate = s.goal then s
  else { s with rate := s.start + (s.goal - s.start) * changeProgress s.elapsed }

/-- 배율을 새로 바꾸지 않는 물리 프레임 하나. -/
noncomputable def RateClock.frame (s : RateClock α) (advance : α) : RateClock α :=
  (s.tick advance).settle

/-- 배율을 새로 바꾸지 않는 물리 프레임을 차례로 지난다. -/
noncomputable def RateClock.frames (s : RateClock α) (advances : List α) : RateClock α :=
  advances.foldl RateClock.frame s

end

end WarpModel
