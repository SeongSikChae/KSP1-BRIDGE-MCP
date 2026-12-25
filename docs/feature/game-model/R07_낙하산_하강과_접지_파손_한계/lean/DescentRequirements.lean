/-
R07 낙하산 하강과 접지·파손 한계 — 요구사항 ID 이름의 정리.

이 정리들이 증명하는 것은 `DescentModel`에 Lean으로 쓴 게임 모델의 성질이다. 게임이 그 모델대로 움직인다는
것은 증명하지 않는다.

다른 스펙은 이 모듈을 import하지 않는다. 영역이 달라도 요구사항 ID가 같을 수 있어 이름이 겹친다. 같은 정리가
`DescentModel`에 요구사항 ID가 아닌 이름으로 있다.
-/
import DescentModel

open OrbitModel AeroModel DescentModel

/-- `R07-R2`: 대기하는 낙하산은 레일이 아니고, 기압이 반펼침 기압보다 높거나 펼침 고도 안이고, 1 m/s보다 빠르고, 안전
판정이 정한 위험 이하일 때, 그리고 그때만 반펼침이 된다. 대기를 거치지 않고 반펼침이 되는 낙하산은 없다. -/
theorem «R07-R2» : ∀ (s : ChuteSettings ℝ) (i : ChuteSurroundings ℝ) (c : Chute ℝ),
    (c.phase = .armed → 0 ≤ i.speed →
      ((s.frame i c).phase = .semiDeployed ↔ i.isOnRails = false ∧
        (s.minPressure < i.staticPressure / (101325 / 1000) ∨ i.altitude < s.deployAltitude ∨
          ∃ distance, i.groundDistance = some distance ∧ distance ≤ s.deployAltitude) ∧
        1 < i.speed ∧
        (s.heat.safety i.air i.sinceUnpackedOrSplit c.temperature).rank ≤ s.allowedRisk)) ∧
    ((s.frame i c).phase = .semiDeployed → c.phase = .armed ∨ c.phase = .semiDeployed) :=
  fun s i c => ⟨semi_deploys_iff s i c, semi_deploys_after_armed s i c⟩

/-- `R07-R3`: 반펼침인 낙하산은 레일이 아니고, 반펼침 애니메이션이 끝났고, 펼침 고도 안이고, 그 프레임에 잘리지 않을 때,
그리고 그때만 펼침이 된다. 반펼침을 거치지 않고 펼침이 되는 낙하산은 없다. -/
theorem «R07-R3» : ∀ (s : ChuteSettings ℝ) (i : ChuteSurroundings ℝ) (c : Chute ℝ),
    (c.phase = .semiDeployed → 0 < s.semiLength →
      ((s.frame i c).phase = .deployed ↔ i.isOnRails = false ∧
        s.semiLength ≤ (c.elapsed + i.dt) * s.semiSpeed ∧
        (i.altitude < s.deployAltitude ∨
          ∃ distance, i.groundDistance = some distance ∧ distance ≤ s.deployAltitude) ∧
        s.cuts i c = false)) ∧
    ((s.frame i c).phase = .deployed → c.phase = .semiDeployed ∨ c.phase = .deployed) :=
  fun s i c => ⟨deploys_iff s i c, deploys_after_semi s i c⟩

/-- `R07-R4`: 공기가 없으면 대기하는 낙하산은 고도, 속력, 고른 위험과 상관없이 그대로 대기한다. -/
theorem «R07-R4» : ∀ (s : ChuteSettings ℝ) (i : ChuteSurroundings ℝ) (c : Chute ℝ),
    c.phase = .armed → i.air.density ≤ 0 → s.allowedRisk ≤ 2 → s.frame i c = c :=
  no_air_stays_armed

/-- `R07-R6`: 세 항력 상자의 무게는 모두 0 이상이고 합이 1이다. -/
theorem «R07-R6» : ∀ (s : ChuteSettings ℝ) (c : Chute ℝ),
    0 ≤ (s.weights c).packed ∧ 0 ≤ (s.weights c).semiDeployed ∧ 0 ≤ (s.weights c).deployed ∧
      (s.weights c).packed + (s.weights c).semiDeployed + (s.weights c).deployed = 1 :=
  weights_partition

/-- `R07-R11`: 안전 판정이 "안전"이면 충격 온도는 최고 온도의 0.95배 이하다. -/
theorem «R07-R11» : ∀ (h : CanopyHeat ℝ) (air : Airflow ℝ) (since temperature : ℝ),
    h.safety air since temperature = .safe →
    h.shockTemperature air ≤ 95 / 100 * h.maxTemperature :=
  safe_shock

/-- `R07-R12`: 레일에서 나온 지와 다른 기체로 갈라져 나온 지가 모두 1초를 지났고 충격 온도와 캐노피의 온도가 최고 온도
이하이면 안전 판정은 "위험"이 아니다. -/
theorem «R07-R12» : ∀ (h : CanopyHeat ℝ) (air : Airflow ℝ) (since temperature : ℝ),
    1 ≤ since → h.shockTemperature air ≤ h.maxTemperature → temperature ≤ h.maxTemperature →
    h.safety air since temperature ≠ .dangerous :=
  not_dangerous

/-- `R07-R14`: 마하수와 밀도·속도 보정이 속력에 따라 바뀌지 않으면 하강 속도는
√(무게 / (0.0005 × 밀도 × 동압당 항력)) 하나뿐이다. -/
theorem «R07-R14» : ∀ (c : Craft ℝ) (air : Air ℝ) (gravity speed : ℝ), c.down.norm = 1 →
    0 < air.density → 0 < c.mass → 0 < gravity → 0 < c.dragPerPressure air →
    (IsDescentSpeed (c.drag air) (c.mass * gravity) speed ↔
      speed = speedCarrying air.density (c.mass * gravity) (c.dragPerPressure air)) :=
  fun c air _ speed hd ha hm hg => descent_speed c air _ speed hd ha (mul_pos hm hg)

/-- `R07-R15`: 마하수와 밀도·속도 보정이 속력에 따라 바뀌지 않으면, 하강 속도보다 빨리 내려가는 기체는 느려지고 느리게
내려가는 기체는 빨라진다. -/
theorem «R07-R15» : ∀ (c : Craft ℝ) (air : Air ℝ) (gravity steady speed : ℝ), c.down.norm = 1 →
    0 < air.density → 0 < c.mass → 0 < gravity → 0 < c.dragPerPressure air →
    IsDescentSpeed (c.drag air) (c.mass * gravity) steady → 0 < speed →
    (steady < speed → c.sinking gravity (c.drag air speed) < 0) ∧
      (speed < steady → 0 < c.sinking gravity (c.drag air speed)) :=
  fun c air gravity steady speed hd ha hm hg hp hs =>
    (descent_speed c air _ steady hd ha (mul_pos hm hg) hp).1 hs ▸
      descent_settles c air gravity speed hd ha hm hg hp

/-- `R07-R18`: 충돌을 판정하는 부품은 상대 속력이 그 부품의 한계 이하이거나, 상대에 강체가 있고 상대 속력 × 상대의
질량이 한계 이하이면 부서지지 않고, 둘 다 아니면 부서진다. -/
theorem «R07-R18» : ∀ (p : StruckPart ℝ) (i : Impact ℝ) (tolerance : ℝ),
    p.judged = some tolerance → (p.breaks true i = false ↔
      i.speed ≤ tolerance ∨ ∃ mass, i.otherMass = some mass ∧ i.speed * mass ≤ tolerance) :=
  fun p i tolerance h => by
    rw [← Bool.not_eq_true, struck_breaks_iff p i tolerance h, not_not]

/-- `R07-R21`: 설정이 꺼졌거나 값이 한계 이하이면 부서질 확률은 0이고, 어떤 수가 뽑혀도 부서지지 않는다. -/
theorem «R07-R21» : ∀ (l : LoadLimit ℝ) (dt load : ℝ), l.isOn = false ∨ load ≤ l.limit →
    l.chance dt load = 0 ∧ ∀ draw, l.breaks dt load draw = false :=
  within_limit

open MeasureTheory ProbabilityTheory in
/-- `R07-R22`: 프레임마다 뽑는 수가 0과 1 사이에서 고르고 서로 독립이면, 여러 프레임 동안 부서지지 않을 확률은 프레임마다의
1 − 부서질 확률을 모두 곱한 것이다. -/
theorem «R07-R22» : ∀ {Ω : Type} [MeasurableSpace Ω] (probability : Measure Ω) (l : LoadLimit ℝ)
    (frames : List (ℝ × ℝ)) (draw : Fin frames.length → Ω → ℝ), 0 < l.limit →
    (∀ f ∈ frames, 0 ≤ f.1) → (∀ k, Measurable (draw k)) → iIndepFun draw probability →
    (∀ k, probability.map (draw k) = (volume : Measure ℝ).restrict (Set.Icc 0 1)) →
    probability {ω | ∀ k, l.breaks (frames.get k).1 (frames.get k).2 (draw k ω) = false} =
      ENNReal.ofReal (frames.map fun f => 1 - l.chance f.1 f.2).prod :=
  fun probability l frames draw hl hd hm independent uniform =>
    survival_product l frames ▸
      survival_is_probability probability l frames draw hl hd hm independent uniform

/-- `R07-R23`: 켜진 한계를 넘긴 프레임이 이어질 때마다 부서지지 않을 확률은 0이 아니면 줄어들고, 값이 한계보다 큰 `floor` 이상으로
이어지면 exp(−0.8 × 지난 시간 × `floor` / 한계) 이하다. -/
theorem «R07-R23» : ∀ (l : LoadLimit ℝ) (frames : List (ℝ × ℝ)), 0 < l.limit → l.isOn = true →
    (∀ f : ℝ × ℝ, 0 < f.1 → l.limit < f.2 → 0 < l.survival frames →
      l.survival (frames ++ [f]) < l.survival frames) ∧
    ∀ floor : ℝ, l.limit < floor → (∀ f ∈ frames, 0 ≤ f.1 ∧ floor ≤ f.2) →
      l.survival frames ≤ Real.exp (-(8 / 10 * (frames.map (·.1)).sum * (floor / l.limit))) :=
  fun l frames hl on =>
    ⟨fun f hd hf => survival_falls l frames f hl hd ⟨on, hf⟩,
      fun floor hf h => survival_bound l floor frames hl on hf h⟩

/-- `R07-R26`: 어떤 충돌들을 겪었든 무너지지 않은 건물의 피해는, 새 충돌 없이 `decayTime`이 지나면 0이다. -/
theorem «R07-R26» : ∀ (b : Building ℝ) (history quiet : List (BuildingFrame ℝ)), 0 < b.limit →
    0 < b.decayTime → b.damage = 0 → (∀ f ∈ history, 0 ≤ f.dt) →
    (b.after history).isIntact = true → (∀ f ∈ quiet, 0 ≤ f.dt ∧ f.impacts = []) →
    b.decayTime ≤ (quiet.map (·.dt)).sum → ((b.after history).after quiet).damage = 0 :=
  fun b history quiet hl ht h0 hd hi hq hs => by
    have sound : b.IsSound := fresh_is_sound b hl ht h0
    exact damage_fades _ quiet (building_stays_sound b history sound hd) hi hq
      (by rw [after_decayTime]; exact hs)

/-- `R07-R27`: 한 번의 피해가 100 이하인 충돌은 아무리 되풀이해도 건물의 피해를 늘리지 않고 건물을 무너뜨리지
않는다. -/
theorem «R07-R27» : ∀ (b : Building ℝ) (frames : List (BuildingFrame ℝ)), b.IsSound →
    (∀ f ∈ frames, 0 ≤ f.dt) →
    (∀ f ∈ frames, ∀ i ∈ f.impacts, i.damage false ≤ 100 ∧
      (0 < b.damage → i.damage true ≤ 100)) →
    (b.after frames).damage ≤ b.damage ∧ (b.after frames).isIntact = b.isIntact :=
  small_impacts

/-- `R07-R29`: 동압이 바람에 견디는 동압 이하이면 펼친 부품은 기체의 속도와 상관없이 바람 때문에 부러지지 않는다.
가속도도 견디는 값 이하이면 펼침 상태는 그대로다. -/
theorem «R07-R29» : ∀ (p : DeployablePart ℝ) (s : DeployableSurroundings ℝ) (e : Extension),
    (∀ facing, p.facing = some facing → facing.norm = 1) → p.leastExposure ≤ 1 →
    0 ≤ s.dynamicPressure → s.dynamicPressure ≤ p.windResistance →
    p.breaksFromWind s = false ∧
      ((∀ limit, p.geeResistance = some limit → s.geeForce ≤ limit) → p.frame s e = e) :=
  fun p s e hf he h0 h =>
    have calm := calm_wind p s hf he h0 h
    ⟨calm, calm_frame p s e calm⟩

/-- `R07-R31`: 한 프레임에 지면을 지나친 부품은 폭발하거나, 지면에서 0.25 m 위로 되돌아가 표면 속력이 0.2배가 되거나 둘
가운데 하나만 겪는다. 지형을 지나친 부품은 강체의 속력이 한계보다 빠를 때, 그리고 그때만 폭발한다. -/
theorem «R07-R31» : ∀ (p : MovedPart ℝ) (c : Crossing ℝ), c.normal.norm = 1 →
    10000001 / 1000000000 < (p.previous - p.position).dot (p.previous - p.position) →
    ((p.explodes c = true ∧ p.cross (some c) = .exploded) ∨
      (p.explodes c = false ∧ ∃ position velocity,
        p.cross (some c) = .returned position velocity ∧
        position = c.point + (1 / 4 : ℝ) • c.up ∧
        (velocity + p.frameVelocity).norm = 1 / 5 * p.surfaceVelocity.norm)) ∧
    (c.body = none → 0 ≤ p.tolerance → (p.explodes c = true ↔ p.tolerance < p.velocity.norm)) :=
  fun p c hn hm => ⟨crossing_result p c hn hm, terrain_explodes_iff p c⟩
