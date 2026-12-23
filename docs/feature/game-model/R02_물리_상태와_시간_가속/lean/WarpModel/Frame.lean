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

end

end WarpModel