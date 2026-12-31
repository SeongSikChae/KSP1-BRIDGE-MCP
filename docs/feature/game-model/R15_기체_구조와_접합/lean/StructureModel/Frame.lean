module

public import PropulsionModel.Real
public import StructureModel.Joint

/-! 여러 접합으로 엮인 부품들이 한 평면에서 조금 움직여 하중과 균형을 이룬 모양. 부품은 번호로 부르고, 접합이 고리를 이루어도
된다. -/

@[expose] public section

namespace StructureModel

open OrbitModel AeroModel PropulsionModel

/-- 평면의 점이나 벡터. -/
structure Planar where
  along : ℝ
  across : ℝ

/-- 부품 하나의 작은 움직임: 질량 중심이 옮겨 간 만큼과 돈 각도. -/
structure Move where
  shift : Planar
  turn : ℝ

/-- 질량 중심이 `center`인 부품이 `m`만큼 움직일 때 그 부품에 붙은 점 `p`가 옮겨 간 만큼. -/
def Move.carry (m : Move) (center p : Planar) : Planar :=
  ⟨m.shift.along - m.turn * (p.across - center.across),
    m.shift.across + m.turn * (p.along - center.along)⟩

/-- 두 부품을 한 점에서 잇는 접합. -/
structure Tie where
  one : ℕ
  other : ℕ
  point : Planar
  bend : Hold ℝ

/-- 부품마다의 질량 중심 `centers`에서 움직임 `moves`가 접합을 떼어 놓지 않는다: 이어진 점이 두 부품에서 같이 옮겨 가고, 꺾이지
않는 접합이면 두 부품이 같이 돈다. -/
def Tie.Allows (t : Tie) (centers : ℕ → Planar) (moves : ℕ → Move) : Prop :=
  (moves t.one).carry (centers t.one) t.point = (moves t.other).carry (centers t.other) t.point ∧
    match t.bend with
    | .fixed => (moves t.one).turn = (moves t.other).turn
    | .spring _ => True

/-- 움직임 `moves`에서 접합이 버티는 회전력이 움직임 `trial`에 하는 일. -/
noncomputable def Tie.resist (t : Tie) (moves trial : ℕ → Move) : ℝ :=
  match t.bend with
  | .fixed => 0
  | .spring stiffness => stiffness * ((moves t.other).turn - (moves t.one).turn) *
      ((trial t.other).turn - (trial t.one).turn)

/-- 부품 하나가 받는 하중: 질량 중심에 받는 힘과 회전력. -/
structure Push where
  part : ℕ
  force : Planar
  torque : ℝ

/-- 하중이 미는 쪽으로 움직인 만큼: 하중마다 힘 × 힘을 받은 곳이 그 방향으로 옮겨 간 거리와 회전력 × 그 방향으로 돈 각도를 더한
것. 하중이 힘 하나이면 힘 × 그 부품의 처짐이다. -/
noncomputable def yielding (pushes : List Push) (moves : ℕ → Move) : ℝ :=
  total (pushes.map fun p => p.force.along * (moves p.part).shift.along +
    p.force.across * (moves p.part).shift.across + p.torque * (moves p.part).turn)

/-- `held`의 부품은 움직이지 않고 어느 접합도 떨어지지 않는 움직임. -/
def Fits (ties : List Tie) (held : ℕ → Prop) (centers : ℕ → Planar) (moves : ℕ → Move) : Prop :=
  (∀ part, held part → moves part = ⟨⟨0, 0⟩, 0⟩) ∧ ∀ t ∈ ties, t.Allows centers moves

/-- `moves`만큼 움직인 기체에서 접합들이 하중과 균형을 이룬다(가상 일). -/
def Rests (ties : List Tie) (held : ℕ → Prop) (centers : ℕ → Planar) (pushes : List Push)
    (moves : ℕ → Move) : Prop :=
  Fits ties held centers moves ∧ ∀ trial, Fits ties held centers trial →
    total (ties.map fun t => t.resist moves trial) = yielding pushes trial

end StructureModel
