namespace WarpModel

/-- 시간 가속의 방식. -/
inductive WarpKind where
  /-- 레일 가속(게임 `HIGH`). -/
  | rails
  /-- 물리 가속(게임 `LOW`). -/
  | physics
  deriving DecidableEq, Repr

/-- 배율의 방식과 단. -/
structure WarpSetting where
  kind : WarpKind
  step : Nat
  deriving DecidableEq, Repr

/-- 비행 중 플레이어가 배율을 바꾸는 조작. 가속을 멈추는 키는 들지 않는다. -/
inductive WarpControl where
  /-- 화면의 배율 버튼. -/
  | button
  /-- 배율을 올리거나 내리는 키. `modifier`는 수정 키를 함께 누른 것이다. -/
  | key (modifier : Bool)
  deriving DecidableEq, Repr

/-- 게임이 조작을 받아들인다. 지금 방식은 보지 않는다. -/
def WarpControl.accepted (canTimeWarpHigh canTimeWarpLow : Bool) : WarpControl → Bool
  | .button => canTimeWarpHigh
  | .key modifier => if modifier then canTimeWarpLow else canTimeWarpHigh

/-- 조작한 뒤의 방식과 단. `requested`는 조작을 받아들였을 때 되는 것이다. -/
def WarpControl.apply (canTimeWarpHigh canTimeWarpLow : Bool) (control : WarpControl)
    (current requested : WarpSetting) : WarpSetting :=
  if control.accepted canTimeWarpHigh canTimeWarpLow then requested else current

end WarpModel