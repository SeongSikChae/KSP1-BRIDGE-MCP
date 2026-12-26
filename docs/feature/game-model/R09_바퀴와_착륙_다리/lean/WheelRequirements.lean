/-
R09 바퀴와 착륙 다리 — 요구사항 ID 이름의 정리.

이 정리들이 증명하는 것은 `WheelModel`에 Lean으로 쓴 게임 모델의 성질이다. 게임이 그 모델대로 움직인다는
것은 증명하지 않는다.

다른 스펙은 이 모듈을 import하지 않는다. 영역이 달라도 요구사항 ID가 같을 수 있어 이름이 겹친다. 여기의 정리는 `WheelModel`에
요구사항 ID가 아닌 이름으로 있는 정리에서 증명한다. `«R09-R8»`의 "두 배율이 1이면 정지 눌림의 길이와 비율이 같다"와
`«R09-R18»`의 "특히" 부분은 `WheelModel`에 따로 된 정리가 없고 여기에서 이끌어 낸다.
-/
import WheelModel

open OrbitModel AeroModel PropulsionModel WheelModel Set

/-- `R09-R5`: 용수철과 감쇠는 0보다 크다. 상한은 5000과 10000 사이이고, 용수철은 상한 × 고중력 배수(3이나 1)를 반올림한
값을, 감쇠는 √상한 × 감쇠 배수 × 고중력 배수(1.2나 1)를 반올림한 값과 0.1 가운데 큰 것을 넘지 않는다. -/
theorem «R09-R5» : ∀ (p : SuspensionPart ℝ) (s : SuspensionSite ℝ)
    (springTweak damperTweak autoBoost depth : ℝ), 0 ≤ damperTweak →
    (5000 ≤ strengthLimit s.mass ∧ strengthLimit s.mass ≤ 10000) ∧
    (0 < p.spring s springTweak autoBoost depth ∧ p.spring s springTweak autoBoost depth ≤
      roundHalfEven (strengthLimit s.mass * if p.isHighGee s then 3 else 1)) ∧
    0 < p.damper s springTweak damperTweak autoBoost depth ∧
      p.damper s springTweak damperTweak autoBoost depth ≤ max (1 / 10) (roundHalfEven
        (√(strengthLimit s.mass) * damperTweak * if p.isHighGee s then 6 / 5 else 1)) :=
  strength_bounds

/-- `R09-R7`: 세기가 정해진 완충에서 무게를 받치는 눌림은 많아야 하나다. 게임이 눌림에 따라 세기를 다시 정하는 완충에서는,
받치는 무게가 다리 강체의 무게 이상이고, 세기 배수와 더한 지수가 고정되고, 넘긴 값이 구한 값과 같고, 힘의 기준점이 다
다가간 자리에 있으면 그렇다. -/
theorem «R09-R7» :
    (∀ (s : Strut ℝ) (load a b : ℝ), 0 < s.spring →
      s.IsResting load a → s.IsResting load b → a = b) ∧
    ∀ (p : SuspensionPart ℝ) (s : SuspensionSite ℝ)
      (springTweak damperTweak autoBoost ownWeight load a b : ℝ),
      0 < p.travel → 0 ≤ p.springRatio → 0 ≤ s.mass → 0 ≤ springTweak →
      0 ≤ ownWeight → ownWeight ≤ load →
      (p.strutAt s springTweak damperTweak autoBoost ownWeight a).IsResting load a →
      (p.strutAt s springTweak damperTweak autoBoost ownWeight b).IsResting load b → a = b :=
  ⟨fun _ _ _ _ hk ha hb => resting_unique hk ha hb,
    fun _ _ _ damperTweak autoBoost _ _ _ _ ht hr hm hs hw hwl ha hb =>
      automatic_resting_unique ht hr hm hs damperTweak autoBoost hw hwl ha hb⟩

/-- `R09-R8`: 같은 부품으로 같은 천체에 선, 중력 배수와 더한 지수가 같은 두 기체에서, 저마다 받치는 무게가 다리 강체의
무게보다 크고, 힘의 기준점이 이동 거리의 0.1배에 있고, 두 몫당 하중이 서로 `μ`배 안이고, 물리 엔진이 쓰는 용수철이
상한·반올림·문턱을 거치기 전의 값(고중력 배수는 곱한 것)과 `η`배 안이면, 두 정지 눌림의 차이는 총질량이 달라도
(`μ` × `η`² − 1) × (덜 눌린 쪽의 정지 눌림 − 힘의 기준점)을 넘지 않는다. 두 배율이 1이면 정지 눌림의 길이와 비율이 같다. -/
theorem «R09-R8» : ∀ (p : SuspensionPart ℝ) (s₁ s₂ : SuspensionSite ℝ)
    (springTweak₁ springTweak₂ autoBoost μ η : ℝ) (strut₁ strut₂ : Strut ℝ)
    (load₁ load₂ a b : ℝ),
    0 < p.travel → 0 ≤ p.springRatio →
    s₁.surfaceGee = s₂.surfaceGee → s₁.gravityMultiplier = s₂.gravityMultiplier →
    1 ≤ μ → 1 ≤ η →
    0 < springTweak₁ * p.sprungLoad s₁ a → 0 < springTweak₂ * p.sprungLoad s₂ b →
    strut₁.ownWeight < load₁ → strut₂.ownWeight < load₂ →
    0 < strut₁.spring → 0 < strut₂.spring →
    strut₁.spring ≤ η * p.uncappedSpring s₁ springTweak₁ autoBoost a →
    p.uncappedSpring s₁ springTweak₁ autoBoost a ≤ η * strut₁.spring →
    strut₂.spring ≤ η * p.uncappedSpring s₂ springTweak₂ autoBoost b →
    p.uncappedSpring s₂ springTweak₂ autoBoost b ≤ η * strut₂.spring →
    strut₁.loadPerShare p s₁ springTweak₁ load₁ a ≤
      μ * strut₂.loadPerShare p s₂ springTweak₂ load₂ b →
    strut₂.loadPerShare p s₂ springTweak₂ load₂ b ≤
      μ * strut₁.loadPerShare p s₁ springTweak₁ load₁ a →
    strut₁.reference = p.travel / 10 → strut₂.reference = p.travel / 10 →
    strut₁.IsResting load₁ a → strut₂.IsResting load₂ b →
    |a - b| ≤ (μ * η ^ 2 - 1) * (min a b - p.travel / 10) ∧
      (μ = 1 → η = 1 → a = b ∧ p.compression a = p.compression b) := by
  intro p s₁ s₂ springTweak₁ springTweak₂ autoBoost μ η strut₁ strut₂ load₁ load₂ a b ht hr hg hv
    hμ hη hw₁ hw₂ hE₁ hE₂ hk₁ hk₂ hu₁ hd₁ hu₂ hd₂ hl₁ hl₂ hr₁ hr₂ ha hb
  have h := resting_near_for_any_mass ht hr hg hv hμ hη hw₁ hw₂ hE₁ hE₂ hk₁ hk₂ hu₁ hd₁ hu₂ hd₂ hl₁
    hl₂ hr₁ hr₂ ha hb
  refine ⟨h, fun hμ1 hη1 => ?_⟩
  rw [hμ1, hη1] at h
  have hab : a = b := sub_eq_zero.1 (abs_nonpos_iff.1 (h.trans (by norm_num)))
  exact ⟨hab, by rw [hab]⟩

/-- `R09-R10`: 세기가 바뀌지 않고 감쇠의 제곱이 4 × 받치는 질량 × 용수철 이상이면, 정지 눌림까지 눌린 기체는 그보다 덜
눌린 자리로 되돌아오지 않는다. -/
theorem «R09-R10» : ∀ (mass gravity duration rest : ℝ) (strut : Strut ℝ) (depth speed : ℝ → ℝ),
    IsTouchdown mass gravity (fun _ => strut) duration depth speed →
    0 < mass → 0 < strut.spring → 0 ≤ strut.damper →
    4 * mass * strut.spring ≤ strut.damper ^ 2 → strut.IsResting (mass * gravity) rest →
    ∀ s ∈ Icc 0 duration, ∀ t ∈ Icc s duration, rest ≤ depth s → rest ≤ depth t :=
  fun _ _ _ _ _ _ _ h hm hk hd hdamp hrest =>
    touchdown_does_not_rebound h hm hk hd hdamp hrest

/-- `R09-R11`: 세기가 바뀌어도 용수철은 `spring`, 다리 강체의 무게는 `ownWeight`를 넘지 않고 힘의 기준점은 `reference`
이상이며, 가장 깊은 눌림까지 그 용수철이 모은 일이 다리 강체의 무게를 뺀 무게의 일보다 작으면, 닿은 기체는 지면에서
떨어지지 않는다. -/
theorem «R09-R11» : ∀ (mass gravity duration spring reference ownWeight deepest : ℝ)
    (strut : ℝ → Strut ℝ) (depth speed : ℝ → ℝ),
    IsTouchdown mass gravity strut duration depth speed →
    0 < mass → 0 < speed 0 → 0 ≤ reference →
    (∀ t ∈ Ico 0 duration, 0 ≤ (strut t).spring ∧ (strut t).spring ≤ spring ∧
      0 ≤ (strut t).damper ∧ reference ≤ (strut t).reference ∧
      0 ≤ (strut t).ownWeight ∧ (strut t).ownWeight ≤ ownWeight) →
    (∀ t ∈ Icc 0 duration, depth t ≤ deepest) →
    spring * max 0 (deepest - reference) ^ 2 / 2 < (mass * gravity - ownWeight) * deepest →
    ∀ t ∈ Ioc 0 duration, 0 < depth t :=
  fun _ _ _ _ _ _ _ _ _ _ h hm hv hr hs hdeep hwork =>
    touchdown_stays_down h hm hv hr hs hdeep hwork

/-- `R09-R12`: 처음 내려앉는 동안 완충 힘이 눌린 길이마다 정한 값 이상이고, 접지할 때의 운동 에너지가 이동 거리 끝까지 그
힘이 하는 일에서 무게가 하는 일을 뺀 것보다 작으면, 그동안 이동 거리 끝까지 눌리지 않는다. 특히 용수철과 감쇠가 `weak`의 것
이상이고 덜 눌린 완충이 기체를 당기는 힘이 `weak`의 것 이하이며 `weak`의 정지 눌림이 0 이상이고 이동 거리보다 짧으면, 접지
속력의 제곱이 `weak`로 구한 한계보다 작을 때 그렇다. -/
theorem «R09-R12» :
    (∀ (mass gravity duration travel : ℝ) (strut : ℝ → Strut ℝ) (push work depth speed : ℝ → ℝ),
      IsTouchdown mass gravity strut duration depth speed →
      0 < mass → 0 < travel → work 0 = 0 →
      (∀ x ∈ Icc 0 travel, HasDerivAt work (push x) x) →
      (∀ t ∈ Ico 0 duration, depth t ∈ Icc 0 travel →
        push (depth t) ≤ (strut t).force (depth t) (speed t)) →
      (∀ t ∈ Ico 0 duration, 0 ≤ speed t) →
      mass / 2 * speed 0 ^ 2 < work travel - mass * gravity * travel →
      ∀ t ∈ Icc 0 duration, depth t < travel) ∧
    ∀ (mass gravity duration : ℝ) (strut : ℝ → Strut ℝ) (weak : Strut ℝ) (depth speed : ℝ → ℝ),
      IsTouchdown mass gravity strut duration depth speed →
      0 < mass → 0 < weak.spring → 0 ≤ weak.damper →
      (∀ t ∈ Ico 0 duration, weak.spring ≤ (strut t).spring ∧ weak.damper ≤ (strut t).damper ∧
        (strut t).spring * (strut t).reference - (strut t).ownWeight ≤
          weak.spring * weak.reference - weak.ownWeight) →
      (∀ t ∈ Ico 0 duration, 0 ≤ speed t) →
      0 ≤ weak.restingDepth (mass * gravity) → weak.restingDepth (mass * gravity) < weak.travel →
      speed 0 ^ 2 < weak.touchLimit mass gravity →
      ∀ t ∈ Icc 0 duration, depth t < weak.travel :=
  ⟨fun _ _ _ _ _ _ _ _ _ h hm ht h0 hwork hpush hdown hv =>
      touchdown_spares_travel_by_work h hm ht h0 hwork hpush hdown hv,
    fun _ _ _ _ _ _ _ h hm hk hd hs hdown hrest hspare hv =>
      touchdown_spares_travel h hm hk hd hs hdown hrest hspare hv⟩

/-- `R09-R16`: 점착과 한계의 비율이 0 이상이고 정점의 비율 이하이면, 마찰은 정점의 비율 × 곡선에 곱한 배수 × 하중을 넘지
않는다. -/
theorem «R09-R16» : ∀ (t : Tire ℝ) (factor load : ℝ) (slip : Planar ℝ),
    0 ≤ t.adherent.grip → 0 ≤ t.limit.grip → t.adherent.grip ≤ t.peak.grip →
    t.limit.grip ≤ t.peak.grip → 0 ≤ factor → 0 ≤ load →
    ((t.scaled factor).force load slip).length ≤ t.peak.grip * factor * load :=
  fun t _ _ slip h0 h1 ha hl hf hload => tire_force_le t h0 h1 ha hl hf hload slip

/-- `R09-R18`: 지면이 접점마다 미는 힘이 0 이상이고 그 합이 무게의 지면에 수직인 성분과 같으면, 경사에 선 기체는 접점마다 미는
힘 × 경사의 탄젠트가 버티는 힘 이하일 때, 그리고 그때만 멈춰 있을 수 있다. 특히 모든 접점의 비율이 경사의 탄젠트 이상이고
하중이 미는 힘 이상이면 멈춰 있을 수 있다. -/
theorem «R09-R18» : ∀ (contacts : List (GroundContact ℝ)) (mass gravity slope : ℝ),
    0 ≤ slope → slope < Real.pi / 2 → (∀ c ∈ contacts, 0 ≤ c.push) →
    (contacts.map GroundContact.push).sum = mass * gravity * Real.cos slope →
    (StaysOnSlope contacts mass gravity slope ↔
      ∀ c ∈ contacts, c.push * Real.tan slope ≤ c.hold) ∧
    ((∀ c ∈ contacts, Real.tan slope ≤ c.grip ∧ c.push ≤ c.load) →
      StaysOnSlope contacts mass gravity slope) := by
  intro contacts mass gravity slope h0 h1 hpush hsum
  have h := staysOnSlope_iff h0 h1 hsum
  refine ⟨h, fun hgrip => h.2 fun c hc => ?_⟩
  have htan := Real.tan_nonneg_of_nonneg_of_le_pi_div_two h0 h1.le
  rw [mul_comm]
  exact mul_le_mul (hgrip c hc).1 (hgrip c hc).2 (hpush c hc) (htan.trans (hgrip c hc).1)

/-- `R09-R19`: 받침 다각형이 볼록하면, 선 기체는 어느 변의 바깥으로도 넘어지지 않을 때, 그리고 그때만 지면이 미는 힘과
마찰로 균형을 이룰 수 있다. -/
theorem «R09-R19» : ∀ (s : Stance ℝ) (weight : ℝ), IsConvexSupport s.feet → 0 < weight →
    (s.IsBalanced weight ↔ s.isSteady = true) :=
  fun _ _ hc hw => isBalanced_iff hc hw

/-- `R09-R20`: 평지에서 옆으로 가던 기체가 받침의 변에 걸려도, 속력의 제곱이 가장 가까운 변까지의 거리나 그보다 짧은
거리로 구한 한계보다 작으면 질량 중심이 그 변을 넘어가지 않는다. -/
theorem «R09-R20» : ∀ (s : Stance ℝ) (edge : Planar ℝ × Planar ℝ)
    (mass gravity inertia speed duration nearest : ℝ) (angle rate : ℝ → ℝ),
    edge ∈ s.edges → (∀ e ∈ s.edges, nearest ≤ insideDistance e s.center) → 0 < nearest →
    IsTripping mass gravity inertia (insideDistance edge s.center) s.height speed duration
      angle rate →
    0 < mass → 0 ≤ gravity → 0 < s.height →
    mass * (insideDistance edge s.center ^ 2 + s.height ^ 2) ≤ inertia →
    speed ^ 2 < tripLimit gravity s.height nearest →
    ∀ t ∈ Icc 0 duration, angle t < 0 :=
  fun _ edge _ _ _ _ _ _ _ _ he hn h0 h hm hg hh hI hv =>
    trip_does_not_topple h hm hg hh h0.le (h0.trans_le (hn edge he)) (hn edge he) hI hv

/-- `R09-R24`: 망가지지 않은 부품은 새로 닿은 뒤, 앞선 프레임들의 길이의 합이 8초가 되기 전에 시작한 프레임까지 부담과
하중의 급증으로 망가지지 않는다. -/
theorem «R09-R24» : ∀ (h : WheelHealth ℝ) (l : WheelLimits ℝ) (frames : List (WheelLoad ℝ)),
    h.condition = .intact → (∀ i ∈ frames, 0 ≤ i.dt) →
    (frames.dropLast.map WheelLoad.dt).sum < 8 →
    (h.quieted.run l frames).condition = .intact :=
  intact_after_touch

/-- `R09-R25`: 닿은 면에 수직인 속력이 부품의 한계보다 느리면, 새로 닿아도, 바퀴를 감싼 충돌체가 부딪쳐도 상태가 바뀌지
않는다. 망가지지 않은 부품이 두 길로 망가지는 것은 그 속력을 보는 부품이 한계 이상의 속력으로 닿거나 부딪쳤을 때, 그리고
그때뿐이다. -/
theorem «R09-R25» : ∀ (h : WheelHealth ℝ) (l : WheelLimits ℝ) (t : Touch ℝ),
    (t.normalSpeed < l.impactSpeed →
      (h.touch l t).condition = h.condition ∧ (h.strike l t).condition = h.condition) ∧
    (h.condition = .intact →
      ((h.touch l t).condition ≠ .intact ↔
        t.isJudged = true ∧ 0 < l.impactSpeed ∧ l.impactSpeed ≤ t.normalSpeed) ∧
      ((h.strike l t).condition ≠ .intact ↔
        t.isJudged = true ∧ 0 < l.impactSpeed ∧ l.impactSpeed ≤ t.normalSpeed)) :=
  fun h l t => ⟨fun hs => ⟨slow_touch_keeps h l t hs, slow_strike_keeps h l t hs⟩,
    fun hc => ⟨touch_damages_iff h l t hc, strike_damages_iff h l t hc⟩⟩

/-- `R09-R29`: 회전력 곡선이 0으로 끝나면, 부품에 적힌 반지름으로 구한 바퀴 둘레의 속력이 곡선의 끝 이상일 때 모터는 입력과
상관없이 회전력을 내지 않는다. -/
theorem «R09-R29» : ∀ (m : Motor ℝ) (d : MotorDrive ℝ) (hne : m.torqueCurve ≠ []),
    (m.torqueCurve.getLast hne).value = 0 →
    (∀ key ∈ m.torqueCurve, key.position ≤ |d.spin * d.radius|) → m.torque d = 0 :=
  fun _ d hne hend h => no_torque_at_top_speed hne hend d h

/-- `R09-R30`: 기체를 늦추는 가속도가 바퀴마다의 제동 힘의 상한을 더해 질량으로 나눈 값을 넘지 않으면, 멈출 때까지 가는
거리는 처음 속력의 제곱 / (2 × 그 값) 이상이다. -/
theorem «R09-R30» : ∀ (wheels : List (BrakingWheel ℝ)) (mass duration : ℝ) (distance speed : ℝ → ℝ),
    IsBraking (brakingLimit wheels mass) duration distance speed → 0 ≤ duration →
    0 < brakingLimit wheels mass → speed duration = 0 →
    speed 0 ^ 2 / (2 * brakingLimit wheels mass) ≤ distance duration :=
  fun _ _ _ _ _ h hT hl hstop => braking_distance h hT hl hstop

/-- `R09-R35`: 바퀴마다 기체를 늦추는 힘이 제동 회전력 / 반지름 × `share`이고 정점의 비율 × 하중을 넘지 않을 때, 그 힘의
합 / 질량은 제동의 상한을 넘지 않고, 그 가속도로 늘 늦춘 기체가 멈출 때까지 가는 거리는 처음 속력의 제곱 / (2 × 그
가속도)이다. -/
theorem «R09-R35» : ∀ (wheels : List (BrakingWheel ℝ)) (share mass duration : ℝ)
    (distance speed : ℝ → ℝ), 0 < mass → 0 < share → share ≤ 1 →
    (∀ w ∈ wheels, 0 ≤ w.torque ∧ 0 < w.radius) →
    (∀ w ∈ wheels, w.rollingForce share ≤ w.tire.peak.grip * w.load) →
    rollingBraking wheels share mass ≤ brakingLimit wheels mass ∧
    (IsSteadyBraking (rollingBraking wheels share mass) duration distance speed → 0 ≤ duration →
      0 < rollingBraking wheels share mass → speed duration = 0 →
      distance duration = speed 0 ^ 2 / (2 * rollingBraking wheels share mass)) :=
  fun _ _ _ _ _ _ hm _ hs ht hgrip => ⟨rollingBraking_le hm hs ht hgrip,
    fun h hT hr hstop => steady_braking_distance h hT hr hstop⟩

/-- `R09-R37`: 게임이 눌림에 따라 세기를 다시 정하는 완충에서, 받치는 무게가 다리 강체의 무게 이상이고, 세기 배수와 더한
지수가 같고, 힘의 기준점이 다 다가간 자리에 있으면, 앞 프레임의 값이 무엇이든 같은 기체의 두 정지 눌림의 차이는 6 × 받치는
무게 / (두 자리에서 물리 엔진이 쓰는 용수철의 곱)을 넘지 않는다. -/
theorem «R09-R37» : ∀ (p : SuspensionPart ℝ) (s : SuspensionSite ℝ) (h₁ h₂ : SuspensionState ℝ)
    (ownWeight load a b : ℝ),
    0 < p.travel → 0 ≤ p.springRatio → 0 ≤ s.mass → 0 ≤ ownWeight → ownWeight ≤ load →
    (h₁.frame p s a).springTweak = (h₂.frame p s b).springTweak →
    (h₁.frame p s a).autoBoost = (h₂.frame p s b).autoBoost →
    0 ≤ (h₁.frame p s a).springTweak →
    ((h₁.frame p s a).strut p ownWeight).IsResting load a →
    ((h₂.frame p s b).strut p ownWeight).IsResting load b →
    |a - b| ≤ 6 * load / (((h₁.frame p s a).strut p ownWeight).spring *
      ((h₂.frame p s b).strut p ownWeight).spring) :=
  fun _ _ h₁ h₂ _ _ _ _ ht hr hm hw hwl htweak hboost hs ha hb =>
    passed_resting_spread ht hr hm hw hwl h₁ h₂ htweak hboost hs ha hb
