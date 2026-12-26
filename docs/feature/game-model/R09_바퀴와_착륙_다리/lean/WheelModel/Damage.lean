module

public import WheelModel.Basic

/-! 바퀴와 다리가 망가지고 터지는 조건. -/

@[expose] public section

namespace WheelModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type} [RoundNum α]

attribute [local instance] wholeLiteral decimalLiteral

inductive WheelCondition
  | intact
  | damaged
  | exploded
  deriving DecidableEq, Repr

/-- 파손 부품의 값. -/
structure WheelLimits (α : Type) where
  stressTolerance : α
  /-- 프레임 하나에 늘어도 견디는 하중(kN). -/
  impactTolerance : α
  explodeMultiplier : α
  /-- 견디는 접지 속력과 부딪친 속력(m/s). 0 이하이면 두 속력을 보지 않는다. -/
  impactSpeed : α
  deflectionMagnitude : α
  slipMagnitude : α
  deflectionSharpness : α
  slipSharpness : α

/-- 게임이 부품의 파손을 보는 때. -/
inductive DamageWatch
  /-- 발사 전. -/
  | prelaunch
  /-- 레일. -/
  | packed
  | flying
  deriving DecidableEq, Repr

/-- 프레임 하나에 게임이 읽는 값. -/
structure WheelLoad (α : Type) where
  watch : DamageWatch
  /-- 프레임의 길이(s). -/
  dt : α
  /-- 눌린 길이에서 충돌체의 중심이 내려간 길이를 뺀 깊이(m)와 용수철(kN/m). 지면에 닿지 않았으면 깊이는 0이다. -/
  contactDepth : α
  spring : α
  /-- 지면에 대해 미끄러지는 속력(m/s). 앞뒤 성분은 부품에 적힌 반지름으로 구한 값이다. -/
  slipSpeed : α
  /-- 타이어의 마찰을 정하는 하중(kN). -/
  tireLoad : α
  /-- 중력가속도(m/s²). -/
  gravity : α
  /-- 게임 설정의 하중 부담 배수와 미끄러짐 부담 배수. -/
  weightMultiplier : α
  slipMultiplier : α
  /-- 수리한 뒤 약해진 부담의 배수. 수리한 적이 없으면 1이다. -/
  repairFactor : α
  /-- 치트로 충돌 파손을 껐다. -/
  ignoresCrash : Bool

/-- 게임이 파손을 보려고 이어서 가지는 값. -/
structure WheelHealth (α : Type) where
  condition : WheelCondition
  /-- 앞 프레임의 값이 있다. -/
  isTracking : Bool
  deflection : α
  slip : α
  tireLoad : α
  /-- 부담이 한계 이상으로 이어진 시간(s). -/
  overtime : α
  /-- 부담과 하중의 급증을 보지 않는 남은 시간(s). -/
  quietTime : α
  /-- 부담의 한계를 낮추려고 0과 1 사이에서 뽑은 수. -/
  draw : α

/-- 바퀴에 실린 질량(t)으로 본 하중. -/
def WheelLoad.carriedMass (i : WheelLoad α) : α := greatest 0 (i.contactDepth * i.spring / i.gravity)

def WheelLimits.deflectionNow (l : WheelLimits α) (i : WheelLoad α) : α :=
  l.deflectionMagnitude * i.carriedMass

def WheelLimits.slipNow (l : WheelLimits α) (i : WheelLoad α) : α :=
  l.slipMagnitude * i.carriedMass * (i.slipSpeed * i.dt)

/-- 이동 평균을 이 프레임까지 이은 값. -/
def WheelHealth.track (h : WheelHealth α) (l : WheelLimits α) (i : WheelLoad α) : WheelHealth α :=
  if h.isTracking then
    { h with
      deflection := blend h.deflection (l.deflectionNow i) (l.deflectionSharpness * i.dt)
      slip := blend h.slip (l.slipNow i) (l.slipSharpness * i.dt)
      tireLoad := i.tireLoad }
  else
    { h with
      isTracking := true
      deflection := l.deflectionNow i
      slip := l.slipNow i
      tireLoad := i.tireLoad }

def WheelHealth.stress (h : WheelHealth α) (l : WheelLimits α) (i : WheelLoad α) : α :=
  clampBetween 0 l.stressTolerance
    (h.deflection * i.repairFactor * i.weightMultiplier + h.slip * i.repairFactor * i.slipMultiplier)

def WheelHealth.stressLimit (h : WheelHealth α) (l : WheelLimits α) : α :=
  l.stressTolerance - h.draw * l.stressTolerance * 0.02

/-- 부담이 `stress`로 한계 `limit` 이상일 때 망가지지 않고 견디는 시간(s). -/
def enduredTime (stress limit : α) : α :=
  0.25 + 0.25 * (1 - clampUnit ((stress - limit) / (limit / 2)))

/-- 프레임 하나에 는 하중(kN). `previous`는 앞 프레임의 하중이다. -/
def WheelLoad.surge (i : WheelLoad α) (previous : α) : α :=
  (i.tireLoad - previous) * i.gravity / 9.80665

def WheelLimits.conditionAfterSurge (l : WheelLimits α) (surge : α) (current : WheelCondition) :
    WheelCondition :=
  if !OrderedNum.lt surge (l.impactTolerance * l.explodeMultiplier) then .exploded
  else if !OrderedNum.lt surge l.impactTolerance then .damaged
  else current

/-- 새로 닿은 뒤의 값. 부품이 갈라지거나 합쳐지거나 바뀐 뒤와, 게임이 멈춘 바퀴를 제자리에 붙잡은 뒤의 남은 시간은
이것과 다를 수 있다. -/
def WheelHealth.quieted (h : WheelHealth α) : WheelHealth α := { h with quietTime := 8 }

/-- 레일이거나 이미 망가진 부품의 값. -/
def WheelHealth.forgotten (h : WheelHealth α) : WheelHealth α :=
  { h.quieted with isTracking := false, deflection := 0, slip := 0, tireLoad := 0, overtime := 0 }

/-- 프레임 하나를 지난 뒤의 값. -/
def WheelHealth.frame (h : WheelHealth α) (l : WheelLimits α) (i : WheelLoad α) : WheelHealth α :=
  match i.watch, h.condition with
  | .prelaunch, _ => h
  | .flying, .intact =>
    let previousLoad := if h.isTracking then h.tireLoad else i.tireLoad
    let next := h.track l i
    if OrderedNum.lt 0 h.quietTime then { next with quietTime := h.quietTime - i.dt }
    else
      let stress := next.stress l i
      let limit := next.stressLimit l
      let isOver := !OrderedNum.lt stress limit
      let overtime := if isOver then h.overtime + i.dt else 0
      let afterStress : WheelCondition :=
        if isOver && OrderedNum.lt (enduredTime stress limit) overtime then .damaged else .intact
      { next with
        overtime
        condition :=
          if i.ignoresCrash then afterStress
          else l.conditionAfterSurge (i.surge previousLoad) afterStress }
  | _, _ => h.forgotten

/-- 차례로 이어지는 프레임을 모두 지난 뒤의 값. -/
def WheelHealth.run (h : WheelHealth α) (l : WheelLimits α) (frames : List (WheelLoad α)) :
    WheelHealth α :=
  frames.foldl (fun health i => health.frame l i) h

/-- 바퀴나 다리가 지면에 새로 닿거나, 바퀴를 감싼 충돌체가 부딪친 때의 속도. -/
structure Touch (α : Type) where
  /-- 닿은 물체에서 본 부품의 속도(m/s). -/
  velocity : V3 α
  /-- 닿은 면의 법선. 길이는 1이다. -/
  normal : V3 α
  /-- 게임 설정에서 이렇게 닿아 망가지는 것을 켰다. 새로 닿는 것과 충돌체가 부딪치는 것은 설정이 따로 있다. -/
  isJudged : Bool

/-- 닿은 면에 수직인 속력(m/s). -/
def Touch.normalSpeed (t : Touch α) : α := Num.abs (t.velocity.dot t.normal)

def WheelLimits.breaksOnTouch (l : WheelLimits α) (t : Touch α) : Bool :=
  t.isJudged && OrderedNum.lt 0 l.impactSpeed && !OrderedNum.lt t.normalSpeed l.impactSpeed

/-- 새로 닿은 뒤의 값. -/
def WheelHealth.touch (h : WheelHealth α) (l : WheelLimits α) (t : Touch α) : WheelHealth α :=
  if l.breaksOnTouch t && h.condition == .intact then { h.quieted with condition := .damaged }
  else h.quieted

/-- 바퀴를 감싼 충돌체가 부딪친 뒤의 값. 바퀴가 이미 지면에 닿아 있었는지는 보지 않는다. -/
def WheelHealth.strike (h : WheelHealth α) (l : WheelLimits α) (t : Touch α) : WheelHealth α :=
  if l.breaksOnTouch t && h.condition == .intact then { h with condition := .damaged } else h

end WheelModel
