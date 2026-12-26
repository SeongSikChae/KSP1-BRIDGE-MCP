/-
R06 자원 저장과 흐름 — 요구사항 ID 이름의 정리.

이 정리들이 증명하는 것은 `ResourceModel`에 Lean으로 쓴 게임 모델의 성질이다. 게임이 그 모델대로 움직인다는
것은 증명하지 않는다.

다른 스펙은 이 모듈을 import하지 않는다. 영역이 달라도 요구사항 ID가 같을 수 있어 이름이 겹친다. 같은 정리가
`ResourceModel`에 요구사항 ID가 아닌 이름으로 있다.
-/
import ResourceModel

open OrbitModel AeroModel PropulsionModel ResourceModel

/-- `R06-R2`: 받은 양은 요구와 쓸 수 있는 탱크에 든 양 가운데 작은 쪽이고, 그 탱크들에서 줄어든 양의 합과 같다. 탱크의
양은 늘거나 0보다 작아지지 않고, 쓸 수 없는 탱크는 그대로다. -/
theorem «R06-R2» : ∀ (s : Supply) (request : ℝ) (tanks : List (Tank ℝ)), 0 ≤ request →
    IsStocked tanks →
    s.received request tanks = min request (s.stored tanks) ∧
    s.received request tanks = s.stored tanks - s.stored (s.draw request tanks) ∧
    (∀ t ∈ tanks, 0 ≤ (s.drawTank request tanks t).amount ∧
      (s.drawTank request tanks t).amount ≤ t.amount) ∧
    ∀ t, s.uses t = false → s.drawTank request tanks t = t :=
  fun s q tanks hq h => ⟨received_least s q hq tanks h, received_eq s q tanks,
    draw_between s q hq tanks h, draw_unused s q tanks⟩

/-- `R06-R3`: 우선순위대로 쓸 때, 쓸 수 있는 탱크 가운데 우선순위가 더 큰 것에 남은 것이 있으면 작은 탱크는 줄지
않는다. -/
theorem «R06-R3» : ∀ (s : Supply) (request : ℝ) (tanks : List (Tank ℝ)) (first later : Tank ℝ),
    s.isByPriority = true → first ∈ tanks → s.uses first = true → later.priority < first.priority →
    0 < (s.drawTank request tanks first).amount → s.drawTank request tanks later = later :=
  fun s q tanks first later hp hm hu hr left => draw_order s q tanks first later hm hu
    (by simpa [Supply.rank, hp] using hr) left

/-- `R06-R4`: 쓸 수 있는 탱크 가운데 우선순위가 같은 것들과, 우선순위를 보지 않을 때의 쓸 수 있는 탱크 모두는 한 번의
요구에서 같은 비율로 줄고 함께 빈다. -/
theorem «R06-R4» : ∀ (s : Supply) (request : ℝ) (tanks : List (Tank ℝ)) (priority : Int),
    0 ≤ request →
    (∃ share, 0 ≤ share ∧ share ≤ 1 ∧ ∀ t, s.uses t = true →
      (s.isByPriority = true → t.priority = priority) →
      (s.drawTank request tanks t).amount = t.amount * share) ∧
    ∀ t u, s.uses t = true → s.uses u = true → (s.isByPriority = true → t.priority = u.priority) →
      0 < t.amount → 0 < u.amount →
      ((s.drawTank request tanks t).amount = 0 ↔ (s.drawTank request tanks u).amount = 0) := by
  intro s q tanks p hq
  constructor
  · obtain ⟨share, h0, h1, h⟩ := draw_same_share s q hq tanks (if s.isByPriority then p else 0)
    refine ⟨share, h0, h1, fun t ht hp => h t ht ?_⟩
    unfold Supply.rank
    split_ifs with hs
    exacts [hp hs, rfl]
  · intro t u ht hu hp t0 u0
    refine draw_together s q hq tanks t u ht hu ?_ t0 u0
    unfold Supply.rank
    split_ifs with hs
    exacts [hp hs, rfl]

/-- `R06-R6`: 통과를 끈 부품에서 더 나아가는 첫걸음은 그 부품에서 끝나는 연료관이나 비행 중의 도킹으로 이어진 부품뿐이다. -/
theorem «R06-R6» : ∀ (w : Plumbing) (part other : Nat), w.crossfeeds part = false →
    other ∈ w.reachable part → other = part ∨ ∃ next, other ∈ w.reachable next ∧
      ((∃ l ∈ w.lines, l.finish = part ∧ l.start = next) ∨
        (part, next) ∈ w.docks ∨ (next, part) ∈ w.docks) :=
  closed_part_reach

/-- `R06-R7`: 시작한 쪽에서 끝난 쪽을 바로 뽑을 수 있는 연결이 없으면, 연료관이 끝난 부품은 시작한 부품과 거기서 뽑을 수
있는 부품을 모두 뽑을 수 있고, 시작한 쪽의 부품은 끝난 쪽의 부품을 하나도 뽑을 수 없다. -/
theorem «R06-R7» : ∀ (w : Plumbing) (isFinishSide : Nat → Bool) (line : FuelLine), line ∈ w.lines →
    isFinishSide line.start = false → isFinishSide line.finish = true →
    (∀ e ∈ w.edges, isFinishSide e.1 = false → isFinishSide e.2 = false) →
    line.start ∈ w.reachable line.finish ∧
    (∀ part ∈ w.reachable line.start, part ∈ w.reachable line.finish) ∧
    ∀ part other, isFinishSide part = false → isFinishSide other = true →
      other ∉ w.reachable part :=
  fun w side line hl _ _ blocked =>
    have h := line_one_way w side line hl blocked
    ⟨h.1 _ ((mem_reachable w _ _).2 .refl), h⟩

/-- `R06-R10`: 쓰는 탱크와 우선순위를 보는지가 같은 두 요구를 이어서 하면, 남는 탱크와 받은 양은 합친 요구 하나와 같다.
요구가 몇 개라도 남는 탱크는 그렇다. -/
theorem «R06-R10» : ∀ (s : Supply) (tanks : List (Tank ℝ)),
    (∀ (s' : Supply) (first second : ℝ), s.Matches s' tanks → 0 ≤ first → 0 ≤ second →
      s'.draw second (s.draw first tanks) = s.draw (first + second) tanks ∧
      s.received first tanks + s'.received second (s.draw first tanks) =
        s.received (first + second) tanks) ∧
    (IsStocked tanks → ∀ requests : List (Supply × ℝ),
      (∀ e ∈ requests, s.Matches e.1 tanks ∧ 0 ≤ e.2) →
      drawInTurn requests tanks = s.draw (requests.map (·.2)).sum tanks) :=
  fun s tanks => ⟨fun s' a b m ha hb => draw_twice_matches s s' a b ha hb tanks m,
    fun h requests hr => draw_in_turn s requests tanks (fun e he => (hr e he).2)
      (fun e he => (hr e he).1) h⟩

/-- `R06-R11`: 길이가 `times`인 프레임마다 `rate` × 길이를 요구하면, 쓸 수 있는 탱크 가운데 `least` 이상인 묶음의 것은 지난
시간이 거기 든 양 / `rate`에 이르렀을 때, 그리고 그때부터만 모두 비어 있다. -/
theorem «R06-R11» : ∀ (s : Supply) (rate : ℝ) (times : List ℝ) (tanks : List (Tank ℝ)) (least : Int),
    0 < rate → (∀ dt ∈ times, 0 ≤ dt) → IsStocked tanks →
    ((∀ t ∈ s.drawEach (times.map (rate * ·)) tanks, s.uses t = true → least ≤ s.rank t →
      t.amount = 0) ↔ s.heldFrom tanks least / rate ≤ times.sum) :=
  fun s rate times tanks least hr ht h => empties_at s rate hr times ht tanks h least

/-- `R06-R13`: 엔진이 한 프레임 동안 쓴 뒤 추진제마다 닿는 탱크에 남은 양은 추진 모델의 엔진이 낸 남은 양이다. -/
theorem «R06-R13» : ∀ (u : FedEngine ℝ) (tanks : List (Tank ℝ)), u.IsSound → IsStocked tanks →
    u.feeds.map (fun f => f.supply.stored (u.after tanks)) =
      (u.engine.frame u.input (u.feeds.map (Feed.propellant tanks)) u.state).propellants.map
        (·.stored) :=
  fun u tanks hu h => engine_leaves u hu tanks h

/-- `R06-R14`: 같은 자원을 쓰면 쓰는 탱크와 우선순위를 보는지가 같은 엔진들의 한 프레임 요구의 합에 남기는 양을 더해도 든
양을 넘지 않으면, 엔진들의 차례가 달라도 엔진마다 받는 양은 요구한 양이고 추력과 상태, 남는 탱크가 같다. -/
theorem «R06-R14» : ∀ (us vs : List (FedEngine ℝ)) (tanks : List (Tank ℝ)), us.Perm vs →
    (∀ u ∈ us, u.IsSound) → (∀ u ∈ us, u.engine.ignitionThreshold ≤ 1) → ShareTanks us tanks →
    IsStocked tanks → FillsAll us tanks →
    (framesInOrder us tanks).1 = us.map (·.frame tanks) ∧
    (framesInOrder vs tanks).1 = vs.map (·.frame tanks) ∧
    (∀ u ∈ us, (u.frame tanks).taken = u.feeds.map u.request) ∧
    (framesInOrder us tanks).2 = (framesInOrder vs tanks).2 :=
  fun us vs tanks perm sound bars share h enough =>
    frames_any_order us vs perm sound bars tanks share h enough

/-- `R06-R16`: "받기"와 "주기" 모두, 옮기는 동안 주는 탱크와 받는 탱크에 든 양의 합은 그대로다. -/
theorem «R06-R16» : ∀ (times : List ℝ),
    (∀ (givers : List (Store ℝ)) (receiver : Store ℝ),
      heldBy (receiveOver times givers receiver).1 + (receiveOver times givers receiver).2.amount =
        heldBy givers + receiver.amount) ∧
    ∀ (giver : Store ℝ) (receivers : List (Store ℝ)),
      (giveOver times giver receivers).1.amount + heldBy (giveOver times giver receivers).2 =
        giver.amount + heldBy receivers :=
  fun times => ⟨receiveOver_keeps_sum times, giveOver_keeps_sum times⟩

/-- `R06-R17`: 받는 탱크가 하나이고 비어 있었으면, 주는 탱크가 하나도 비지 않는 동안 받는 탱크는 지난 시간이 20초에
이르렀을 때, 그리고 그때부터만 가득 차 있다. "받기"는 주는 탱크가 몇 개라도 그렇다. -/
theorem «R06-R17» : ∀ (times : List ℝ) (receiver : Store ℝ), (∀ dt ∈ times, 0 ≤ dt) →
    0 < receiver.capacity → receiver.amount = 0 →
    (∀ givers : List (Store ℝ), givers ≠ [] →
      (∀ g ∈ (receiveOver times givers receiver).1, 0 < g.amount) →
      ((receiveOver times givers receiver).2.amount = receiver.capacity ↔ 20 ≤ times.sum)) ∧
    ∀ giver : Store ℝ, 0 < (giveOver times giver [receiver]).1.amount →
      (heldBy (giveOver times giver [receiver]).2 = receiver.capacity ↔ 20 ≤ times.sum) := by
  intro times receiver ht hc empty
  constructor
  · intro givers hn h
    rw [receive_fills times ht givers hn receiver hc.le (by rw [empty]; exact hc.le) h, empty]
    exact full_in_twenty _ _ hc
  · intro giver h
    rw [give_fills times ht giver receiver hc.le (by rw [empty]; exact hc) h, empty]
    exact full_in_twenty _ _ hc

/-- `R06-R19`: 자원을 쓰면 기체의 질량은 받은 양 × 밀도만큼 줄고, 엔진의 한 프레임 뒤에는 엔진이 쓴 추진제의 질량만큼
준다. -/
theorem «R06-R19» : ∀ (parts : List (Nat × ℝ)) (tanks : List (Tank ℝ)),
    (parts.map (·.1)).Nodup → (∀ t ∈ tanks, t.part ∈ parts.map (·.1)) →
    (∀ (s : Supply) (request density : ℝ),
      (∀ t ∈ tanks, s.uses t = true → t.density = density) →
      craftMass parts (s.draw request tanks) =
        craftMass parts tanks - s.received request tanks * density) ∧
    ∀ u : FedEngine ℝ, u.IsSound → IsStocked tanks →
      (∀ f ∈ u.feeds, ∀ t ∈ tanks, f.supply.uses t = true → t.density = f.density) →
      craftMass parts (u.after tanks) = craftMass parts tanks - (u.frame tanks).usedMass :=
  fun parts tanks once inside =>
    ⟨fun s q density same => draw_lightens s q parts tanks once inside density same,
      fun u hu h same => engine_lightens u hu parts tanks h once inside same⟩

/-- `R06-R28`: 순정 자원을 버린 프레임에 밸브가 내는 힘 × 프레임의 길이는 5 × 표준 중력 × 줄어든 기체의 질량이고 밸브의 앞
방향이다. 자원마다 탱크가 넉넉하면 힘은 버리는 빠르기로만 정해진다. -/
theorem «R06-R28» : ∀ (v : DrainValve ℝ) (w : Plumbing) (i : DrainInput ℝ)
    (parts : List (Nat × ℝ)) (tanks : List (Tank ℝ)), (∀ r ∈ v.chosen, r ∈ stockDrainables) →
    i.isOnRails = false → 0 < i.dt →
    (parts.map (·.1)).Nodup → (∀ t ∈ tanks, t.part ∈ parts.map (·.1)) →
    (∀ r ∈ v.chosen, ∀ t ∈ tanks, t.resource = r.kind.name → t.density = r.kind.density) →
    i.dt • (v.frame w i tanks).force =
      (5 * standardGravity *
        (craftMass parts tanks - craftMass parts (v.frame w i tanks).tanks)) • v.direction ∧
    (i.isOn = true → 0 ≤ v.percent → (v.chosen.map (·.kind.name)).Nodup → HasRoom tanks →
      (∀ r ∈ v.chosen, v.rate tanks r * i.dt ≤ (v.supply w r).stored tanks) →
      (v.frame w i tanks).force =
        (5 * standardGravity * (v.chosen.map fun r => v.rate tanks r * r.kind.density).sum) •
          v.direction) :=
  fun v w i parts tanks stock flies hd once inside dense =>
    have same := fun r hr => stock_drainable_isp r (stock r hr)
    ⟨drain_momentum v w i 5 same flies hd parts tanks once inside dense,
      fun on hp names h enough => drain_steady v w i 5 same on flies hd hp names tanks h enough⟩

/-- `R06-R29`: 켜진 밸브가 자원을 버릴 때 쓰는 탱크는 지난 시간이 거기 든 양 / (밸브가 붙은 부품의 용량 × 비율 / 100)에
이르렀을 때, 그리고 그때부터만 모두 비어 있다. 밸브가 붙은 부품의 탱크만 쓰고 가득 차 있었으면 그 시간은 100 / 비율이다. -/
theorem «R06-R29» : ∀ (v : DrainValve ℝ) (w : Plumbing) (inputs : List (DrainInput ℝ))
    (tanks : List (Tank ℝ)), 0 < v.percent → (v.chosen.map (·.kind.name)).Nodup →
    (∀ i ∈ inputs, i.isOn = true ∧ 0 ≤ i.dt) → HasRoom tanks →
    ∀ r ∈ v.chosen, 0 < v.parentCapacity tanks r →
    ((∀ t ∈ v.after w inputs tanks, (v.supply w r).uses t = true → t.amount = 0) ↔
      (v.supply w r).stored tanks / (v.parentCapacity tanks r * v.percent / 100) ≤
        (inputs.map (·.dt)).sum) ∧
    (v.isParentOnly = true →
      (∀ t ∈ tanks, t.part = v.parent → t.resource = r.kind.name →
        t.isLocked = false ∧ t.amount = t.capacity) →
      ((∀ t ∈ v.after w inputs tanks, (v.supply w r).uses t = true → t.amount = 0) ↔
        100 / v.percent ≤ (inputs.map (·.dt)).sum)) :=
  fun v w inputs tanks hp names on h r hr hc =>
    ⟨drain_empties_at v w hp names r hr inputs on tanks h hc,
      full_parent_empties_at v w hp names r hr inputs on tanks h hc⟩

/-- `R06-R34`: 계산기의 모의 연소에서 끝 질량은 시작 질량에서 탱크가 잃은 추진제의 질량을 뺀 것이다. 탱크의 양과 구간의 끝
질량은 늘지 않는다. -/
theorem «R06-R34» : ∀ (c : SimulatedCraft ℝ) (setting : SimulationSetting ℝ) (stage : Int)
    (spent : List Nat) (tanks : List (Tank ℝ)), IsStocked tanks →
    (∀ e ∈ c.enginesIn stage, ∀ f ∈ e.feeds, IsSoundFeed tanks f) →
    let r := c.simulate setting stage spent tanks
    r.endMass = r.startMass - (fuelMass r.loaded - fuelMass r.tanks) ∧
      Lowered (fun _ => False) r.loaded r.tanks ∧
      (r.startMass :: r.segments.map (·.endMass)).Pairwise (· ≥ ·) ∧
      ∀ g ∈ r.segments, r.endMass ≤ g.endMass :=
  simulated_mass

/-- `R06-R35`: 탱크를 함께 쓰지 않는 엔진들이 모두 `T`초 타고 마지막에 적힌 추진제로 끝나며 다음에 떨어질 탱크가 그보다
먼저 비지 않으면, 어떤 시간 간격으로도 계산기의 연소는 `T`초 동안 이어지는 연소와 같다. -/
theorem «R06-R35» : ∀ (c : SimulatedCraft ℝ) (setting : SimulationSetting ℝ) (stage : Int)
    (spent : List Nat) (tanks : List (Tank ℝ)) (T : ℝ), 0 < setting.step → 0 < setting.bigStep →
    c.startsNothingIn stage = false → 0 < T → T ≤ longestBurn →
    let s := c.ignite setting stage spent tanks
    s.engines ≠ [] → s.IsReady → (feedsOf s.engines).Pairwise (ApartFeeds s.tanks) →
    (∀ e ∈ s.engines, e.Lasts s.tanks T) → s.EndsOnLastFeed T → s.DropsLast T →
    ∃ least, ∀ rounds, least ≤ rounds →
      (c.simulate { setting with rounds := rounds } stage spent tanks).BurnsFor s.engines T :=
  burns_together

/-- `R06-R36`: 탱크를 함께 쓰지 않는 엔진들이 다 타는 때가 모두 `k + 1`번째 간격에 들고 맨 먼저 다 타는 엔진이 마지막에
적힌 추진제로 끝나면, 계산기의 연소는 그 엔진과 함께 끝나고 나머지 엔진에는 그 뒤에 태울 추진제가 남는다. -/
theorem «R06-R36» : ∀ (c : SimulatedCraft ℝ) (setting : SimulationSetting ℝ) (stage : Int)
    (spent : List Nat) (tanks : List (Tank ℝ)) (T : ℝ), 0 < setting.step → 0 < setting.bigStep →
    c.startsNothingIn stage = false → 0 < T → T ≤ longestBurn →
    let s := c.ignite setting stage spent tanks
    s.IsReady → (feedsOf s.engines).Pairwise (ApartFeeds s.tanks) →
    ∀ life : SimulatedEngine ℝ → ℝ, (∀ e ∈ s.engines, e.Lasts s.tanks (life e)) →
    (∃ e ∈ s.engines, life e = T) →
    ∀ k : Nat, k * s.step < T → (∀ e ∈ s.engines, T ≤ life e ∧ life e ≤ (k + 1) * s.step) →
    k * s.step ≤ longBurn → s.EndsOnLastFeed T → s.DropsLast T →
    ∃ least, ∀ rounds, least ≤ rounds →
      let r := c.simulate { setting with rounds := rounds } stage spent tanks
      r.BurnsFor s.engines T ∧
        ∀ e ∈ s.engines, ∃ f ∈ e.feeds,
          f.supply.stored r.tanks = f.rate * (life e - T) ∧
            f.supply.stored r.tanks < f.rate * s.step :=
  ends_with_first

/-- `R06-R38`: 엔진 하나가 다음에 떨어질 탱크를 가장 먼저 쓰고 그 탱크가 `T`초에 모두 비면, 어떤 시간 간격으로도 계산기의
연소는 `T`초 동안 이어지는 연소와 같다. -/
theorem «R06-R38» : ∀ (c : SimulatedCraft ℝ) (setting : SimulationSetting ℝ) (stage : Int)
    (spent : List Nat) (tanks : List (Tank ℝ)) (T : ℝ), 0 < setting.step → 0 < setting.bigStep →
    c.startsNothingIn stage = false → 0 < T → T ≤ longestBurn →
    let s := c.ignite setting stage spent tanks
    s.engines.length = 1 → s.IsReady →
    (∀ f ∈ feedsOf s.engines,
      f.supply.UsesFirst ⟨f.supply.resource, s.isDropPart, true⟩ s.tanks) →
    (∀ f ∈ feedsOf s.engines,
      (⟨f.supply.resource, s.isDropPart, true⟩ : Supply).stored s.tanks =
        demandOf s.engines f.supply.resource * T) →
    (∀ e ∈ s.engines, ∀ d ∈ s.dropTanks, e.reaches d.part = true) →
    0 < s.dropFlow → s.dropFlow * T = (s.dropTanks.map (·.fuelMass)).sum →
    (∃ f ∈ feedsOf s.engines, s.EndsIn f.supply.resource) →
    ∃ least, ∀ rounds, least ≤ rounds →
      (c.simulate { setting with rounds := rounds } stage spent tanks).BurnsFor s.engines T :=
  drops_first

/-- `R06-R39`: 엔진 하나가 나머지 탱크를 다음에 떨어질 탱크보다 먼저 쓰면, 계산기의 연소는 떨어질 탱크에 든 추진제를 다 쓸
만큼의 시간이 지났을 때 끝나고 그 탱크의 양은 하나도 줄지 않는다. -/
theorem «R06-R39» : ∀ (c : SimulatedCraft ℝ) (setting : SimulationSetting ℝ) (stage : Int)
    (spent : List Nat) (tanks : List (Tank ℝ)) (e : SimulatedEngine ℝ) (T : ℝ),
    0 < setting.step → 0 < setting.bigStep → c.startsNothingIn stage = false →
    0 < T → T < longestBurn →
    let s := c.ignite setting stage spent tanks
    s.engines = [e] → s.IsReady → (e.feeds.map (·.supply.resource)).Nodup →
    (∀ f ∈ e.feeds, f.supply.UsesFirst (s.restOf f.supply) s.tanks) →
    (∀ f ∈ e.feeds, f.rate * T ≤ (s.restOf f.supply).stored s.tanks) →
    0 < s.dropFlow → s.dropFlow * T = (s.dropTanks.map (·.fuelMass)).sum →
    (∀ d ∈ s.dropTanks, ∃ t,
      (s.tanks.filter fun u => u.part == d.part).getLast? = some t ∧ 0 < t.amount) →
    ∃ least, ∀ rounds, least ≤ rounds →
      let r := c.simulate { setting with rounds := rounds } stage spent tanks
      r.time = T ∧ r.unfinished = [] ∧ r.endMass = r.startMass - massFlow [e] * T ∧
        ∀ t ∈ r.loaded, s.isDropPart t.part = true → t ∈ r.tanks :=
  drops_last
