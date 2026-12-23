/-
R04 추진과 질량 변화 — 요구사항 ID 이름의 정리.

이 정리들이 증명하는 것은 `PropulsionModel`에 Lean으로 쓴 게임 모델의 성질이다. 게임이 그 모델대로 움직인다는
것은 증명하지 않는다.

다른 스펙은 이 모듈을 import하지 않는다. 영역이 달라도 요구사항 ID가 같을 수 있어 이름이 겹친다. 같은 정리가
`PropulsionModel`에 요구사항 ID가 아닌 이름으로 있다.
-/
import PropulsionModel

open OrbitModel AeroModel PropulsionModel

/-- `R04-R3`: 비추력과 유량 배수가 같으면, 스로틀을 곧바로 따르고, 스로틀이 잠기지 않고, 독립 스로틀을 켜지 않은
엔진의 추력은 메인 스로틀 × 추력 제한에 비례한다. -/
theorem «R04-R3» : ∀ (e : Engine ℝ) (i : EngineInput ℝ) (s : EngineState ℝ)
    (pressure multiplier : ℝ), e.isThrottleLocked = false → e.lag = none → s.isIgnited = true →
    i.isControllable = true → i.independentThrottle = none → e.isp i.pressure = e.isp pressure →
    e.fullThrust i.pressure (e.throttleIn i s) multiplier =
      i.mainThrottle * i.limit * e.fullThrust pressure 1 multiplier :=
  thrust_follows_throttle

/-- `R04-R5`: 요구값이 그대로이면 늦게 반응하는 엔진의 스로틀은 요구값을 넘어가지 않고, 차이가 0.0001보다 큰 동안
`n`프레임 뒤에 남은 차이는 처음 차이의 (1 − 따라가는 비율 × 프레임의 길이)ⁿ배다. 차이가 0.0001 이하가 되면 다음
프레임에 요구값이 된다. -/
theorem «R04-R5» : ∀ (k : ThrottleLag ℝ) (requested dt start : ℝ) (n : ℕ),
    (∃ left, 0 ≤ left ∧ left ≤ 1 ∧
      throttleAfter k requested dt start n - requested = left * (start - requested)) ∧
    (∀ share, 0 ≤ share → share ≤ 1 →
      share = (if start < requested then k.rising * dt else k.falling * dt) →
      (∀ m < n, 1 / 10000 < |throttleAfter k requested dt start m - requested|) →
      throttleAfter k requested dt start n - requested = (1 - share) ^ n * (start - requested)) ∧
    (|throttleAfter k requested dt start n - requested| ≤ 1 / 10000 →
      throttleAfter k requested dt start (n + 1) = requested) :=
  fun k r dt start n => ⟨throttle_within k r dt start n,
    fun share h0 h1 hs hn => throttle_gap k r dt start share h0 h1 hs n hn,
    throttle_settles k r dt start n⟩

/-- `R04-R6`: 고체 부스터의 추력과 상태는 메인 스로틀과 조종할 수 있는지에 상관없고, 끄는 조작으로도 타는 동안에도
점화가 꺼지지 않는다. -/
theorem «R04-R6» : ∀ (e : Engine ℝ), e.IsSolidBooster → ∀ (i : EngineInput ℝ)
    (propellants : List (Propellant ℝ)) (s : EngineState ℝ),
    (∀ mainThrottle isControllable, e.frame { i with mainThrottle, isControllable } propellants s =
      e.frame i propellants s) ∧
    e.shutDown s = s ∧ (e.frame i propellants s).state.isIgnited = s.isIgnited :=
  solid_booster

/-- `R04-R7`: 점화했고 유량이 모자라지 않으며 태우려는 추진제가 있는 엔진은, 쓸 수 있는 양이 필요한 양 × 문턱보다
적은 추진제가 있을 때만 꺼진다. -/
theorem «R04-R7» : ∀ (e : Engine ℝ) (i : EngineInput ℝ) (propellants : List (Propellant ℝ))
    (s : EngineState ℝ), s.isIgnited = true →
    e.flameoutBar ≤ e.flowMultiplier i.airDensity i.mach → e.unitsIn i propellants s ≠ 0 →
    ((e.frame i propellants s).state.isFlamedOut = true ↔
      ∃ p ∈ propellants, p.available < e.unitsIn i propellants s * p.ratio * e.ignitionThreshold) :=
  flames_out_iff

/-- `R04-R8`: 꺼지지 않은 엔진의 추력은 추진제를 모두 받을 때의 추력 × 받은 비율이고, 꺼지면 0이다. 받은 비율은 0과
1 사이이고 추진제가 모두 넉넉하면 1이다. -/
theorem «R04-R8» : ∀ (e : Engine ℝ) (i : EngineInput ℝ) (propellants : List (Propellant ℝ))
    (s : EngineState ℝ), s.isIgnited = true →
    e.flameoutBar ≤ e.flowMultiplier i.airDensity i.mach → e.unitsIn i propellants s ≠ 0 →
    let units := e.unitsIn i propellants s
    let share := (draw e.isLimitedByLeast units propellants).share
    (e.frame i propellants s).thrust =
      (if isDeprived e.ignitionThreshold units propellants then 0
        else e.fullThrust i.pressure (e.throttleIn i s) (e.flowMultiplier i.airDensity i.mach) *
          share) ∧
    0 ≤ share ∧ share ≤ 1 ∧
    (0 < units → propellants ≠ [] → (∀ p ∈ propellants, 0 < p.ratio) →
      (∀ p ∈ propellants, units * p.ratio ≤ p.available) → share = 1) :=
  fun e i propellants s hs hm hu => ⟨thrust_by_share e i propellants s hs hm hu,
    (draw_share_bounds _ _ _).1, (draw_share_bounds _ _ _).2,
    fun h0 hn hr ha => (draw_all _ _ h0 propellants hn hr ha).1⟩

/-- `R04-R10`: 유량 배수가 하한보다 작으면 추력은 0이고, 점화한 엔진은 꺼진다. -/
theorem «R04-R10» : ∀ (e : Engine ℝ) (i : EngineInput ℝ) (propellants : List (Propellant ℝ))
    (s : EngineState ℝ), e.flowMultiplier i.airDensity i.mach < e.flameoutBar →
    (e.frame i propellants s).thrust = 0 ∧
      (s.isIgnited = true → (e.frame i propellants s).state.isFlamedOut = true) :=
  thrust_without_flow

/-- `R04-R12`: 닫혔거나, 가려졌거나, 비어야 하는 노드가 막혔거나, 대기에 산소가 없거나, 기압이 하한보다 낮은
흡기구가 모으는 양은 0이고, 든 공기는 늘지 않는다. -/
theorem «R04-R12» : ∀ (k : Intake ℝ) (resourceDensity capacity dt stored : ℝ) (i : IntakeInput ℝ),
    (i.isOpen = false ∨ i.isShielded = true ∨ i.isBlocked = true ∨
      i.hasOxygen = false ∨ i.pressure < k.leastPressure) →
    k.rate resourceDensity i = 0 ∧
      (0 ≤ stored → k.storedAfter resourceDensity capacity dt i stored ≤ stored) :=
  intake_closed

/-- `R04-R14`: 켜고 끄고 바꾸는 일이 어떤 차례로 일어나도, 두 방식 엔진에서 지금 방식이 아닌 쪽은 추력을 내지
않는다. -/
theorem «R04-R14» : ∀ (d : DualEngine ℝ), (∀ m, (d.engine m).canShutDown = true) →
    ∀ (events : List (DualEvent ℝ)) (s : DualState ℝ),
    (s.engine s.mode.other).isIgnited = false →
    ∀ (i : EngineInput ℝ) (propellants : Mode → List (Propellant ℝ)),
    d.thrust i propellants (events.foldl d.next s) (events.foldl d.next s).mode.other = 0 :=
  dual_thrust

/-- `R04-R16`: RCS 노즐의 입력이 0.05 이하이면 추력과 소모가 0이다. -/
theorem «R04-R16» : ∀ (r : Rcs ℝ) (i : RcsInput ℝ) (propellants : List (Propellant ℝ)) (input : ℝ),
    input ≤ 5 / 100 → (r.nozzleFrame i propellants input).thrust = 0 ∧
      (r.nozzleFrame i propellants input).usedMass = 0 :=
  rcs_dead_zone

/-- `R04-R17`: 엔진과 RCS가 추진제를 쓰면 기체의 질량은 쓴 추진제의 질량만큼 줄고, 추진제가 모두 비추력에 들고 넉넉한
엔진이 한 프레임에 쓴 질량은 소모량 × 프레임의 길이다. -/
theorem «R04-R17» :
    (∀ (rest : ℝ) (e : Engine ℝ) (i : EngineInput ℝ) (propellants : List (Propellant ℝ))
      (s : EngineState ℝ), vesselMass rest (e.frame i propellants s).propellants =
        vesselMass rest propellants - (e.frame i propellants s).usedMass) ∧
    (∀ (rest : ℝ) (r : Rcs ℝ) (i : RcsInput ℝ) (propellants : List (Propellant ℝ)),
      vesselMass rest (r.frame i propellants).propellants =
        vesselMass rest propellants - (r.frame i propellants).usedMass) ∧
    (∀ (e : Engine ℝ) (i : EngineInput ℝ) (propellants : List (Propellant ℝ)) (s : EngineState ℝ),
      s.isIgnited = true → e.flameoutBar ≤ e.flowMultiplier i.airDensity i.mach →
      0 < e.unitsIn i propellants s → e.ignitionThreshold ≤ 1 →
      (∀ p ∈ propellants, p.countsForIsp = true) → 0 < mixtureDensity propellants →
      (∀ p ∈ propellants, 0 < p.ratio) →
      (∀ p ∈ propellants, e.unitsIn i propellants s * p.ratio ≤ p.available) →
      (e.frame i propellants s).usedMass =
        e.flow (e.throttleIn i s) (e.flowMultiplier i.airDensity i.mach) * i.dt) :=
  ⟨engine_mass, rcs_mass, engine_used_mass⟩

/-- `R04-R18`: 추력의 방향, 비추력, 소모량이 일정하고 추력만 받으면, 연소가 더하는 속도는 추력 방향으로 비추력 ×
표준 중력 × ln(처음 질량 / 끝 질량)이다. -/
theorem «R04-R18» : ∀ (mass flow thrust isp duration : ℝ) (direction : V3 ℝ) (velocity : ℝ → V3 ℝ),
    0 ≤ duration → 0 ≤ flow → 0 < massAfter mass flow duration →
    thrust = flow * (isp * standardGravity) →
    IsBurn mass flow thrust direction duration velocity →
    velocity duration - velocity 0 =
      (isp * standardGravity * Real.log (mass / massAfter mass flow duration)) • direction :=
  velocity_gain

/-- `R04-R19`: 비추력과 소모량이 일정하면, 속도 변화 `dv`를 얻는 시간은 처음 질량 × (1 − e^(−dv / (비추력 × 표준
중력))) / 소모량 하나뿐이다. -/
theorem «R04-R19» : ∀ (thrust isp start dv : ℝ), 0 < thrust → 0 < isp → 0 < start → 0 < dv →
    burnTime thrust isp start dv =
      start * (1 - Real.exp (-(dv / (isp * standardGravity)))) / flowFor thrust isp ∧
    0 < burnTime thrust isp start dv ∧
    0 < massAfter start (flowFor thrust isp) (burnTime thrust isp start dv) ∧
    ∀ time, 0 < massAfter start (flowFor thrust isp) time →
      (deltaV isp start (massAfter start (flowFor thrust isp) time) = dv ↔
        time = burnTime thrust isp start dv) :=
  fun thrust isp start dv ht hi hs hv => ⟨burn_time_eq thrust isp start dv,
    (burn_time_positive thrust isp start dv ht hi hs hv).1,
    (burn_time_positive thrust isp start dv ht hi hs hv).2,
    fun time hm => burn_time_iff thrust isp start dv time ht hi hs hm⟩

/-- `R04-R21`: 모든 구간에서 엔진들의 비추력이 같고 추력이 나란하면, 계산기가 구간마다 구해 더한 Δv는 처음 질량과 끝
질량으로 한 번에 구한 로켓 식과 같다. -/
theorem «R04-R21» : ∀ (isp : ℝ), 0 < isp → ∀ (direction : V3 ℝ) (segments : List (Segment ℝ))
    (start : ℝ), 0 < start →
    (∀ s ∈ segments, IsParallel direction s.engines ∧ (∀ e ∈ s.engines, e.isp = isp) ∧
      0 < s.endMass) →
    (start :: segments.map (·.endMass)).IsChain (· ≥ ·) →
    stageDeltaV start segments = deltaV isp start (massAtEnd start segments) :=
  stage_deltaV

/-- `R04-R22`: 추력이 나란하고 계산기가 합친 비추력이 추력의 합 / (소모량의 합 × 표준 중력)이면, 계산기가 말하는 필요
연소 시간은 그 추력과 소모량으로 같은 속도 변화를 얻는 시간보다 길지 않다. -/
theorem «R04-R22» : ∀ (direction : V3 ℝ) (usesVacuumValues : Bool)
    (engines : List (CalculatorEngine ℝ)) (start dv time : ℝ),
    IsParallel direction engines →
    combinedIsp engines = thrustSum engines / (flowSum engines * standardGravity) →
    0 < start → 0 < dv → 0 < massAfter start (flowSum engines) time →
    deltaV (thrustSum engines / (flowSum engines * standardGravity)) start
      (massAfter start (flowSum engines) time) = dv →
    calculatorBurnTime usesVacuumValues engines start dv ≤ time :=
  calculator_time_le
