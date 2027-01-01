module

public import ResourceModel

/-! 배터리를 채우고 쓰는 것. -/

@[expose] public section

namespace PowerModel

open OrbitModel AeroModel ResourceModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 든 양과 빈 자리를 맞바꾼 탱크. -/
def emptied (t : Tank α) : Tank α := { t with amount := t.capacity - t.amount }

/-- 쓸 수 있는 배터리의 빈 자리의 합. -/
def vacant (s : Supply) (tanks : List (Tank α)) : α := s.stored (tanks.map emptied)

/-- `made`를 채운 뒤의 배터리. 빈 자리를 든 양으로 보고 쓰는 규칙을 그대로 적용한다. -/
def fill (s : Supply) (made : α) (tanks : List (Tank α)) : List (Tank α) :=
  (s.draw made (tanks.map emptied)).map emptied

/-- 배터리마다 용량의 `fillShare`배까지 남은 자리의 합. -/
def roomUpTo (s : Supply) (fillShare : α) (tanks : List (Tank α)) : α :=
  PropulsionModel.total ((tanks.filter s.uses).map fun t => greatest 0 (t.capacity * fillShare - t.amount))

/-- 장치 하나가 배터리에 더하거나 배터리에서 빼는 것. -/
structure Exchange (α : Type) where
  /-- 배터리의 우선순위를 본다. 거짓이면 쓸 수 있는 배터리를 모두 한 묶음으로 본다. -/
  isByPriority : Bool
  /-- 만든 양(양수)이나 쓴 양(음수). -/
  amount : α

/-- `s`가 쓸 수 있는 배터리를, 장치가 우선순위를 보는지에 맞춰 쓰는 것. -/
def Exchange.supply (e : Exchange α) (s : Supply) : Supply :=
  { s with isByPriority := e.isByPriority }

/-- 1초의 양이 `amount`인 것을 `frame`초 동안 한 것. -/
def Exchange.over (e : Exchange α) (frame : α) : Exchange α := { e with amount := e.amount * frame }

/-- 장치 하나가 만들었거나 쓴 뒤의 배터리. -/
def change (s : Supply) (tanks : List (Tank α)) (e : Exchange α) : List (Tank α) :=
  if OrderedNum.lt e.amount 0 then (e.supply s).draw (-e.amount) tanks
  else fill (e.supply s) e.amount tanks

/-- 장치들이 차례로 만들거나 쓴 뒤의 배터리. -/
def changeEach (s : Supply) (exchanges : List (Exchange α)) (tanks : List (Tank α)) :
    List (Tank α) :=
  exchanges.foldl (change s) tanks

/-- 차례로 쓰는 장치들이 저마다 요구한 만큼 받는다. `amount`는 요구한 양(0 이상)이다. -/
def IsMet (s : Supply) : List (Exchange α) → List (Tank α) → Prop
  | [], _ => True
  | e :: rest, tanks =>
    (e.supply s).received e.amount tanks = e.amount ∧
      IsMet s rest ((e.supply s).draw e.amount tanks)

/-- 레일 가속에서 프레임의 길이. -/
def railFrame (warp : α) : α := 0.02 * warp

end PowerModel
