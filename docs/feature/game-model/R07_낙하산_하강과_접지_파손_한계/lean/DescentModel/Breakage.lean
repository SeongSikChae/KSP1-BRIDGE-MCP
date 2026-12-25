module

public import AeroModel

/-! 부품이 충돌, 압력, 가속도로 부서지는 한계. -/

@[expose] public section

namespace DescentModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-! ## 충돌 -/

/-- 부품이 겪은 충돌. -/
structure Impact (α : Type) where
  /-- 부딪힌 상대와의 상대 속력(m/s). -/
  speed : α
  /-- 상대에 강체가 있으면 그 질량(t). 지형과 건물은 `none`이다. -/
  otherMass : Option α

/-- 한계가 `tolerance`(m/s)인 부품이 충돌로 부서진다. -/
def Impact.breaks (i : Impact α) (tolerance : α) : Bool :=
  OrderedNum.lt tolerance i.speed &&
    i.otherMass.all fun mass => OrderedNum.lt tolerance (i.speed * mass)

/-- 충돌을 받은 부품과 거기 붙은 자식 부품. -/
inductive StruckPart (α : Type)
  /-- `isTouched`는 게임이 이 부품의 충돌 판정에 쓰는 충돌체(`Part.collider`)가 닿았다는 뜻이다. `isLight`는 부모가 이
  부품에게 충돌을 넘긴다는 뜻이다: 붙어 있고 부서지지 않았으며 물리 비중이 온전하지 않다. -/
  | part (tolerance : α) (isTouched isLight : Bool) (children : List (StruckPart α))

mutual

/-- 충돌을 판정하는 부품의 한계. 자기 충돌체가 닿은 부품이 없으면 판정하지 않는다. -/
def StruckPart.judged : StruckPart α → Option α
  | .part tolerance isTouched _ children =>
    if isTouched then some tolerance else judgedAmong children

/-- 부품들 가운데 충돌을 넘겨받아 판정하는 첫 부품의 한계. -/
def judgedAmong : List (StruckPart α) → Option α
  | [] => none
  | .part tolerance isTouched isLight children :: rest =>
    if isLight then
      (StruckPart.part tolerance isTouched isLight children).judged.or (judgedAmong rest)
    else judgedAmong rest

end

/-- 충돌을 받은 부품이나 넘겨받은 부품이 부서진다. `isJudged`는 게임이 충돌을 보는 때라는 뜻이다. -/
def StruckPart.breaks (p : StruckPart α) (isJudged : Bool) (i : Impact α) : Bool :=
  isJudged && p.judged.any i.breaks

/-! ## 압력과 가속도 -/

/-- m/s². -/
def standardGravity : α := 9.80665

/-- 부품이 받는 압력(kPa). 공기 흐름에서 가려진 부품은 판정하지 않으므로 0이다. -/
def partPressure (staticPressure dynamicPressure : α) (isShielded : Bool) : α :=
  if isShielded then 0 else staticPressure + dynamicPressure

/-- 기체의 가속도계 값(G). `recent`는 게임이 쌓은 최근 20개 물리 프레임의 가속도, `gravity`는 지금의
중력가속도(m/s²)다. -/
def geeForce (recent : List (V3 α)) (gravity : V3 α) : α :=
  (((1 / 20 : α) • recent.foldr (· + ·) zeroVector) - gravity).norm / standardGravity

/-- 압력이나 가속도의 한계. -/
structure LoadLimit (α : Type) where
  /-- 난이도 설정에서 이 한계를 켰다. -/
  isOn : Bool
  limit : α

/-- 값 `load`가 한계를 넘은 물리 프레임에 뽑힌 수가 이 값 이하이면 부서진다. -/
def LoadLimit.threshold (l : LoadLimit α) (dt load : α) : α := 0.8 * dt * (load / l.limit)

def LoadLimit.isExceeded (l : LoadLimit α) (load : α) : Bool := l.isOn && OrderedNum.lt l.limit load

/-- 길이 `dt`(s)인 물리 프레임에 부품이 부서진다. `draw`는 게임이 0과 1 사이에서 뽑은 수다. -/
def LoadLimit.breaks (l : LoadLimit α) (dt load draw : α) : Bool :=
  l.isExceeded load && !OrderedNum.lt (l.threshold dt load) draw

/-- 물리 프레임 하나에 부품이 부서질 확률. -/
def LoadLimit.chance (l : LoadLimit α) (dt load : α) : α :=
  if l.isExceeded load then least 1 (l.threshold dt load) else 0

/-- 프레임마다의 길이와 값에서, 그동안 부서지지 않을 확률. -/
def LoadLimit.survival (l : LoadLimit α) (frames : List (α × α)) : α :=
  frames.foldr (fun frame rest => (1 - l.chance frame.1 frame.2) * rest) 1

end DescentModel
