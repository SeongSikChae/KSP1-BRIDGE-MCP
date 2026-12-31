/-
R14 열과 과열 — 요구사항 ID 이름의 정리.

이 정리들이 증명하는 것은 `HeatModel`에 Lean으로 쓴 게임 모델의 성질이다. 게임이 그 모델대로 움직인다는 것은 증명하지
않는다.

다른 스펙은 이 모듈을 import하지 않는다. 영역이 달라도 요구사항 ID가 같을 수 있어 이름이 겹친다. 같은 정리가 `HeatModel`에
요구사항 ID가 아닌 이름으로 있다.
-/
import HeatModel

open OrbitModel AeroModel DescentModel ResourceModel HeatModel

/-- `R14-R5`: 공기 속을 움직이며 기류에 노출된 부품의 대류 열은, 표면이 충격 뒤 온도보다 차가우면 들어오고 뜨거우면
나간다. -/
theorem «R14-R5» : ∀ (p : HeatPart ℝ) (s : Stream ℝ) (rules : HeatRules ℝ) (cover : ShockCover ℝ)
    (isShielded : Bool) (radiating convective share skinCapacity dragCoefficient skin : ℝ),
    p.IsSound → 0 < rules.convectionFactor → 0 < cover.coefficient → 0 < skinCapacity →
    0 < s.speed → exposedShare isShielded s.density radiating convective = some share →
    let c := p.convection s rules cover skinCapacity convective share dragCoefficient
    (skin < c.temperature → 0 < c.heat skin) ∧ (c.temperature < skin → c.heat skin < 0) := by
  intro p s rules cover _ _ convective share skinCapacity drag skin hp hr hc hs hv h
  obtain ⟨hd, ha, hf, -⟩ := exposedShare_bounds h
  exact convection_direction _ (convection_coefficient_pos p hp s rules cover skinCapacity convective
    share drag hd hv hr hc hs ha hf) skin

/-- `R14-R8`: 기류에서 가려지지 않은 부품의 두 표면은 저마다 배경보다 뜨거우면 복사로 열을 내보낸다. `carried`는 앞 패스에서
넘어온 것이다. -/
theorem «R14-R8» : ∀ (e : Exchange ℝ) (t : Temperatures ℝ) (carried : SkinHeat ℝ),
    e.part.IsSound → 0 < e.area → 0 < e.skinShare → e.isShielded = false →
    (0 ≤ e.background.exposed → e.background.exposed < t.skin →
      (e.radiation t carried).exposed < carried.exposed) ∧
    (0 ≤ e.background.shaded → e.skinShare < 1 → e.background.shaded < t.shaded →
      (e.radiation t carried).shaded < carried.shaded) :=
  fun e t carried hp ha hs isOpen => radiation_leaves e hp ha hs isOpen t carried

/-- `R14-R11`: 부품 안의 세 전도와 두 부품 사이의 두 전도는 온도가 낮은 쪽에서 높은 쪽으로 흐르지 않는다. -/
theorem «R14-R11» :
    (∀ (p : HeatPart ℝ) (c : Capacities ℝ) (area share : ℝ) (t : Temperatures ℝ), p.IsSound →
      c.IsSound → 0 ≤ area → 0 < share → share ≤ 1 →
      RunsDownhill (p.innerFlows c area share t).skinToInner t.skin t.inner ∧
      RunsDownhill (p.innerFlows c area share t).shadedToInner t.shaded t.inner ∧
      RunsDownhill (p.innerFlows c area share t).skinToShaded t.skin t.shaded) ∧
    ∀ (a b : Linked ℝ) (nodeArea : ℝ) (ta tb : Temperatures ℝ), a.part.IsSound → b.part.IsSound →
      a.capacities.IsSound → b.capacities.IsSound →
      RunsDownhill (innerLink a b nodeArea ta tb) ta.inner tb.inner ∧
      RunsDownhill (skinLink a b nodeArea ta tb) (a.skinTemperature ta) (b.skinTemperature tb) :=
  ⟨fun p c _ _ t hp hc ha hs h1 => innerFlows_downhill p hp c hc ha hs h1 t,
    fun a b n ta tb ha hb ca cb => links_downhill a b ha hb ca cb n ta tb⟩

/-- `R14-R12`: 두 부품 사이의 전도가 있을 때와 없을 때, 한 패스 뒤 두 부품에 든 열의 합이 같다. -/
theorem «R14-R12» : ∀ (a b : Exchange ℝ) (innerArea skinArea dt : ℝ) (ta tb : Temperatures ℝ)
    (ra rb : SkinHeat ℝ), a.capacities.IsSound → b.capacities.IsSound →
    0 < a.skinShare → a.skinShare ≤ 1 → 0 < b.skinShare → b.skinShare ≤ 1 →
    let inner := innerLink a.linked b.linked innerArea ta tb
    let skin := skinLink a.linked b.linked skinArea ta tb
    a.storedHeat (a.pass ⟨-inner, -skin⟩ dt ta ra).1 +
        b.storedHeat (b.pass ⟨inner, skin⟩ dt tb rb).1 =
      a.storedHeat (a.pass ⟨0, 0⟩ dt ta ra).1 + b.storedHeat (b.pass ⟨0, 0⟩ dt tb rb).1 :=
  fun a b _ _ dt ta tb ra rb ca cb a0 a1 b0 b1 =>
    linked_keeps_heat a b ca cb ⟨a0, a1⟩ ⟨b0, b1⟩ _ _ dt ta tb ra rb

/-- `R14-R17`: 배율 1의 갱신 뒤에도, 배율이 1보다 큰 적분 갱신 뒤에도 세 온도는 4 K 이상이다. -/
theorem «R14-R17» : ∀ (e : Exchange ℝ) (before : Option ℝ) (dt : ℝ) (t : Temperatures ℝ),
    (∀ inflow, (e.after before inflow dt t).IsAboveSpace) ∧
    ∀ inflows, (e.afterWarped before inflows dt t).IsAboveSpace :=
  fun e before dt t => ⟨fun _ => floored_above_space _,
    fun inflows => afterWarped_above_space e before inflows dt t⟩

/-- `R14-R20`: 삭마한 뒤 남은 양은 0 이상이고 삭마하기 전보다 많지 않다. -/
theorem «R14-R20» : ∀ (a : Ablator ℝ) (dt skin : ℝ) (store : Store ℝ), 0 ≤ a.lossRate → 0 ≤ dt →
    0 ≤ store.amount → 0 ≤ store.capacity →
    0 ≤ (a.left dt skin store).amount ∧ (a.left dt skin store).amount ≤ store.amount :=
  fun a _ skin store hr hd h0 hc => ablator_left a hr hd skin store h0 hc

/-- `R14-R23`: 라디에이터가 받는 열은 식힌 부품들이 잃는 열의 합과 같고, 열을 받는 부품은 없다. -/
theorem «R14-R23» : ∀ (r : Radiator ℝ) (radiators : ℕ) (dt external : ℝ)
    (parts : List (CooledPart ℝ)),
    r.received radiators dt external parts +
      PropulsionModel.total (r.given radiators dt external parts) = 0 ∧
    ∀ heat ∈ r.given radiators dt external parts, heat ≤ 0 := by
  intro r radiators dt external parts
  refine ⟨radiator_keeps_heat r radiators dt external parts, fun heat h => ?_⟩
  obtain ⟨x, hx, rfl⟩ := List.mem_map.1 h
  exact neg_nonpos.2 (taken_nonneg r radiators dt external parts x hx)

/-- `R14-R26`: 내부와 노출된 표면이 모두 한계를 넘지 않은 프레임에는, 뽑힌 수가 무엇이든 부품이 터지지 않고 터질 확률이
0이다. -/
theorem «R14-R26» : ∀ (l : HeatLimits ℝ) (dt : ℝ) (t : Temperatures ℝ), 0 < l.inner → 0 < l.skin →
    t.inner ≤ l.inner → t.skin ≤ l.skin →
    (∀ draw, l.explodes dt t draw = false) ∧ l.chance dt t = 0 :=
  fun l dt t hi hs h1 h2 => no_explosion_within l hi hs dt t h1 h2

/-- `R14-R28`: 엔진이 내는 열을 열용량으로 나눈 것, 곧 내부 온도를 올리는 빠르기는 열용량이 달라도 같다. -/
theorem «R14-R28» : ∀ (e : EngineHeat ℝ)
    (mach density flowFactor thrustShare vesselFactor a b : ℝ), 0 < a → 0 < b →
    e.heat mach density flowFactor thrustShare vesselFactor a / a =
      e.heat mach density flowFactor thrustShare vesselFactor b / b :=
  fun e mach density flow thrust vessel _ _ ha hb =>
    engine_heat_per_capacity e mach density flow thrust vessel ha hb

/-- `R14-R34`: 부품 창에서 다른 부품 하나에게서 옮겨 받거나 다른 부품들에서 끌어온 뒤의 온도는, 받기 전의 온도와 자원을 내준
부품들의 온도가 모두 드는 구간을 벗어나지 않는다. -/
theorem «R14-R34» : ∀ (capacity temperature low high : ℝ), 0 < capacity →
    low ≤ temperature → temperature ≤ high →
    (∀ (r : ResourceHeat ℝ) (sharers dt source : ℝ) (giver receiver : Store ℝ), r.IsSound →
      0 ≤ sharers → 0 ≤ dt → 0 ≤ giver.amount → 0 ≤ receiver.capacity →
      receiver.amount ≤ receiver.capacity → low ≤ source → source ≤ high →
      low ≤ pouredTemperature r sharers dt giver receiver capacity temperature source ∧
        pouredTemperature r sharers dt giver receiver capacity temperature source ≤ high) ∧
    ∀ draws : List (Draw ℝ),
      (∀ d ∈ draws, d.resource.IsSound ∧ 0 ≤ d.amount ∧ low ≤ d.source ∧ d.source ≤ high) →
      low ≤ fedTemperature capacity temperature draws ∧
        fedTemperature capacity temperature draws ≤ high :=
  fun _ temperature _ _ hc t0 t1 =>
    ⟨fun r _ _ _ giver receiver hr hn hd hg h0 h1 s0 s1 =>
      poured_between r hr hn hd giver receiver hg h0 h1 hc ⟨t0, t1⟩ ⟨s0, s1⟩,
    fun draws h => fed_between hc draws h temperature ⟨t0, t1⟩⟩
