module

public import AttitudeModel
public import KerbalModel.Movement

/-! 우주인의 낙하산이 펴지는 조건, 다 펴진 낙하산의 양력, 매달린 우주인의 조종. 몸의 축과 각속도는 게임의 왼손 좌표
성분으로 적는다. -/

@[expose] public section

namespace KerbalModel

open OrbitModel AeroModel DescentModel AttitudeModel

variable {α : Type}

attribute [local instance] wholeLiteral decimalLiteral

/-- 우주인이 낙하산을 쓸 수 있다. `requiredLevel`은 그 직업이 낙하산을 쓰는 데 드는 등급이다. -/
def canUseChute (hasChute : Bool) (level requiredLevel : Nat) : Bool :=
  hasChute && requiredLevel ≤ level

/-- 낙하산을 멘 우주인의 지금. -/
structure ChuteWearer where
  posture : Posture
  isPackOn : Bool
  isLanded : Bool
  isSplashed : Bool
  /-- 몸이 조금이라도 물에 잠겼다. -/
  isSubmerged : Bool

/-- 대기하는 낙하산이 반펼침이 되는 것을 우주인의 상태가 막지 않는다. -/
def ChuteWearer.allowsOpening (w : ChuteWearer) : Bool :=
  (w.posture = .floating || w.posture = .stumbled || w.posture = .underSemiCanopy ||
      w.posture = .seated) &&
    !w.isPackOn &&
    !(w.isSplashed && (w.posture ≠ .seated || w.isSubmerged)) &&
    !(w.isLanded && w.posture ≠ .seated)

section Frame

variable [OrderedNum α]

/-- 우주인의 낙하산이 이 프레임에 대기에서 반펼침이 된다. -/
def ChuteWearer.opens (w : ChuteWearer) (s : ChuteSettings α) (i : ChuteSurroundings α)
    (c : Chute α) : Bool :=
  c.phase = .armed && w.allowsOpening && !i.isOnRails && s.opens i c

/-- 우주인의 몸에서 오른쪽, 위, 앞을 향한 축(길이 1). -/
structure BodyAxes (α : Type) where
  right : V3 α
  up : V3 α
  forward : V3 α

/-- 다 펴진 낙하산의 날개 면 둘. -/
def canopySurfaces (axes : BodyAxes α) (upCoefficient sideCoefficient : α) :
    List (LiftingSurface α) :=
  [{ normal := (-1 : α) • axes.up, coefficient := upCoefficient, curves := wingCurves,
      isTwoSided := false, isPerpendicularOnly := false, hasOwnDrag := false,
      isNodeCovered := false },
    { normal := axes.right, coefficient := sideCoefficient, curves := wingCurves,
      isTwoSided := true, isPerpendicularOnly := false, hasOwnDrag := false,
      isNodeCovered := false }]

/-- 낙하산의 날개 면이 내는 힘(kN). 다 펴졌을 때만 난다. -/
def canopyLift (axes : BodyAxes α) (upCoefficient sideCoefficient : α) (phase : ChutePhase)
    (flow : SurfaceFlow α) : V3 α :=
  if phase = .deployed then
    ((canopySurfaces axes upCoefficient sideCoefficient).map fun s => s.force flow).foldr
      (· + ·) zeroVector
  else zeroVector

end Frame

/-- 우주인 cfg의 낙하산 조종 값. -/
structure CanopySteering (α : Type) where
  /-- 펼침과 반펼침에서 몸을 앞으로 기울이는 각(°). -/
  deployedPitch : α
  semiDeployedPitch : α
  /-- 입력 1에 더하는 각속도(rad/s). -/
  pitchRate : α
  yawRate : α
  rollRate : α

variable [AngleNum α]

/-- `start` 방향을 `goal` 방향으로 1초에 돌리는 각속도(rad/s). 두 방향이 꼭 반대이면 0이다. -/
def turnToward (start goal : V3 α) : V3 α :=
  AngleNum.atan2 (start.cross goal).norm (start.dot goal) • unit (start.cross goal)

/-- 다 펴진 낙하산에 매달린 우주인의 각속도(rad/s). 입력은 −1과 1 사이다. -/
def CanopySteering.deployedSpin (s : CanopySteering α) (axes : BodyAxes α) (gravity : V3 α)
    (pitchInput turnInput : α) : V3 α :=
  turnToward axes.up (rotateAbout axes.right s.deployedPitch (unit ((-1 : α) • gravity))) +
    (s.pitchRate * pitchInput) • axes.right + (s.yawRate * turnInput) • axes.up -
    (s.rollRate * turnInput) • axes.forward

/-- 반펼침인 낙하산에 매달린 우주인의 각속도(rad/s). `velocity`는 표면 속도다. -/
def CanopySteering.semiDeployedSpin (s : CanopySteering α) (axes : BodyAxes α)
    (velocity : V3 α) : V3 α :=
  turnToward axes.up (rotateAbout axes.right s.semiDeployedPitch (unit ((-1 : α) • velocity)))

end KerbalModel
