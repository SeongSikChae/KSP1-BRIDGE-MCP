module

public import HeatModel.Radiation
public import HeatModel.Conduction
public import PropulsionModel.Basic

/-! 물리 프레임마다 부품의 온도를 바꾸는 계산. 시간 가속의 배율에 따라 셋으로 나뉜다. -/

@[expose] public section

namespace HeatModel

open OrbitModel AeroModel DescentModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-! ## 한 갱신 동안 그대로인 값 -/

/-- 엔진, 삭마제, 라디에이터처럼 부품의 모듈이 내는 열. 앞 갱신 뒤로 쌓인 것의 평균이다. -/
structure Sources (α : Type) where
  inner : α
  /-- 표면 전체에 고르게 가는 열. -/
  skin : α
  exposed : α

/-- 다른 부품에서 전도로 들어오는 열. -/
structure Inflow (α : Type) where
  inner : α
  skin : α

structure Exchange (α : Type) where
  part : HeatPart α
  capacities : Capacities α
  /-- 복사하는 넓이. -/
  area : α
  /-- 표면에서 노출된 비율. 노출되지 않은 부품은 `none`이다. -/
  share : Option α
  isShielded : Bool
  convection : Convection α
  background : SkinHeat α
  absorbed : SkinHeat α
  sources : Sources α

/-- 노출되지 않은 부품은 표면 전체를 노출된 표면의 칸에 둔다. -/
def Exchange.skinShare (e : Exchange α) : α := e.share.getD 1

/-- 이 부품이 다른 부품과 전도로 이어질 때 쓰는 값. -/
def Exchange.linked (e : Exchange α) : Linked α :=
  ⟨e.part, e.capacities, e.skinShare, e.isShielded⟩

/-- 온도 `t`인 부품에 든 열(kJ). -/
def Exchange.storedHeat (e : Exchange α) (t : Temperatures α) : α :=
  e.capacities.inner * t.inner + e.capacities.skin * e.skinShare * t.skin +
    e.capacities.skin * (1 - e.skinShare) * t.shaded

def Exchange.convectionHeat (e : Exchange α) (t : Temperatures α) : α :=
  if e.share.isSome then e.convection.heat t.skin else 0

/-! ## 노출된 비율이 바뀔 때 -/

/-- 노출된 비율이 `before`에서 `after`로 바뀐 뒤의 온도. -/
def Temperatures.divide (t : Temperatures α) (before after : Option α) : Temperatures α :=
  match before, after with
  | none, none => t
  | none, some _ => { t with shaded := t.skin }
  | some f, none => { t with skin := f * t.skin + (1 - f) * t.shaded, shaded := 0 }
  | some f, some g =>
    if !OrderedNum.lt g 1 then { t with shaded := t.skin }
    else if OrderedNum.lt 0 f && OrderedNum.lt f 1 then
      let moved := (g - f) * (if OrderedNum.lt f g then t.shaded else t.skin)
      { t with skin := (t.skin * f + moved) / g, shaded := (t.shaded * (1 - f) - moved) / (1 - g) }
    else t

/-! ## 한 패스 -/

/-- 두 표면의 복사. `carried`는 이 갱신에서 받은 태양·천체 열에서 앞 패스들이 내보낸 열을 뺀 것이다. -/
def Exchange.radiation (e : Exchange α) (t : Temperatures α) (carried : SkinHeat α) : SkinHeat α :=
  if e.isShielded then ⟨0, 0⟩
  else
    ⟨carried.exposed - e.part.emission (e.area * e.skinShare) t.skin e.background.exposed,
      carried.shaded - e.part.emission (e.area * (1 - e.skinShare)) t.shaded e.background.shaded⟩

/-- 전도와 대류에 곱하는 수. -/
def convergence : α := 0.63

/-- `dt`초인 패스 하나의 온도와, 다음 패스에 넘기는 복사. 4 K 하한을 걸기 전이다. -/
def Exchange.pass (e : Exchange α) (inflow : Inflow α) (dt : α) (t : Temperatures α)
    (carried : SkinHeat α) : Temperatures α × SkinHeat α :=
  let share := e.skinShare
  let rest := 1 - share
  let isDivided := OrderedNum.lt share 1
  let flows := e.part.innerFlows e.capacities e.area share t
  let radiated := e.radiation t carried
  let evenly := e.sources.skin * dt / e.capacities.skin
  ({ inner := t.inner + (e.sources.inner + (inflow.inner + flows.skinToInner +
        flows.shadedToInner) * convergence) * dt / e.capacities.inner
     skin := t.skin + evenly + (e.sources.exposed + (inflow.skin * share - flows.skinToShaded -
        flows.skinToInner + e.convectionHeat t) * convergence + radiated.exposed) * dt /
          (e.capacities.skin * share)
     shaded := if isDivided then
        t.shaded + evenly + ((inflow.skin * rest + flows.skinToShaded - flows.shadedToInner) *
          convergence + radiated.shaded) * dt / (e.capacities.skin * rest)
      else t.shaded },
    radiated)

/-- 우주 배경보다 차가워지지 않게 한 온도. -/
def Temperatures.floored (t : Temperatures α) : Temperatures α :=
  ⟨greatest spaceTemperature t.inner, greatest spaceTemperature t.skin,
    greatest spaceTemperature t.shaded⟩

def Temperatures.middle (a b : Temperatures α) : Temperatures α :=
  ⟨(a.inner + b.inner) * 0.5, (a.skin + b.skin) * 0.5, (a.shaded + b.shaded) * 0.5⟩

/-- 두 패스를 이어 한 뒤 처음 온도와 평균한 것. -/
def Exchange.passPair (e : Exchange α) (inflows : Inflow α × Inflow α) (dt : α)
    (now : Temperatures α × SkinHeat α) : Temperatures α × SkinHeat α :=
  let first := e.pass inflows.1 dt now.1 now.2
  let second := e.pass inflows.2 dt first.1.floored first.2
  ((now.1.middle second.1).floored, second.2)

/-! ## 배율에 따라 고르는 계산 -/

inductive Calculation
  /-- 한 패스. -/
  | single
  /-- 두 패스씩 `count`번. -/
  | paired (count : Nat)
  /-- 기체 전체를 한 덩어리로 보아 온도를 바로 구한다. -/
  | steady
  deriving DecidableEq, Repr

/-- 10까지의 반올림. 꼭 가운데이면 짝수로 간다. -/
def roundedToTen (x : α) : Nat :=
  ((List.range 10).filter fun k =>
    let half := Num.ofNat k + 0.5
    OrderedNum.lt half x || (isSame half x && k % 2 == 1)).length

/-- 길이가 `dt`(s)인 갱신을 나누는 수. -/
def pairCount (dt : α) : Nat :=
  if OrderedNum.lt 0.07 dt then max 1 (roundedToTen (Num.pow (dt * 50 / 100) 0.75 * 10)) else 1

/-- `sinceLast`는 이 기체를 마지막으로 갱신한 뒤 지난 게임 시간(s)이다. -/
def calculation (warp sinceLast dt : α) : Calculation :=
  if OrderedNum.lt 100 warp || OrderedNum.lt (100 * 0.04) sinceLast then .steady
  else if OrderedNum.lt 1 warp then .paired (pairCount dt)
  else .single

/-- 배율 1에서 길이가 `dt`인 갱신 하나 뒤의 온도. `before`는 앞 갱신의 노출된 비율이다. -/
def Exchange.after (e : Exchange α) (before : Option α) (inflow : Inflow α) (dt : α)
    (t : Temperatures α) : Temperatures α :=
  (e.pass inflow dt (t.divide before e.share) e.absorbed).1.floored

/-- 배율이 1보다 크고 해석 계산이 아닐 때 길이가 `dt`인 갱신 하나 뒤의 온도. `inflows`는 몇 번째 쌍인지에서 그 두 패스에
다른 부품이 보내는 열을 낸다. -/
def Exchange.afterWarped (e : Exchange α) (before : Option α) (inflows : Nat → Inflow α × Inflow α)
    (dt : α) (t : Temperatures α) : Temperatures α :=
  let count := pairCount dt
  ((List.range count).foldl (fun now k => e.passPair (inflows k) (dt / Num.ofNat count) now)
    (t.divide before e.share, e.absorbed)).1

/-! ## 해석 계산 -/

/-- 해석 계산에 드는 부품. -/
structure SteadyPart (α : Type) where
  part : HeatPart α
  capacities : Capacities α
  /-- 복사하는 넓이. -/
  area : α
  /-- 태양과 천체에서 보이는 넓이. 가린 부품의 몫은 뺀 것이다. -/
  sunArea : α
  bodyArea : α
  isShielded : Bool
  sources : Sources α

/-- 둘레가 기체 전체에 주는 값. 열의 세기는 W/m²다. -/
structure Surroundings (α : Type) where
  density : α
  temperature : α
  /-- 대류 계수(W/(m²·K)). -/
  convectiveCoefficient : α
  /-- 노출되지 않은 표면이 보는 배경의 온도. -/
  background : α
  spaceShare : α
  /-- 태양이 가려지면 0이다. -/
  sunFlux : α
  /-- 공기에 막히기 전의 것. -/
  bodyFlux : α

/-- 기체 전체가 받는 열과 내보내는 열이 같아지는 온도. -/
def steadyTemperature (parts : List (SteadyPart α)) (s : Surroundings α) : α :=
  let sum (f : SteadyPart α → α) := PropulsionModel.total (parts.map f)
  let ofOpen := fun (f : SteadyPart α → α) =>
    PropulsionModel.total ((parts.filter fun p => !p.isShielded).map f)
  let orLittle (x : α) := if OrderedNum.lt 0 x then x else 0.01
  let emitting := orLittle (ofOpen fun p => p.area * p.part.emissivity)
  let absorbing := orLittle (ofOpen fun p => p.area * p.part.absorptivity)
  let area := greatest (ofOpen fun p => p.area) emitting
  let made := sum fun p => p.sources.inner + p.sources.skin + p.sources.exposed
  let received := ofOpen (fun p => p.sunArea * p.part.absorptivity) * s.sunFlux +
    ofOpen (fun p => p.bodyArea * p.part.absorptivity) * blend 0 s.bodyFlux s.spaceShare
  let balance := (received + made * 1000) / (stefanBoltzmann * emitting) +
    fourthPower s.background * (absorbing / area)
  let inVacuum := if OrderedNum.lt (fourthPower spaceTemperature) balance then
    Num.sqrt (Num.sqrt balance) else spaceTemperature
  let perCapacity := area / sum fun p => p.capacities.inner + p.capacities.skin
  if OrderedNum.lt 0 s.density then
    blend s.temperature inVacuum (1 / ((0.01 + perCapacity) * 20 * s.convectiveCoefficient))
  else inVacuum

/-- 길이가 `dt`인 갱신 하나에 해석 계산을 쓴 뒤의 온도. `sinceLast`는 `calculation`의 것이고, `innerFactor`와 `skinFactor`는 부품의
`analyticInternalInsulationFactor`와 `analyticSkinInsulationFactor`다. -/
def Temperatures.approach (t : Temperatures α) (steady dt sinceLast innerFactor skinFactor : α) :
    Temperatures α :=
  let elapsed := if OrderedNum.lt (dt * 1.1) sinceLast then sinceLast else dt
  { t with
    inner := blend t.inner steady (0.001 * elapsed * innerFactor)
    skin := blend t.skin steady (0.003 * elapsed * skinFactor) }

end HeatModel
