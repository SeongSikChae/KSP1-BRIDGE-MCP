namespace WarpModel

/-- 레일 가속의 단마다 배율. 단은 0부터 센다. -/
def railsRates : List Nat := [1, 5, 10, 50, 100, 1000, 10000, 100000]

/-- 물리 가속의 단마다 배율. -/
def physicsRates : List Nat := [1, 2, 3, 4]

/-- Kerbin에서 레일 가속의 단마다 필요한 고도(m). -/
def kerbinAltitudeLimits : List Nat :=
  [0, 30000, 30000, 60000, 120000, 240000, 480000, 600000]

/-- Mun에서 레일 가속의 단마다 필요한 고도(m). -/
def munAltitudeLimits : List Nat := [0, 5000, 5000, 10000, 25000, 50000, 100000, 200000]

/-- 레일 가속의 상한을 정하는 활성 기체의 값. 고도는 천체의 기준 반지름에서 잰 m이다. -/
structure WarpInput (α : Type) where
  /-- 불러온 우주인 가운데 사다리에 매달린 이가 있다. -/
  kerbalOnLadder : Bool
  landedOrSplashed : Bool
  /-- 지면에 대한 속력의 제곱(m²/s²). -/
  surfaceSpeedSquared : α
  /-- 지금 고도의 기압(kPa). -/
  pressure : α
  /-- 게임 `geeForce`(g). -/
  geeForce : α
  periapsisAltitude : α
  /-- 대기 상한 고도와 지형의 가장 높은 고도 가운데 큰 값. -/
  obstacleTop : α
  /-- 단마다, 그 배율로 물리 프레임 하나를 지난 뒤의 고도. 그 전에 근지점을 지나면 근지점 고도다. -/
  altitudeAfterFrame : Nat → α
  /-- 고도마다 기압(kPa). -/
  pressureAt : α → α
  /-- 단마다 필요한 고도. -/
  altitudeLimit : Nat → α
  /-- 지금 실제 배율. -/
  currentRate : α
  /-- 지금 궤도 구간의 끝까지 남은 시간(s). 궤도 예측이 붙어 있지 않거나 전환 없이 이어지는 마지막 구간이면
  `none`. -/
  timeToTransition : Option α

/-- `bad`가 참인 동안 한 단씩 낮춘다. 단 0에서 멈춘다. -/
def lowerWhile (bad : Nat → Prop) [DecidablePred bad] : Nat → Nat
  | 0 => 0
  | n + 1 => if bad (n + 1) then lowerWhile bad n else n + 1

section
variable {α : Type} [NatCast α] [Add α] [Sub α] [Mul α] [Div α] [LT α]

/-- 배율을 1로 묶는 조건. -/
def WarpInput.Blocked (f : WarpInput α) : Prop :=
  f.kerbalOnLadder = true ∨
  (f.landedOrSplashed = true ∧ ((9 : Nat) : α) / ((100 : Nat) : α) < f.surfaceSpeedSquared) ∨
  (f.landedOrSplashed = false ∧
    (((0 : Nat) : α) < f.pressure ∨ ((1 : Nat) : α) / ((10 : Nat) : α) < f.geeForce))

/-- 단 `i`로 물리 프레임 하나를 지나면 대기 안이거나 고도 0 아래다. -/
def WarpInput.Descends (f : WarpInput α) (i : Nat) : Prop :=
  ((0 : Nat) : α) < f.pressureAt (f.altitudeAfterFrame i) ∨ f.altitudeAfterFrame i < ((0 : Nat) : α)

/-- 단 `i`로 물리 프레임 하나를 지난 뒤의 고도가 그 단에 필요한 고도보다 낮다. -/
def WarpInput.BelowLimit (f : WarpInput α) (i : Nat) : Prop :=
  f.altitudeAfterFrame i < f.altitudeLimit i

/-- 근지점이 대기와 지형보다 250 m 넘게 높다. -/
def WarpInput.ClearPeriapsis (f : WarpInput α) : Prop :=
  f.obstacleTop + ((250 : Nat) : α) < f.periapsisAltitude

/-- 지금 배율에서 50배로 바꾸는 동안 지나는 게임 시간(s). -/
def slowdownTime (rate : α) : α :=
  (((2500 : Nat) : α) - rate * rate) / (((2 : Nat) : α) * (((50 : Nat) : α) - rate))

end

section
variable {α : Type} [NatCast α] [Add α] [Sub α] [Mul α] [Div α] [LT α] [DecidableEq α]

/-- 구간의 끝이 가까워 50배로 낮추는 때다. -/
def WarpInput.TransitionNear (f : WarpInput α) : Prop :=
  ∃ t ∈ f.timeToTransition,
    t < (if f.currentRate = ((50 : Nat) : α) then ((0 : Nat) : α) else slowdownTime f.currentRate) +
      ((50 : Nat) : α)

open Classical in
/-- 구간의 끝이 가까우면 단 3(50배)까지만 둔다. -/
noncomputable def WarpInput.capNearTransition (f : WarpInput α) (i : Nat) : Nat :=
  if 3 < i ∧ f.TransitionNear then 3 else i

open Classical in
/-- 단 `requested`(0 이상 7 이하)를 요청했을 때 게임이 허용하는 단. -/
noncomputable def WarpInput.allowedStep (f : WarpInput α) (requested : Nat) : Nat :=
  if requested = 0 ∨ f.Blocked then 0
  else if f.landedOrSplashed = true then f.capNearTransition requested
  else
    let i := lowerWhile f.Descends requested
    f.capNearTransition (if f.ClearPeriapsis then i else lowerWhile f.BelowLimit i)

end

end WarpModel
