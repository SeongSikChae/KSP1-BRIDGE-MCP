module

public import CouplingModel.Basic

/-! 합쳐진 기체의 질량과 속도, 도킹한 뒤 되돌아오는 중력. -/

@[expose] public section

namespace CouplingModel

open OrbitModel AeroModel PropulsionModel AttitudeModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 두 기체가 붙어 한 기체가 된 뒤. 도킹한 뒤 중력이 되돌아오는 동안 달라지는 속도는 들지 않는다. -/
def merged (a b : Side α) : Side α :=
  ⟨a.mass + b.mass, (1 / (a.mass + b.mass)) • (a.momentum + b.momentum)⟩

/-- 운동 에너지(kJ). -/
def Side.kineticEnergy (s : Side α) : α := s.mass * s.velocity.dot s.velocity / 2

/-- 도킹한 뒤 `frame`번째(1부터) 물리 프레임에 기체가 받는 중력의 비율. -/
def gravityShare (frame : Nat) : α := least 1 (Num.ofNat frame * 0.0625)

/-- 도킹한 뒤 중력을 덜 받아, 중력을 다 받았을 때보다 달라진 속도. `fallAcceleration`은 중력가속도이고, 게임이 자전
좌표계를 쓰는 동안에는 거기에 코리올리와 원심 가속도를 더한 것(`rotatingAcceleration`)이다. 중력이 되돌아오는 16
프레임 동안 그것과 프레임 시간이 바뀌지 않는다고 본다. 집게로 붙은 기체에는 생기지 않는다. -/
def easingDrift (dt : α) (fallAcceleration : V3 α) : V3 α :=
  sumVectors ((List.range 16).map fun n => ((gravityShare (n + 1) - 1) * dt) • fallAcceleration)

end CouplingModel
