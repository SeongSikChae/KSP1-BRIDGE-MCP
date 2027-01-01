module

public import AeroModel

/-! 중력가속도가 우주인에게 쌓여 의식을 잃게 하는 것. 중력가속도는 기체의 가속도계 값(G)이다. -/

@[expose] public section

namespace KerbalModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 중력가속도를 견디는 힘을 정하는 승무원의 값. -/
structure Hardiness (α : Type) where
  /-- 용기(0과 1 사이). -/
  courage : α
  /-- 직업과 등급에 따른 배수. -/
  traitMultiplier : α
  isBadass : Bool

/-- 누적의 한도에 곱하는 배수. `difficulty`는 난이도 설정의 배수다. -/
def Hardiness.tolerance (h : Hardiness α) (difficulty : α) : α :=
  (1 + 0.5 * h.courage) * h.traitMultiplier * (if h.isBadass then 1.5 else 1) * difficulty

/-- 누적이 늘지 않는 가장 큰 중력가속도. -/
def steadyGeeForce (tolerance : α) : α := Num.pow (900 * tolerance) 0.25

/-- 이보다 많이 쌓이면 의식을 잃는 누적. -/
def faintLoad (tolerance : α) : α := 60000 * tolerance

/-- 물리 프레임 하나에서 우주인이 겪는 것. -/
structure StrainFrame (α : Type) where
  geeForce : α
  /-- 그 프레임에 게임이 뽑은 수(0과 1 사이). -/
  draw : α
  dt : α
  /-- 게임 시각(s). -/
  time : α

/-- 난수를 곱하기 전, 1초에 누적이 느는 양. 0보다 작으면 준다. -/
def excessStrain (tolerance geeForce : α) : α :=
  Num.pow (least geeForce 20) 4 - 900 * tolerance

def StrainFrame.increment (f : StrainFrame α) (tolerance : α) : α :=
  let plain := excessStrain tolerance f.geeForce * f.dt
  (if OrderedNum.lt plain 0 then -Num.pow (-plain) 2 else plain) * (1 + (f.draw * 0.1 - 0.05))

/-- 우주인에게 쌓인 중력가속도와 의식. -/
structure Strain (α : Type) where
  load : α
  isUnconscious : Bool
  /-- 의식을 잃었을 때, 깨어나는 게임 시각(s). -/
  wakeTime : α
  /-- 중력가속도 때문에 의식을 잃었다(게임 `outDueToG`). 깨어난 다음 프레임에 풀린다. -/
  isOutFromStrain : Bool

/-- 물리 프레임 하나 뒤. `isOn`은 난이도 설정에서 승무원의 중력가속도 한계를 켰다는 뜻이다. -/
def Strain.frame (isOn : Bool) (tolerance : α) (s : Strain α) (f : StrainFrame α) : Strain α :=
  let load := if isOn then greatest 0 (s.load + f.increment tolerance) else 0
  if OrderedNum.lt (faintLoad tolerance) load then
    if s.isUnconscious then
      { s with
        load := faintLoad tolerance
        wakeTime := s.wakeTime + greatest f.dt (least (1.5 * f.dt) (f.increment tolerance)) }
    else ⟨faintLoad tolerance, true, f.time + 3, true⟩
  else if OrderedNum.lt (30000 * tolerance) load && s.isOutFromStrain then
    ⟨load, true, (if s.isUnconscious then s.wakeTime else f.time) + f.dt, true⟩
  else { s with load := load, isOutFromStrain := s.isOutFromStrain && s.isUnconscious }

/-- 화면 프레임마다 게임이 깨어날 때가 되었는지 본 뒤. -/
def Strain.wake (s : Strain α) (time : α) : Strain α :=
  if s.isUnconscious && !OrderedNum.lt time s.wakeTime then { s with isUnconscious := false }
  else s

/-- 잇따른 물리 프레임 뒤. 그동안 깨어나는 것은 보지 않는다. -/
def Strain.after (isOn : Bool) (tolerance : α) (s : Strain α) (frames : List (StrainFrame α)) :
    Strain α :=
  frames.foldl (Strain.frame isOn tolerance) s

end KerbalModel
