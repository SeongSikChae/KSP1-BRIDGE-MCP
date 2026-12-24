module

public import PropulsionModel.Basic

/-! 플레이어가 부품 창의 단추로 자원을 옮기는 것. 단추를 한 번 누른 뒤 끝날 때까지다. -/

@[expose] public section

namespace ResourceModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral

/-- 옮기는 데 드는 탱크 하나. -/
structure Store (α : Type) where
  amount : α
  capacity : α

/-- 받는 탱크가 주는 탱크 하나에서 `dt`초 동안 받는 양. `sharers`는 단추를 누를 때 센 상대 탱크의 수다. -/
def pourAmount (sharers dt : α) (giver receiver : Store α) : α :=
  least (least (receiver.capacity / 20 / sharers * dt) giver.amount)
    (receiver.capacity - receiver.amount)

/-- "받기"를 누를 때 세는 수: 비지 않은 주는 탱크. -/
def countGivers (givers : List (Store α)) : α :=
  Num.ofNat (givers.filter fun g => OrderedNum.lt 0 g.amount).length

/-- "주기"를 누를 때 세는 수: 가득 차지 않은 받는 탱크. -/
def countReceivers (receivers : List (Store α)) : α :=
  Num.ofNat (receivers.filter fun r => OrderedNum.lt r.amount r.capacity).length

/-- "받기"의 한 프레임: 탱크 하나가 여러 탱크에서 차례로 받는다. 주는 탱크들과 받는 탱크를 낸다. -/
def receiveAll (sharers dt : α) (receiver : Store α) : List (Store α) → List (Store α) × Store α
  | [] => ([], receiver)
  | giver :: rest =>
    let moved := pourAmount sharers dt giver receiver
    let others := receiveAll sharers dt { receiver with amount := receiver.amount + moved } rest
    ({ giver with amount := giver.amount - moved } :: others.1, others.2)

/-- "주기"의 한 프레임: 탱크 하나가 여러 탱크에 차례로 준다. 주는 탱크와 받는 탱크들을 낸다. -/
def giveAll (sharers dt : α) (giver : Store α) : List (Store α) → Store α × List (Store α)
  | [] => (giver, [])
  | receiver :: rest =>
    let moved := pourAmount sharers dt giver receiver
    let others := giveAll sharers dt { giver with amount := giver.amount - moved } rest
    (others.1, { receiver with amount := receiver.amount + moved } :: others.2)

/-- "받기"를 누른 뒤 길이가 `times`인 프레임들이 지난 결과. -/
def receiveOver (times : List α) (givers : List (Store α)) (receiver : Store α) :
    List (Store α) × Store α :=
  times.foldl (fun now dt => receiveAll (countGivers givers) dt now.2 now.1) (givers, receiver)

/-- "주기"를 누른 뒤 길이가 `times`인 프레임들이 지난 결과. -/
def giveOver (times : List α) (giver : Store α) (receivers : List (Store α)) :
    Store α × List (Store α) :=
  times.foldl (fun now dt => giveAll (countReceivers receivers) dt now.1 now.2) (giver, receivers)

end ResourceModel
