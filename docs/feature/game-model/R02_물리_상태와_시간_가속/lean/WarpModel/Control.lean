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

/-- 자동 가속 중일 수 있는 렌더 프레임에서 조작한 뒤의 방식과 단. 자동 가속이 아직 내리기 시작하지 않았고
(`waiting`) 그 렌더 프레임에 물리 프레임이 있으면(`physicsFrame`), 증감 키는 물리 프레임이 먼저 처리해 `pressed`가 되고
그 뒤에 여느 때처럼 한 번 더 처리된다. `requested`는 조작을 받아들였을 때 그때의 방식과 단에서 되는 것이다. -/
def WarpControl.respond (waiting physicsFrame canTimeWarpHigh canTimeWarpLow : Bool)
    (control : WarpControl) (current pressed : WarpSetting)
    (requested : WarpSetting → WarpSetting) : WarpSetting :=
  let before := match control with
    | .button => current
    | .key _ => if waiting && physicsFrame then pressed else current
  control.apply canTimeWarpHigh canTimeWarpLow before (requested before)

/-- 비행 중 배율을 바꾸려는 쪽. -/
inductive WarpSource where
  /-- 플레이어의 조작. -/
  | player (control : WarpControl)
  /-- 정한 시각까지 가속하는 기능(게임 `TimeWarp.WarpTo`). -/
  | autoWarp
  deriving DecidableEq, Repr

/-- 게임이 요청을 받아들이는지. 플레이어의 조작은 난이도 설정을 보고 정하고, 자동 가속은 설정과 상관없이 받아들인다. -/
def WarpSource.accepted (canTimeWarpHigh canTimeWarpLow : Bool) : WarpSource → Bool
  | .player control => control.accepted canTimeWarpHigh canTimeWarpLow
  | .autoWarp => true

end WarpModel