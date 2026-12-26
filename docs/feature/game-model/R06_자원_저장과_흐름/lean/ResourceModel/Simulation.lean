module

public import PropulsionModel.Calculator
public import ResourceModel.Feed

/-! 게임의 Δv 계산기가 스테이지마다 추진제를 빼 보며 구간을 나누는 모의 연소. -/

@[expose] public section

namespace ResourceModel

open OrbitModel AeroModel PropulsionModel

section Burn

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral

/-- 계산기가 보는 부품. -/
structure StagedPart (α : Type) where
  part : Nat
  /-- 덮개를 벗기기 전의, 자원을 뺀 질량(t). -/
  dry : α
  /-- 이 번호의 스테이지를 켤 때 부품이 떨어진다(게임 `decoupleStage`). 끝까지 남으면 -1이다. -/
  dropsAt : Int
  /-- 덮개를 벗기면 부품에서 빠지는 질량(t, 게임 `jettisonMass`). 부품의 질량을 바꾸지 않는 덮개는 0이다. -/
  shroud : α
  /-- 이 번호의 스테이지부터 덮개가 없다(게임 `activationStage`). -/
  shedsAt : Int

/-- 모의 연소에서 엔진이 추진제 하나를 받는 길. -/
structure SimulatedFeed (α : Type) where
  supply : Supply
  /-- 1초에 요구하는 양(단위/s). -/
  rate : α
  /-- 1단위의 질량(t). -/
  density : α

structure SimulatedEngine (α : Type) where
  number : Nat
  dropsAt : Int
  /-- 이 번호의 스테이지에서 켜진다(게임 `startBurnStage`). -/
  startsAt : Int
  /-- 켜지기 전에 떨어진다(게임 `decoupleBeforeBurn`). -/
  dropsUnburnt : Bool
  /-- 뽑을 수 있는 부품. 자원의 흐름 방식은 보지 않는다. -/
  reaches : Nat → Bool
  /-- 추진제의 자원. 계산기가 양을 세지 않는 `IntakeAir`와 `ElectricCharge`도 든다. -/
  resources : List String
  /-- 계산기가 양을 세는 추진제. 엔진이 요구하는 차례다. -/
  feeds : List (SimulatedFeed α)
  /-- 추진제에 `IntakeAir`가 있다. -/
  usesAir : Bool
  /-- 추력 제한(0~1). -/
  limit : α
  /-- 진공에서 계산기가 보는 엔진. -/
  vacuum : CalculatorEngine α
  /-- 해수면에서 계산기가 보는 엔진. -/
  seaLevel : CalculatorEngine α
  /-- 지금 계산기가 보는 엔진. -/
  current : CalculatorEngine α

/-- 스테이지 `stage`에서 켜져 있고 아직 떨어지지 않는다. -/
def SimulatedEngine.isLitIn (e : SimulatedEngine α) (stage : Int) : Bool :=
  decide (stage ≤ e.startsAt) && decide (e.dropsAt < stage)

/-- 닿는 탱크가 빈 추진제가 있다. -/
def SimulatedEngine.isStarved (e : SimulatedEngine α) (tanks : List (Tank α)) : Bool :=
  e.feeds.any fun f => !OrderedNum.lt 0 (f.supply.stored tanks)

/-- 스테이지 `stage`를 켠 순간의 질량(t). 그때 떨어지는 부품과 벗겨지는 덮개는 뺀다. -/
def stageStartMass (parts : List (StagedPart α)) (tanks : List (Tank α)) (stage : Int) : α :=
  total ((parts.filter fun p => decide (p.dropsAt < stage)).map fun p =>
    partMass tanks p.part p.dry - if stage ≤ p.shedsAt then p.shroud else 0)

/-- 엔진 가운데 가장 먼저 떨어지는 것들. -/
def firstToDrop (engines : List (SimulatedEngine α)) : List (SimulatedEngine α) :=
  engines.filter fun e => engines.all fun other => decide (other.dropsAt ≤ e.dropsAt)

/-- 스테이지 `stage`에서 떨어지는 부품의 탱크 가운데 `leaving`이 닿는 것을 비운다. -/
def emptyDropped (parts : List (StagedPart α)) (leaving : List (SimulatedEngine α)) (stage : Int)
    (tanks : List (Tank α)) : List (Tank α) :=
  tanks.map fun t =>
    if (parts.any fun p => p.part == t.part && p.dropsAt == stage) &&
        leaving.any fun e => e.reaches t.part then { t with amount := 0 }
    else t

/-- 다음에 떨어질 부품과, 떨어질 엔진들이 거기서 쓰는 추진제. -/
structure DropTank (α : Type) where
  part : Nat
  /-- 떨어질 엔진들이 쓰는 자원. -/
  resources : List String
  /-- 스테이지를 시작할 때 든 `resources`의 질량(t). -/
  fuelMass : α

/-- 떨어질 엔진 `leaving`이 쓰는 자원이 든 부품 가운데 가장 먼저 떨어지는 것들. -/
def dropTanksOf (parts : List (StagedPart α)) (leaving : List (SimulatedEngine α)) (stage : Int)
    (tanks : List (Tank α)) : List (DropTank α) :=
  let feeding := parts.filter fun p => decide (p.dropsAt < stage) &&
    leaving.any fun e => e.reaches p.part &&
      tanks.any fun t => t.part == p.part && e.resources.contains t.resource
  (feeding.filter fun p => feeding.all fun other => decide (other.dropsAt ≤ p.dropsAt)).map
    fun p =>
      let resources := (leaving.filter fun e => e.reaches p.part).flatMap (·.resources)
      ⟨p.part, resources, total ((tanks.filter fun t =>
        t.part == p.part && resources.contains t.resource).map fun t => t.amount * t.density)⟩

/-- 게임은 부품에 든 마지막 자원만 보고 비었다고 한다. -/
def DropTank.isEmpty (d : DropTank α) (tanks : List (Tank α)) : Bool :=
  match (tanks.filter fun t => t.part == d.part).getLast? with
  | some t => d.resources.contains t.resource && !OrderedNum.lt 0 t.amount
  | none => false

/-- `limit`초 안에서 엔진이 저 혼자 쓸 때 추진제가 떨어지는 시간. 남으면 `limit`이다. -/
def SimulatedEngine.timeWithin (e : SimulatedEngine α) (tanks : List (Tank α)) (limit : α) : α :=
  e.feeds.foldr (fun f best =>
    if OrderedNum.lt 0 f.rate then least best (f.supply.stored tanks / f.rate) else best) limit

/-- 저 혼자 써도 `step`초 안에 떨어지는 추진제가 있다. -/
def SimulatedEngine.isLastIn (e : SimulatedEngine α) (tanks : List (Tank α)) (step : α) : Bool :=
  e.feeds.any fun f => !OrderedNum.lt (f.rate * step) (f.supply.stored tanks)

/-- 한 간격 동안 태운 결과. -/
structure BurnOutcome (α : Type) where
  /-- 태운 추진제의 질량(t). -/
  usedMass : α
  /-- 요구한 만큼 받지 못한 엔진의 번호. -/
  short : List Nat
  tanks : List (Tank α)

/-- 엔진 `number`가 추진제를 차례로 `dt`초만큼 받는다. 모자란 추진제가 있으면 그 뒤의 것은 받지 않는다. -/
def drawForTime (number : Nat) (dt : α) : List (SimulatedFeed α) → List (Tank α) → BurnOutcome α
  | [], tanks => ⟨0, [], tanks⟩
  | f :: rest, tanks =>
    let demand := f.rate * dt
    let got := f.supply.received demand tanks
    let left := f.supply.draw demand tanks
    if OrderedNum.lt (f.supply.stored tanks) demand then ⟨got * f.density, [number], left⟩
    else
      let others := drawForTime number dt rest left
      ⟨got * f.density + others.usedMass, others.short, others.tanks⟩

/-- 엔진들이 `dt`초 동안 태운다. 목록의 뒤에 있는 엔진부터 받는다. -/
def burnFromLast (dt : α) : List (SimulatedEngine α) → List (Tank α) → BurnOutcome α
  | [], tanks => ⟨0, [], tanks⟩
  | e :: rest, tanks =>
    let later := burnFromLast dt rest tanks
    let own := drawForTime e.number dt e.feeds later.tanks
    ⟨later.usedMass + own.usedMass, own.short ++ later.short, own.tanks⟩

/-- 같은 엔진들이 탄 동안. -/
structure SimulatedSegment (α : Type) where
  engines : List (SimulatedEngine α)
  endMass : α

/-- 스테이지 하나의 모의 연소가 나아가는 상태. -/
structure Burning (α : Type) where
  /-- 아직 타는 엔진. -/
  engines : List (SimulatedEngine α)
  /-- 다음에 떨어질 탱크 가운데 아직 비지 않은 것. -/
  dropTanks : List (DropTank α)
  /-- 비어서 `dropTanks`에서 빠진 것의 `fuelMass`의 합. -/
  emptiedMass : α
  tanks : List (Tank α)
  mass : α
  /-- 스테이지를 켠 뒤 지난 시간(s). -/
  time : α
  /-- 시간 간격(s). -/
  step : α
  /-- 다 탄 것으로 정한 엔진의 번호. -/
  spent : List Nat
  segments : List (SimulatedSegment α)

/-- 다음에 떨어질 탱크에 닿는 엔진들의 소모량(t/s)을 게임이 어림한 것. `current`의 추력에 이미 든 추력 제한을 한 번 더
곱한다. -/
def Burning.dropFlow (s : Burning α) : α :=
  total ((s.engines.filter fun e => s.dropTanks.any fun d => e.reaches d.part).map fun e =>
    flowFor e.current.thrust e.current.isp * e.limit)

/-- 이번에 나아가는 시간(s). -/
def Burning.advance (s : Burning α) : α :=
  let byFuel := s.engines.foldr (fun e best => e.timeWithin s.tanks best) s.step
  if s.dropTanks.isEmpty || !OrderedNum.lt 0 s.dropFlow then byFuel
  else least byFuel
    ((s.emptiedMass + total (s.dropTanks.map (·.fuelMass))) / s.dropFlow - s.time)

/-- 지난 시간이 이보다 길고 간격이 큰 간격보다 작으면 큰 간격으로 바꾼다(s). -/
def longBurn : α := 1000

/-- 지난 시간이 이만큼 되면 모의를 그만둔다(s). -/
def longestBurn : α := 100000

/-- 이번에 태운 결과. -/
def Burning.burn (s : Burning α) : BurnOutcome α :=
  if OrderedNum.lt 0 s.advance then burnFromLast s.advance s.engines s.tanks else ⟨0, [], s.tanks⟩

/-- 이번에 다 탄 것으로 정하는 엔진의 번호. `leaving`은 다음에 떨어질 엔진의 번호다. -/
def Burning.ended (s : Burning α) (leaving : List Nat) : List Nat :=
  if OrderedNum.lt 0 s.advance then
    ((s.engines.filter fun e => e.isLastIn s.tanks s.step).map (·.number)) ++ s.burn.short
  else leaving

/-- 이번이 지나도 비지 않은, 다음에 떨어질 탱크. -/
def Burning.keptDrops (s : Burning α) : List (DropTank α) :=
  s.dropTanks.filter fun d => !d.isEmpty s.burn.tanks

/-- 다음에 떨어질 탱크가 이번에 모두 비었다. -/
def Burning.hasDropped (s : Burning α) : Bool := !s.dropTanks.isEmpty && s.keptDrops.isEmpty

/-- 한 번 나아간다. `leaving`은 다음에 떨어질 엔진의 번호, `bigStep`은 큰 간격(s)이다. -/
def Burning.next (bigStep : α) (leaving : List Nat) (s : Burning α) : Burning α :=
  let spent := s.ended leaving ++ s.spent
  let mass := s.mass - s.burn.usedMass
  let time := s.time + s.advance
  { engines := if s.hasDropped || leaving.all spent.contains then []
      else s.engines.filter fun e => !spent.contains e.number
    dropTanks := s.keptDrops
    emptiedMass := s.emptiedMass +
      total ((s.dropTanks.filter fun d => d.isEmpty s.burn.tanks).map (·.fuelMass))
    tanks := s.burn.tanks
    mass := mass
    time := time
    step := if OrderedNum.lt longBurn time && OrderedNum.lt s.step bigStep then bigStep else s.step
    spent := spent
    segments :=
      if !(s.ended leaving).isEmpty || OrderedNum.lt s.advance s.step || s.hasDropped then
        s.segments ++ [⟨s.engines, mass⟩]
      else s.segments }

/-- 많아야 `rounds`번 더 나아간다. -/
def Burning.run (bigStep : α) (leaving : List Nat) : Nat → Burning α → Burning α
  | 0, s => s
  | rounds + 1, s =>
    if s.engines.isEmpty || !OrderedNum.lt s.time longestBurn then s
    else (s.next bigStep leaving).run bigStep leaving rounds

structure SimulationSetting (α : Type) where
  /-- 보통의 간격(s, 게임 `DELTAV_CALCULATIONS_TIMESTEP`). -/
  step : α
  /-- 큰 간격(s, 게임 `DELTAV_CALCULATIONS_BIGTIMESTEP`). -/
  bigStep : α
  /-- 되풀이하는 횟수의 상한. 게임에는 없다. -/
  rounds : Nat

/-- 게임의 기본 간격. -/
def stockSetting (rounds : Nat) : SimulationSetting α := ⟨5, 100, rounds⟩

structure SimulatedCraft (α : Type) where
  /-- 발사 고정대를 뺀 부품. -/
  parts : List (StagedPart α)
  /-- 스테이지마다의, 계산기가 세는 엔진. 세지 않는 엔진(게임 `nonThrustMotor`가 참이고 `includeinDVCalcs`가 거짓)은
  `parts`와 탱크에만 넣는다. 닿는 부품은 조립 화면에서 떨어지는 번호가 그 스테이지의 번호 이하인 부품의 연결로 본다. 차례는
  어느 스테이지에서나 같다. -/
  enginesIn : Int → List (SimulatedEngine α)
  /-- 발사 고정대 말고는 그 스테이지에서 켜지는 부품도, 앞에서 켜져 아직 붙어 있는, 계산기가 세는 엔진도 없다. -/
  startsNothingIn : Int → Bool

/-- 스테이지 `stage`에서 타는 엔진. `spent`는 앞 스테이지에서 다 탄 엔진의 번호다. -/
def SimulatedCraft.burning (c : SimulatedCraft α) (stage : Int) (spent : List Nat)
    (tanks : List (Tank α)) : List (SimulatedEngine α) :=
  (c.enginesIn stage).filter fun e =>
    e.isLitIn stage && !spent.contains e.number && !e.isStarved tanks && !e.dropsUnburnt

/-- 모의 연소를 시작할 때의 상태. -/
def SimulatedCraft.ignite (c : SimulatedCraft α) (setting : SimulationSetting α) (stage : Int)
    (spent : List Nat) (tanks : List (Tank α)) : Burning α :=
  let engines := c.burning stage spent tanks
  let leaving := firstToDrop engines
  let left := emptyDropped c.parts leaving stage tanks
  { engines := engines
    dropTanks := dropTanksOf c.parts leaving stage left
    emptiedMass := 0
    tanks := left
    mass := stageStartMass c.parts tanks stage
    time := 0
    step := if engines.any (·.usesAir) then setting.bigStep else setting.step
    spent := spent
    segments := [] }

structure SimulatedStage (α : Type) where
  startMass : α
  endMass : α
  /-- 연소 시간(s). -/
  time : α
  segments : List (SimulatedSegment α)
  /-- 모의를 시작할 때의 탱크. 떨어지는 부품에서 비운 뒤다. -/
  loaded : List (Tank α)
  /-- 다음 스테이지로 넘기는 탱크. -/
  tanks : List (Tank α)
  /-- 다음 스테이지에서 빠지는 엔진의 번호. -/
  spent : List Nat
  /-- 모의가 멈췄을 때 아직 타던 엔진. -/
  unfinished : List (SimulatedEngine α)

/-- 스테이지 `stage`의 모의 연소. -/
def SimulatedCraft.simulate (c : SimulatedCraft α) (setting : SimulationSetting α) (stage : Int)
    (spent : List Nat) (tanks : List (Tank α)) : SimulatedStage α :=
  let start := stageStartMass c.parts tanks stage
  if c.startsNothingIn stage || !((c.enginesIn stage).any (·.isLitIn stage)) then
    ⟨start, start, 0, [], tanks, tanks, spent, []⟩
  else
    let first := c.ignite setting stage spent tanks
    let leaving := (firstToDrop first.engines).map (·.number)
    let last := (first.next setting.bigStep leaving).run setting.bigStep leaving setting.rounds
    ⟨start, last.mass, last.time, last.segments, first.tanks, last.tanks,
      last.spent.filter fun number => !leaving.contains number, last.engines⟩

/-- 스테이지들을 차례로 모의한 결과. 게임은 번호가 큰 스테이지부터 넣는다. -/
def SimulatedCraft.simulateAll (c : SimulatedCraft α) (setting : SimulationSetting α) :
    List Int → List Nat → List (Tank α) → List (Int × SimulatedStage α)
  | [], _, _ => []
  | stage :: rest, spent, tanks =>
    let result := c.simulate setting stage spent tanks
    (stage, result) :: c.simulateAll setting rest result.spent result.tanks

end Burn

variable {α : Type} [ExpNum α]

/-- 계산기가 보이는 스테이지의 Δv(m/s). `view`는 진공, 해수면, 지금 가운데 어느 값으로 볼지다. -/
def SimulatedStage.deltaV (s : SimulatedStage α)
    (view : SimulatedEngine α → CalculatorEngine α) : α :=
  stageDeltaV s.startMass (s.segments.map fun g => ⟨g.engines.map view, g.endMass⟩)

end ResourceModel
