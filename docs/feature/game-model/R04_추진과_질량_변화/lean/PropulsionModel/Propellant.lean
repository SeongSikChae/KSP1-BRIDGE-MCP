module

public import PropulsionModel.Basic

/-! 엔진과 RCS가 추진제를 받는 법. -/

@[expose] public section

namespace PropulsionModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

structure Propellant (α : Type) where
  /-- 섞는 비율(부피). -/
  ratio : α
  /-- 1단위의 질량(t). -/
  density : α
  /-- 비추력에 드는 추진제(게임 `ignoreForIsp`가 아니다). 제트의 공기는 들지 않는다. -/
  countsForIsp : Bool
  /-- 이 엔진이 닿는 탱크에 든 양. -/
  stored : α
  /-- 쓰지 않고 남기는 양. -/
  reserve : α

def Propellant.available (p : Propellant α) : α := greatest 0 (p.stored - p.reserve)

/-- `need`를 요구할 때 받는 양. -/
def Propellant.received (p : Propellant α) (need : α) : α := least p.available need

def Propellant.after (p : Propellant α) (taken : α) : Propellant α :=
  { p with stored := p.stored - taken }

/-- 비율대로 섞은 추진제 1단위에 든, 비추력에 드는 추진제의 질량(t). -/
def mixtureDensity (propellants : List (Propellant α)) : α :=
  total (propellants.map fun p => if p.countsForIsp then p.density * p.ratio else 0)

/-- 질량 `mass`를 태우는 데 드는, 섞은 추진제의 단위 수. -/
def mixtureUnits (propellants : List (Propellant α)) (mass : α) : α :=
  let density := mixtureDensity propellants
  if OrderedNum.lt 0 density then mass / density else mass

/-- 추진제가 모자란다: 쓸 수 있는 양이 필요한 양의 `threshold`배보다 적은 추진제가 있다. -/
def isDeprived (threshold units : α) (propellants : List (Propellant α)) : Bool :=
  propellants.any fun p => OrderedNum.lt p.available (units * p.ratio * threshold)

/-- 한 프레임에 추진제를 받은 결과. -/
structure Draw (α : Type) where
  /-- 추력에 곱하는 비율. -/
  share : α
  /-- 탱크에서 나간 질량(t). -/
  usedMass : α
  remaining : List (Propellant α)

/-- 추진제마다 필요한 양을 모두 요구한다. 받은 비율은 추진제마다의 비율의 평균이다. -/
def drawAveraged (units : α) (propellants : List (Propellant α)) : Draw α :=
  let taken := propellants.map fun p => (p, p.received (units * p.ratio))
  { share := clampUnit (total (taken.map fun e => e.2 / (units * e.1.ratio)) /
      Num.ofNat propellants.length)
    usedMass := total (taken.map fun e => e.2 * e.1.density)
    remaining := taken.map fun e => e.1.after e.2 }

/-- 추진제를 차례로 요구하고, 받은 양 / 필요한 양이 지금 비율(`share`)보다 작고 0.999보다도 작으면 그 비율로 낮춰 다음 추진제부터 그만큼만 요구한다. -/
def drawLimitedFrom (units : α) : α → List (Propellant α) → Draw α
  | share, [] => ⟨share, 0, []⟩
  | share, p :: rest =>
    let need := units * p.ratio
    let taken := p.received (need * share)
    let portion := taken / need
    let next := if OrderedNum.lt portion share && OrderedNum.lt portion 0.999 then portion else share
    let others := drawLimitedFrom units next rest
    ⟨others.share, taken * p.density + others.usedMass, p.after taken :: others.remaining⟩

/-- 추진제를 받는다. `isLimitedByLeast`는 게임 `clampPropReceived`다. -/
def draw (isLimitedByLeast : Bool) (units : α) (propellants : List (Propellant α)) : Draw α :=
  if isLimitedByLeast then
    let drawn := drawLimitedFrom units 1 propellants
    { drawn with share := clampUnit drawn.share }
  else drawAveraged units propellants

end PropulsionModel
