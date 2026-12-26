module

public import WheelModel.Strut

/-! 타이어의 미끄러짐과 마찰. -/

@[expose] public section

namespace WheelModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type} [RoundNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 지면 위의 벡터. 앞뒤와 좌우의 두 성분이다. -/
structure Planar (α : Type) where
  side : α
  forward : α

instance : Add (Planar α) := ⟨fun a b => ⟨a.side + b.side, a.forward + b.forward⟩⟩
instance : Sub (Planar α) := ⟨fun a b => ⟨a.side - b.side, a.forward - b.forward⟩⟩
instance : SMul α (Planar α) := ⟨fun c a => ⟨c * a.side, c * a.forward⟩⟩

def Planar.length (a : Planar α) : α := Num.sqrt (a.side * a.side + a.forward * a.forward)

/-- 마찰 곡선이 지나는 점. -/
structure GripPoint (α : Type) where
  /-- 미끄러지는 속력(m/s). -/
  slip : α
  /-- 하중에 대한 마찰의 비율. -/
  grip : α

/-- 타이어의 마찰 곡선. -/
structure Tire (α : Type) where
  adherent : GripPoint α
  peak : GripPoint α
  limit : GripPoint α

def GripPoint.flatKey (p : GripPoint α) : Key α := ⟨p.slip, p.grip, 0, 0⟩

/-- 미끄러지는 속력이 `slip`(m/s)일 때 하중에 대한 마찰의 비율. -/
def Tire.gripAt (t : Tire α) (slip : α) : α :=
  if !OrderedNum.lt t.adherent.slip slip then t.adherent.grip
  else if OrderedNum.lt slip t.peak.slip then hermite t.adherent.flatKey t.peak.flatKey slip
  else if OrderedNum.lt slip t.limit.slip then hermite t.peak.flatKey t.limit.flatKey slip
  else t.limit.grip

/-- 세 점의 비율에 같은 배수를 곱한 곡선. -/
def Tire.scaled (t : Tire α) (factor : α) : Tire α :=
  { adherent := { t.adherent with grip := t.adherent.grip * factor }
    peak := { t.peak with grip := t.peak.grip * factor }
    limit := { t.limit with grip := t.limit.grip * factor } }

/-- 해수면 중력이 `surfaceGee`(G)인 천체에서 자동 마찰이 곡선에 곱하는 배수. `slope`는 부품의 값이다. -/
def autoFriction (slope surfaceGee : α) : α := clampBetween 0.4 10 (surfaceGee * slope + 0.4)

/-- 바퀴가 지면에 대해 미끄러지는 속도(m/s). 앞뒤 성분은 각속도 × 반지름에서 바퀴 자리의 속도를 뺀 것이라, 앞으로
헛도는 바퀴에서 0보다 크다. `spin`은 바퀴의 각속도(rad/s), `radius`는 실제 바퀴의 반지름(m), `velocity`는 바퀴 자리의
속도다. -/
def wheelSlip (spin radius : α) (velocity : Planar α) : Planar α :=
  ⟨velocity.side, spin * radius - velocity.forward⟩

/-- 타이어의 마찰을 정하는 하중(kN). `contactCosine`은 바퀴가 지면에 대해 옆으로 기운 각의 코사인이다. 바퀴의 위쪽을
지면의 옆 방향과 법선이 이루는 면에 비추어 법선과 이루는 각을 재므로, 앞뒤로만 기운 바퀴에서는 1이다. 지면에 닿지 않은
바퀴의 하중은 0이다. -/
def tireLoad (isTouching : Bool) (suspensionForce contactCosine minimumLoad : α) : α :=
  if isTouching then greatest minimumLoad (suspensionForce * contactCosine) else 0

/-- 타이어가 `wheelSlip`의 속도 `slip`으로 미끄러질 때 마찰 곡선이 정하는 힘(kN). 기체가 받는 쪽으로 적어, 옆으로는
`slip`의 반대쪽, 앞뒤로는 `slip`과 같은 쪽이다. 그래서 앞으로 헛도는 바퀴에서는 앞쪽이다. 게임이 기체에 주는 힘은 크기와
방향이 이것과 다를 수 있다. -/
def Tire.force (t : Tire α) (load : α) (slip : Planar α) : Planar α :=
  if OrderedNum.lt slip.length 0.000001 then ⟨0, 0⟩
  else (load * t.gripAt slip.length) • ((1 / slip.length) • ⟨-slip.side, slip.forward⟩)

end WheelModel
