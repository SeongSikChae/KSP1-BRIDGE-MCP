import WarpModel.Tracking

namespace WarpModel

/-- 물리 프레임 하나. -/
structure PhysicsFrame (Motion α : Type) where
  /-- 배율이 1일 때 지나는 게임 시간(s). -/
  step : α
  /-- 이 물리 프레임에 물리 엔진이 움직인 뒤의 위치·속도. 레일에서는 쓰지 않는다. -/
  simulated : Motion
  /-- 이 물리 프레임이 끝났을 때의 배율. -/
  rate : α

/-- 기체 하나의 상태와 게임의 배율·시각. -/
structure FrameState (Elements Motion α : Type) where
  mode : Mode
  rate : α
  /-- 게임 시각(s). -/
  time : α
  tracked : Tracked Elements Motion

section
variable {Elements Motion α : Type} [Add α] [Mul α]

/-- 물리 프레임 하나를 지난다. 게임은 시각, 궤도, 배율의 차례로 바꾸므로 시각은 앞 배율로 지난다. -/
def FrameState.physicsFrame (evaluate : Elements → α → Motion) (fit : Motion → α → Elements)
    (s : FrameState Elements Motion α) (p : PhysicsFrame Motion α) : FrameState Elements Motion α :=
  let time := s.time + p.step * s.rate
  ⟨s.mode, p.rate, time, s.tracked.update evaluate fit s.mode p.simulated time⟩

/-- 물리 프레임을 차례로 지난다. -/
def FrameState.physicsFrames (evaluate : Elements → α → Motion) (fit : Motion → α → Elements)
    (s : FrameState Elements Motion α) (frames : List (PhysicsFrame Motion α)) :
    FrameState Elements Motion α :=
  frames.foldl (FrameState.physicsFrame evaluate fit) s

/-- 렌더 프레임 하나. `frames`를 모두 지난 뒤 `transition`으로 상태를 한 번 바꾼다. `transition`은 `activeMode`나
`Neighbor.nextMode`에 그때의 조건을 넣은 것이고, `rate`는 그때의 배율이다. -/
def FrameState.renderFrame (evaluate : Elements → α → Motion) (fit : Motion → α → Elements)
    (transition : Mode → Mode) (s : FrameState Elements Motion α)
    (frames : List (PhysicsFrame Motion α)) (rate : α) : FrameState Elements Motion α :=
  let last := s.physicsFrames evaluate fit frames
  ⟨transition last.mode, rate, last.time, last.tracked⟩

/-- 물리 프레임 하나를 지난 뒤 게임이 시각을 고쳐 놓을 수 있다. `frame`의 둘째 값이 고친 시각이고, 고치지
않으면 `none`이다. 레일의 기체는 고치기 전 시각으로 갱신된 그대로다. 물리 상태의 기체는 게임이 고친 시각으로
요소를 다시 구하므로, 시각을 고친 물리 프레임이 마지막이면 그 요소가 게임의 것과 다를 수 있다. -/
def FrameState.clockedFrame (evaluate : Elements → α → Motion) (fit : Motion → α → Elements)
    (s : FrameState Elements Motion α) (frame : PhysicsFrame Motion α × Option α) :
    FrameState Elements Motion α :=
  let next := s.physicsFrame evaluate fit frame.1
  { next with time := frame.2.getD next.time }

/-- 시각을 고쳐 놓을 수 있는 물리 프레임을 차례로 지난다. -/
def FrameState.clockedFrames (evaluate : Elements → α → Motion) (fit : Motion → α → Elements)
    (s : FrameState Elements Motion α) (frames : List (PhysicsFrame Motion α × Option α)) :
    FrameState Elements Motion α :=
  frames.foldl (FrameState.clockedFrame evaluate fit) s

/-- 물리 프레임마다 지난 게임 시간(s)의 합. 시각을 고쳐 놓은 것은 세지 않는다. -/
def FrameState.elapsed [NatCast α] (evaluate : Elements → α → Motion) (fit : Motion → α → Elements)
    (s : FrameState Elements Motion α) : List (PhysicsFrame Motion α × Option α) → α
  | [] => ((0 : Nat) : α)
  | frame :: rest =>
    frame.1.step * s.rate + (s.clockedFrame evaluate fit frame).elapsed evaluate fit rest

end

end WarpModel