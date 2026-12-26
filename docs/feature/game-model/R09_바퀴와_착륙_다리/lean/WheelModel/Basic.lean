module

public import PropulsionModel

/-! 바퀴의 식이 함께 쓰는 반올림과 자르기. -/

@[expose] public section

namespace WheelModel

open OrbitModel AeroModel PropulsionModel

class RoundNum (α : Type) extends ExpNum α where
  /-- 가장 가까운 정수. 두 정수의 한가운데이면 짝수다. -/
  round : α → α

instance : RoundNum Float where
  toExpNum := inferInstance
  round := fun x => if x - x.floor == 0.5 then 2 * (x / 2).round else x.round

variable {α : Type} [RoundNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- `1 / scale` 단위로 반올림한 값. -/
def roundTo (scale x : α) : α := RoundNum.round (x * scale) / scale

/-- `x`를 `low`와 `high` 사이로 자른 값. -/
def clampBetween (low high x : α) : α := greatest low (least high x)

/-- `x`가 `low`에서 `high`까지 가운데 어디인지를 0과 1 사이로 나타낸 비율. -/
def shareBetween (low high x : α) : α :=
  if isSame low high then 0 else clampUnit ((x - low) / (high - low))

/-- `current`에서 `goal` 쪽으로 많아야 `step`만큼 간 값. -/
def moveToward (current goal step : α) : α :=
  if OrderedNum.lt step (Num.abs (goal - current)) then
    if OrderedNum.lt current goal then current + step else current - step
  else goal

end WheelModel
