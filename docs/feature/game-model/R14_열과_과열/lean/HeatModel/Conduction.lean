module

public import HeatModel.Capacity

/-! 부품 안과 두 부품 사이의 전도. 열은 kW다. -/

@[expose] public section

namespace HeatModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 온도가 `start`에서 `change`만큼 바뀔 때, `mean`을 지나쳐 가지 않는 비율. -/
def keptShare (start change mean : α) : α :=
  let beyond := start + change - mean
  if (OrderedNum.lt 0 change && OrderedNum.lt 0 beyond) ||
      (OrderedNum.lt change 0 && OrderedNum.lt beyond 0) then (change - beyond) / change
  else 1

/-- 열용량이 `ca`, `cb`이고 온도가 `a`, `b`인 두 곳에서 `a`인 쪽이 `b`인 쪽으로 보내는 열. `rate`는 온도 차이 1 K마다의 열이다.
1초 동안 흘러도 어느 쪽도 둘의 평균 온도를 지나치지 않게 줄인다. -/
def settledFlow (ca cb rate a b : α) : α :=
  let mean := (a * ca + b * cb) / (ca + cb)
  let flow := rate * (a - b)
  flow * greatest 0 (least (keptShare a (-flow / ca) mean) (keptShare b (flow / cb) mean))

/-! ## 부품 안 -/

/-- 부품 안의 전도. 이름의 앞쪽에서 뒤쪽으로 흐르는 열이다. -/
structure InnerFlows (α : Type) where
  skinToInner : α
  shadedToInner : α
  skinToShaded : α

/-- 온도 차이가 0.001 K 이하이면 흐르지 않는 전도. -/
def innerFlow (ca cb rate a b : α) : α :=
  if OrderedNum.lt 0.001 (a - b) || OrderedNum.lt (a - b) (-0.001) then settledFlow ca cb rate a b
  else 0

/-- `share`는 표면에서 노출된 비율이고, 노출되지 않은 부품은 1이다. -/
def HeatPart.innerFlows (p : HeatPart α) (c : Capacities α) (area share : α)
    (t : Temperatures α) : InnerFlows α :=
  let base := 120 * 10 * p.conductivity * 0.5
  let inward := area * base * 0.005 * p.skinInnerFactor
  let rest := 1 - share
  let isDivided := OrderedNum.lt share 1
  { skinToInner := innerFlow (c.skin * share) c.inner (inward * share) t.skin t.inner
    shadedToInner := if isDivided then
      innerFlow (c.skin * rest) c.inner (inward * rest) t.shaded t.inner else 0
    skinToShaded := if isDivided then
      innerFlow (c.skin * share) (c.skin * rest)
        (base * (p.skinSkinFactor * 0.003 * least share rest * 2 * Num.sqrt area)) t.skin t.shaded
      else 0 }

/-! ## 두 부품 사이 -/

/-- 전도로 이어진 부품 하나. -/
structure Linked (α : Type) where
  part : HeatPart α
  capacities : Capacities α
  /-- 표면에서 노출된 비율. 노출되지 않은 부품은 1이다. -/
  share : α
  /-- 화물칸 따위에 들어 기류에서 가려졌다. -/
  isShielded : Bool

/-- 표면 전체의 평균 온도. -/
def Linked.skinTemperature (l : Linked α) (t : Temperatures α) : α :=
  if OrderedNum.lt l.share 1 then l.share * t.skin + (1 - l.share) * t.shaded else t.skin

/-- 이어진 곳의 넓이. `nodeArea`는 뜨거운 부품의 노드에 적힌 접촉 넓이이고, 뜨거운 부품에 찬 부품과 이어진 노드가 없으면 찬
부품의 것이다. 둘 다 없으면 0이다. -/
def linkArea (nodeArea : α) : α := greatest nodeArea 0.01

/-- `a`의 내부에서 `b`의 내부로 흐르는 열. -/
def innerLink (a b : Linked α) (nodeArea : α) (ta tb : Temperatures α) : α :=
  let shielding := if a.isShielded == b.isShielded then 1 else 0.01
  settledFlow a.capacities.inner b.capacities.inner
    (linkArea nodeArea * (120 * 10 * a.part.conductivity * b.part.conductivity * shielding))
    ta.inner tb.inner

/-- `a`의 표면에서 `b`의 표면으로 흐르는 열. 찬 쪽의 노출된 표면이 뜨거운 쪽의 어느 표면보다도 차갑지 않으면 흐르지 않는다. -/
def skinLink (a b : Linked α) (nodeArea : α) (ta tb : Temperatures α) : α :=
  let ma := a.skinTemperature ta
  let mb := b.skinTemperature tb
  let isOpen := if OrderedNum.lt mb ma then OrderedNum.lt tb.skin (greatest ta.skin ta.shaded)
    else OrderedNum.lt ta.skin (greatest tb.skin tb.shaded)
  if a.isShielded == b.isShielded && isOpen then
    settledFlow a.capacities.skin b.capacities.skin
      (120 * 10 * a.part.conductivity * 0.5 * b.part.conductivity * a.part.skinSkinFactor *
        b.part.skinSkinFactor * 0.003 * Num.sqrt (linkArea nodeArea) * 200) ma mb
  else 0

end HeatModel
