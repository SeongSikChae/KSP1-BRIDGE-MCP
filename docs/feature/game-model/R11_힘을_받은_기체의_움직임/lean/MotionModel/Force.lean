module

public import AeroModel.Vessel
public import PropulsionModel.Engine
public import AttitudeModel.Motion

/-! 부품마다 받는 가속도와, 그것을 합친 기체의 가속도. -/

@[expose] public section

namespace MotionModel

open OrbitModel AeroModel PropulsionModel AttitudeModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 질량 `mass`(t)가 힘 `force`(kN)와, 질량과 상관없이 받는 가속도 `fall`(m/s²)을 함께 받을 때의 가속도. -/
def acceleration (fall : V3 α) (mass : α) (force : V3 α) : V3 α := fall + (1 / mass) • force

/-- 물리 프레임 하나 동안 힘을 받는 강체 부품. -/
structure LoadedPart (α : Type) where
  mass : α
  /-- 추력, 공기의 힘처럼 기체 밖에서 받거나 엔진이 내는 힘. -/
  outside : V3 α
  /-- 이어진 다른 부품에서 받는 힘. -/
  joint : V3 α

/-- 부품의 가속도. 게임은 기체의 질량 중심에서 한 번 구한 `fall`을 모든 부품에 똑같이 준다. -/
def LoadedPart.acceleration (fall : V3 α) (p : LoadedPart α) : V3 α :=
  MotionModel.acceleration fall p.mass (p.outside + p.joint)

def totalMass (parts : List (LoadedPart α)) : α := total (parts.map (·.mass))

def outsideForce (parts : List (LoadedPart α)) : V3 α := sumVectors (parts.map (·.outside))

def jointForce (parts : List (LoadedPart α)) : V3 α := sumVectors (parts.map (·.joint))

/-- 기체 질량 중심의 가속도: 부품 가속도의 질량 가중 평균. -/
def massCenterAcceleration (fall : V3 α) (parts : List (LoadedPart α)) : V3 α :=
  (1 / totalMass parts) • sumVectors (parts.map fun p => p.mass • p.acceleration fall)

/-- 자세가 `attitude`인 기체가 엔진과 공기에서 받는 힘. `parts`는 부품과 그 속도, `engines`는 엔진과 그 추력이고, 둘 다
기체 좌표로 적는다. 결과는 `attitude`를 적은 좌표의 것이다. -/
def flightForce (attitude : Axes α) (air : Air α) (parts : List (VesselPart α × V3 α))
    (engines : List (Engine α × α)) : V3 α :=
  attitude.toVessel (AeroModel.vesselForce air parts + PropulsionModel.vesselForce engines)

end MotionModel
