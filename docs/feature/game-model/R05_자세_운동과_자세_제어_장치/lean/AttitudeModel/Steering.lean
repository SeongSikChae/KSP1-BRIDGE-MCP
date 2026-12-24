module

public import AttitudeModel.Motion

/-! 조종 입력과 전개가 정하는 조종면과 에어브레이크의 편향각. -/

@[expose] public section

namespace AttitudeModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 조종 입력을 따르는 조종면. -/
structure SteeredSurface (α : Type) where
  /-- 조종면 부품의 좌표축. 오른쪽 축이 경첩이다. -/
  axes : Axes α
  place : V3 α
  /-- 입력으로 움직이는 가장 큰 편향각(°). -/
  range : α
  /-- 1초에 움직이는 편향각(°). -/
  speed : α
  /-- 1이나 −1(게임 `deflectionDirection`). -/
  side : α

/-- 플레이어가 조종면마다 정하는 것. -/
structure SurfaceSettings (α : Type) where
  /-- 조종 권한 제한. 1이 100%이고, 음수이면 거꾸로 움직인다. -/
  limit : α
  usesPitch : Bool
  usesRoll : Bool
  usesYaw : Bool
  /-- 펼친 조종면에 더하는 각도(°, 부호 포함). 펼치지 않았으면 0이다. -/
  deployAngle : α

/-- 게임 `Mathf.Sign`. 0의 부호는 1이다. -/
def signOf (x : α) : α := if OrderedNum.lt x 0 then -1 else 1

/-- 조종면이 따르는 피치와 요 입력. -/
def SurfaceSettings.pitchYaw (s : SurfaceSettings α) (control : V3 α) : V3 α :=
  ⟨if s.usesPitch then control.x else 0, 0, if s.usesYaw then control.z else 0⟩

/-- 조종면이 움직여 가려는 편향각. `center`는 기체의 질량 중심이다. -/
def SteeredSurface.target (f : SteeredSurface α) (s : SurfaceSettings α) (center control : V3 α) :
    α :=
  let seen := f.axes.toPart (center - f.place)
  let across : V3 α := ⟨seen.x, 0, seen.z⟩
  let nose := baseAxes.up
  let facing := Num.abs ((unit across).dot (f.axes.toPart nose))
  let roll := if s.usesRoll then
      seen.x * (1 - (facing * 0.5 + 0.5)) * signOf (f.axes.up.dot nose) * control.y * signOf f.range
    else 0
  let bend := (s.pitchYaw control).dot f.axes.right
  let ahead := if OrderedNum.lt seen.y 0 then -bend else bend
  let angle := f.range * (f.side * clampTo 1 (ahead - roll)) * s.limit
  clampTo (1.5 * f.range) (angle + s.deployAngle) * f.side

/-- 에어브레이크가 움직여 가려는 편향각. 롤 입력은 따르지 않는다. -/
def SteeredSurface.brakeTarget (f : SteeredSurface α) (s : SurfaceSettings α)
    (center control : V3 α) : α :=
  let nose := baseAxes.up
  let along := f.axes.up.dot nose • nose
  let pushed := (s.pitchYaw control).dot (along.cross (perpendicular (center - f.place) nose))
  clampTo (1.5 * f.range) (clampUnit pushed * f.range * s.limit + s.deployAngle)

/-- `now`에서 `goal` 쪽으로 `step`까지만 옮긴 값. -/
def moveToward (now goal step : α) : α :=
  if OrderedNum.lt step (Num.abs (goal - now)) then now + signOf (goal - now) * step else goal

/-- 한 물리 프레임 뒤의 편향각. 게임은 같은 프레임의 힘을 이 편향각으로 구한다. -/
def SteeredSurface.next (f : SteeredSurface α) (goal dt deflection : α) : α :=
  moveToward deflection goal (f.speed * dt)

/-- 힘을 구할 때의 편향각. 편향각이 약 0.162°보다 작으면 게임은 편향되지 않은 것으로 본다. -/
def seenDeflection (deflection : α) : α :=
  if OrderedNum.lt (1 - 0.000001) (Num.cos (deflection / 2 * Num.pi / 180)) then 0 else deflection

/-- 편향각이 `deflection`인 조종면. -/
def steered (c : ControlSurface α) (deflection : α) : ControlSurface α :=
  { c with deflection := seenDeflection deflection }

end AttitudeModel
