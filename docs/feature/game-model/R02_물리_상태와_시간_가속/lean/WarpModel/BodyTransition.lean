namespace WarpModel

/-- 레일에 있는 떠 있는 기체 하나. -/
structure RailsOrbit (Body Elements Position Velocity : Type) where
  /-- 기준 천체. -/
  body : Body
  /-- `body` 기준 궤도 요소. -/
  elements : Elements
  /-- `position`을 잰 천체. -/
  origin : Body
  position : Position
  /-- 속도. 기준 천체가 바뀐 물리 프레임에는 정하지 않아 `none`이다. -/
  velocity : Option Velocity

/-- 레일 기체의 물리 프레임 하나. -/
structure RailsFrame (α : Type) [LE α] where
  /-- 이 물리 프레임이 시작될 때의 게임 시각(s). -/
  begins : α
  /-- 이 물리 프레임에 기체를 갱신하는 게임 시각(s). -/
  time : α
  /-- 기준 천체를 바꾼다면 게임이 경계를 지난 것으로 보는 시각(s). -/
  boundary : α
  boundary_within : begins ≤ boundary ∧ boundary ≤ time
  /-- 게임 `FlightGlobals.overrideOrbit`. -/
  overrideOrbit : Bool
  /-- 게임 `OrbitDriver.frameShift`. -/
  frameShift : Bool

/-- 천체 기준 궤도를 다루는 식. -/
structure OrbitRules (Body Elements Position Velocity α : Type) where
  /-- 천체 기준 요소에서 그 천체 기준 위치·속도를 낸다. -/
  evaluate : Body → Elements → α → Position × Velocity
  /-- 천체 기준 위치에 있는 기체가 그 시각에 속하는 천체. -/
  dominant : Body → Position → α → Body
  /-- 앞 천체 기준 위치·속도를 뒤 천체 기준으로 바꾼다. -/
  rebase : Body → Body → α → Position × Velocity → Position × Velocity
  /-- 천체 기준 위치·속도에서 그 천체 기준 요소를 구한다. -/
  fit : Body → Position × Velocity → α → Elements

section
variable {Body Elements Position Velocity α : Type} [LE α]

/-- 게임이 기준 천체를 바꾸지 못하는 물리 프레임이다. -/
def RailsFrame.Held (f : RailsFrame α) : Prop := f.overrideOrbit = true ∨ f.frameShift = true

/-- 옛 요소로 낸 위치가 속하는 천체. -/
def RailsOrbit.reached (rules : OrbitRules Body Elements Position Velocity α)
    (s : RailsOrbit Body Elements Position Velocity) (f : RailsFrame α) : Body :=
  rules.dominant s.body (rules.evaluate s.body s.elements f.time).1 f.time

/-- 기준 천체를 `next`로 바꾼 요소. -/
def RailsOrbit.elementsAround (rules : OrbitRules Body Elements Position Velocity α)
    (s : RailsOrbit Body Elements Position Velocity) (next : Body) (boundary : α) : Elements :=
  rules.fit next
    (rules.rebase s.body next boundary (rules.evaluate s.body s.elements boundary)) boundary

open Classical in
/-- 레일 기체의 물리 프레임 하나를 지난다. -/
noncomputable def RailsOrbit.frame (rules : OrbitRules Body Elements Position Velocity α)
    (s : RailsOrbit Body Elements Position Velocity) (f : RailsFrame α) :
    RailsOrbit Body Elements Position Velocity :=
  let motion := rules.evaluate s.body s.elements f.time
  let next := s.reached rules f
  if next = s.body ∨ f.Held then ⟨s.body, s.elements, s.body, motion.1, some motion.2⟩
  else ⟨next, s.elementsAround rules next f.boundary, s.body, motion.1, none⟩

/-- 물리 프레임을 차례로 지난다. -/
noncomputable def RailsOrbit.frames (rules : OrbitRules Body Elements Position Velocity α)
    (s : RailsOrbit Body Elements Position Velocity) (frames : List (RailsFrame α)) :
    RailsOrbit Body Elements Position Velocity :=
  frames.foldl (RailsOrbit.frame rules) s

end

end WarpModel
