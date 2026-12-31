module

public import HeatModel.Capacity
public import ResourceModel.Transfer

/-! 방열판의 삭마제. -/

@[expose] public section

namespace HeatModel

open OrbitModel AeroModel PropulsionModel ResourceModel

variable {α : Type}

attribute [local instance] wholeLiteral decimalLiteral

/-- 삭마하는 부품의 설정과 삭마제의 값. -/
structure Ablator (α : Type) where
  /-- 노출된 표면이 이보다 뜨거우면 삭마한다. -/
  threshold : α
  /-- 게임 `lossConst`(1/s). -/
  lossRate : α
  /-- 게임 `lossExp`(K). 0보다 작다. -/
  lossExponent : α
  /-- 게임 `pyrolysisLossFactor`. -/
  lossHeat : α
  /-- 삭마제 1단위의 질량(t). -/
  density : α
  /-- 삭마제의 비열(kJ/(t·K)). -/
  specificHeat : α

/-- `dt`초인 물리 프레임에 없어지는 양. -/
def Ablator.burned [ExpNum α] (a : Ablator α) (dt skin : α) (store : Store α) : α :=
  if OrderedNum.lt a.threshold skin && OrderedNum.lt 0 store.amount then
    least (a.lossRate * ExpNum.exp (a.lossExponent / skin) * store.capacity * dt) store.amount
  else 0

def Ablator.left [ExpNum α] (a : Ablator α) (dt skin : α) (store : Store α) : Store α :=
  { store with amount := store.amount - a.burned dt skin store }

/-- 삭마제가 노출된 표면에서 빼앗는 열(kW). -/
def Ablator.heatTaken [ExpNum α] (a : Ablator α) (dt skin : α) (store : Store α) : α :=
  a.burned dt skin store / dt * a.density * (a.lossHeat * a.specificHeat)

/-- 방열판의 열전도율. `openArea`와 `wholeArea`는 아래쪽 면에서 붙은 부품이 가리지 않은 넓이와 전체 넓이다. 아래가 가려지지 않으면
`bare`를 쓴다. -/
def shieldConductivity [OrderedNum α] (normal bare openArea wholeArea : α) : α :=
  if OrderedNum.lt (0.1 * wholeArea) openArea then bare else normal

end HeatModel
