/-
R13 기체 상황과 땅 위의 기체 — 요구사항 ID 이름의 정리.

이 정리들이 증명하는 것은 `SituationModel`에 Lean으로 쓴 게임 모델의 성질이다. 게임이 그 모델대로 움직인다는 것은 증명하지
않는다.

다른 스펙은 이 모듈을 import하지 않는다. 영역이 달라도 요구사항 ID가 같을 수 있어 이름이 겹친다. 여기의 정리는
`SituationModel`에 요구사항 ID가 아닌 이름으로 있는 정리에서 증명한다.
-/
import SituationModel

open OrbitModel WarpModel SituationModel

/-- `R13-R2`: 불러온 기체의 부품이 하나라도 물에 잠겨 있으면, 착수를 다시 본 직후의 기체는 접지하지 않고 착수한 것이다. -/
theorem «R13-R2» : ∀ (isPacked isEasing : Bool) (parts : List PartContact) (c : Contact),
    (∃ p ∈ parts, p.water = true) →
      c.recheckSplashed true parts = ⟨false, true⟩ ∧
        c.recheck true isPacked isEasing parts = ⟨false, true⟩ :=
  fun _ _ parts c h => ⟨recheckSplashed_water parts c h, recheckSplashed_water parts _ h⟩

/-- `R13-R5`: 사다리에 매달리지 않은 기체가 어느 상황으로 판정되는 것은 그 상황의 조건이 성립하는 것과 같다. -/
theorem «R13-R5» : ∀ (x : Reading ℝ) (previous : Situation),
    let landed := x.contact.landed = true
    let splashed := x.contact.splashed = true
    let moved := 5 / 2 < x.surfaceSpeed ∧ x.isEasing = false ∧ x.isSpawning = false
    let airless := ¬landed ∧ ¬splashed ∧ x.pressure ≤ 0
    let inside := x.eccentricity < 1 ∧ ∀ soi, x.soi = some soi → x.apoapsisRadius < soi
    (judgeVessel none x previous = .prelaunch ↔ landed ∧ previous = .prelaunch ∧ ¬moved) ∧
      (judgeVessel none x previous = .landed ↔ landed ∧ (previous = .prelaunch → moved)) ∧
      (judgeVessel none x previous = .splashed ↔ ¬landed ∧ splashed) ∧
      (judgeVessel none x previous = .flying ↔ ¬landed ∧ ¬splashed ∧ 0 < x.pressure) ∧
      (judgeVessel none x previous = .subOrbital ↔
        airless ∧ inside ∧ x.periapsisAltitude < x.airTop.getD 0) ∧
      (judgeVessel none x previous = .orbiting ↔
        airless ∧ inside ∧ x.airTop.getD 0 ≤ x.periapsisAltitude) ∧
      (judgeVessel none x previous = .escaping ↔ airless ∧
        (1 ≤ x.eccentricity ∨ ∃ soi, x.soi = some soi ∧ soi ≤ x.apoapsisRadius)) := by
  intro x previous landed splashed moved airless inside
  have h := judge_eq_iff x previous
  refine ⟨h .prelaunch, h .landed, ?_, ?_, ?_, ?_, ?_⟩
  · exact (h .splashed).trans (by simp [Reading.Holds, landed, splashed])
  · exact (h .flying).trans (by simp [Reading.Holds, landed, splashed])
  · exact (h .subOrbital).trans (by
      simp [Reading.Holds, Reading.IsAirless, airless, inside, landed, splashed, and_assoc])
  · exact (h .orbiting).trans (by
      simp [Reading.Holds, Reading.IsAirless, airless, inside, landed, splashed, and_assoc])
  · exact (h .escaping).trans (by
      simp [Reading.Holds, Reading.IsAirless, airless, landed, splashed])

/-- `R13-R6`: 사다리에 매달리지 않은 기체는 발사 전이 아니게 되면, 그 뒤 몇 번을 판정해도 발사 전이 되지 않는다. -/
theorem «R13-R6» : ∀ (previous : Situation) (readings : List (Reading ℝ)), previous ≠ .prelaunch →
    readings.foldl (fun situation x => judgeVessel none x situation) previous ≠ .prelaunch :=
  fun _ readings h => foldl_judge_ne_prelaunch readings h

/-- `R13-R8`: 영향권에 끝이 있는 천체를 도는, 사다리에 매달리지 않고 땅이나 물에 있지 않으며 기압이 0보다 크지 않은 기체가 탈출로
판정되는 것은, 만남이 없을 때 궤도 구간이 탈출로 끝나거나 원점 반지름이 영향권 반지름과 같은 것과 같다. -/
theorem «R13-R8» : ∀ (x : Reading ℝ) (previous : Situation) (radius soi : ℝ) (el : Elements ℝ),
    x.contact.landed = false → x.contact.splashed = false → x.pressure ≤ 0 → x.soi = some soi →
    (judgeVessel none (x.withOrbit radius el) previous = .escaping ↔
      patchEnd False (some soi) el = .escape ∨ el.apoapsisRadius = soi) :=
  fun x previous radius soi el h1 h2 h3 hs =>
    judge_withOrbit_escaping_iff x previous radius soi el ⟨h1, h2, h3⟩ hs

/-- `R13-R10`: 천체와 함께 도는 좌표계에서 본 위치는 시각이 지나도 그대로이고 속도는 0이다. -/
theorem «R13-R10» : ∀ (spin : Spin ℝ) (radius : ℝ) (p : Place ℝ) (t later : ℝ),
    ((groundedState spin radius p later).inRotatingFrame spin.rate later).r =
        ((groundedState spin radius p t).inRotatingFrame spin.rate t).r ∧
      ((groundedState spin radius p t).inRotatingFrame spin.rate t).v = ⟨0, 0, 0⟩ :=
  fun spin radius p t later => by simp [groundedState_inRotatingFrame]

/-- `R13-R11`: 돌지 않는 좌표계에서 본 속도는 위치의 시간 미분이고, 그 크기는 자전 각속도, 천체 중심까지의 거리, 위도의
코사인을 곱한 것의 절댓값이다. -/
theorem «R13-R11» : ∀ (spin : Spin ℝ) (radius : ℝ) (p : Place ℝ) (t : ℝ),
    V3.HasDeriv (fun u => (groundedState spin radius p u).r) (groundedState spin radius p t).v t ∧
      (groundedState spin radius p t).v.norm =
        |spin.rate * (radius + p.altitude) * Real.cos (p.latitude * Real.pi / 180)| :=
  fun spin radius p t => ⟨groundedState_hasDeriv spin radius p t, groundedState_speed spin radius p t⟩

/-- `R13-R12`: 자전 한 주기가 지나면 돌지 않는 좌표계에서 본 위치와 속도가 처음과 같다. -/
theorem «R13-R12» : ∀ (period initialDegrees radius : ℝ) (p : Place ℝ) (t : ℝ), period ≠ 0 →
    groundedState (Spin.ofPeriod period initialDegrees) radius p (t + period) =
      groundedState (Spin.ofPeriod period initialDegrees) radius p t :=
  fun _ initial radius p t h => groundedState_add_period h initial radius p t

/-- `R13-R15`: 지형을 만드는 단계마다 표면을 스스로 말한 최고 높이보다 많이 올리지 않으면, 표면 반지름은 지형의 최고
반지름을 넘지 않는다. -/
theorem «R13-R15» : ∀ (radius : ℝ) (steps : List (TerrainStep ℝ)),
    (∀ step ∈ steps, step.change ≤ step.declared) →
    surfaceRadius radius steps ≤ highestRadius radius steps :=
  surfaceRadius_le_highestRadius

/-- `R13-R16`: 지형 아래로 내려가 제거되는 것은, 땅이나 물에 있지 않고 장면 시작의 붙들기가 끝났고 고도가 제거 한계보다
낮은 것과 같다. -/
theorem «R13-R16» : ∀ x : DepthCheck ℝ,
    x.burial ≠ .spared ↔ x.isLandedOrSplashed = false ∧ x.isHoldOver = true ∧
      ((x.terrain ≠ -1 ∧ x.altitude < x.terrain) ∨
        (x.terrain = -1 ∧ x.isLoaded = true ∧ x.altitude < -250) ∨
        (x.terrain = -1 ∧ x.isLoaded = false ∧ x.altitude < -(1 / 10))) := by
  intro x
  have ⟨h1, h2⟩ := lowest_eq x
  rw [burial_ne_spared_iff]
  by_cases h : x.terrain = -1
  · rw [h2 h]
    cases x.isLoaded <;> simp [h]
  · rw [h1 h]
    simp [h]

/-- `R13-R18`: 땅이나 물에 있는 기체는 고도와 지형의 높이와 상관없이 제거되지 않는다. -/
theorem «R13-R18» : ∀ x : DepthCheck ℝ, x.isLandedOrSplashed = true → x.burial = .spared := by
  intro x h
  by_contra hne
  have := (burial_ne_spared_iff x).mp hne
  simp [h] at this

/-- `R13-R20`: 불러오거나 내린 기체는, 활성 기체인지와 활성 기체까지의 거리가 그대로면 상황이 바뀌어도 되돌아가지 않는다. -/
theorem «R13-R20» : ∀ (isActive : Bool) (n later : Neighbor ℝ) (isLoaded : Bool),
    later.distance = n.distance → nextLoaded isActive n isLoaded ≠ isLoaded →
    nextLoaded isActive later (nextLoaded isActive n isLoaded) = nextLoaded isActive n isLoaded :=
  nextLoaded_stable

/-- `R13-R23`: 물리를 붙드는 조건이 하나라도 있으면, `R02`의 규칙이 물리로 바꿀 기체도 레일에 남는다. -/
theorem «R13-R23» : ∀ x : ReleaseCheck,
    (x.isSwitchHeld = true ∨ x.isLoaded = false ∨
      (x.frames < (if x.isLanded then 75 else 25) ∧ x.hasGroundPart = false) ∨
      ((x.isLanded = true ∨ x.isSplashed = true) ∧ x.usesRotatingFrame = false)) →
    (∀ n : Neighbor ℝ, heldMode x .rails (n.nextMode .rails) = .rails) ∧
      ∀ overrideOrbit railsWarp : Bool,
        heldMode x .rails (activeMode overrideOrbit railsWarp .rails) = .rails :=
  fun x h => ⟨fun _ => heldMode_rails x _ h, fun _ _ => heldMode_rails x _ h⟩

/-- `R13-R25`: 저장할 수 있는 것은 활성 기체가 부서졌거나, 저장을 막는 조건이 하나도 없는 것과 같다. -/
theorem «R13-R25» : ∀ x : SaveReading ℝ,
    x.block = none ↔ x.isDestroyed = true ∨
      (x.isOnLadder = false ∧ x.hasAnyOnLadder = false ∧ x.situation ≠ .flying ∧
        ¬(x.situation = .subOrbital ∧ x.distance < 500 ∧ x.distance ≠ -1) ∧
        ¬(x.isLandedOrSplashed = false ∧ 1 / 10 < x.geeForce) ∧
        ¬(x.isLandedOrSplashed = true ∧ 9 / 100 < x.surfaceSpeedSquared)) := by
  intro x
  rw [block_eq_none_iff]
  simp only [not_and, not_lt, not_not, ne_eq]
  have h : (x.situation = .subOrbital → 500 ≤ x.distance ∨ x.distance = -1) ↔
      (x.situation = .subOrbital → x.distance < 500 → x.distance = -1) :=
    imp_congr_right fun _ => by rw [← not_lt, ← imp_iff_not_or]
  rw [h]

/-- `R13-R32`: 저장에서 빠지는 것은, 기체를 먼저 더해진 것부터 어느 곳까지 보았을 때 그 안의 잔해이고 지우지 말라고 적히지 않은
기체 전부다. 나머지는 차례까지 그대로 남는다. -/
theorem «R13-R32» : ∀ (limit : Option ℕ) (vessels : List StoredVessel),
    ∃ older newer, vessels = older ++ newer ∧ savedVessels limit vessels =
      older.filter (fun v => v.isCommandable || v.isPersistent) ++ newer := by
  intro limit vessels
  obtain ⟨older, newer, h1, h2⟩ := savedVessels_split limit vessels
  refine ⟨older, newer, h1, h2.trans ?_⟩
  congr 2
  funext v
  cases hc : v.isCommandable <;> cases hp : v.isPersistent <;>
    simp [StoredVessel.isExpendable, hc, hp]

/-- `R13-R33`: 저장에 남는 기체의 수는, 상한이 없으면 전체이고, 상한이 있으면 전체와, 상한과 뺄 수 없는 기체의 수 가운데 큰 것,
이 둘 가운데 작은 것이다. -/
theorem «R13-R33» : ∀ vessels : List StoredVessel,
    (savedVessels none vessels).length = vessels.length ∧
      ∀ limit : ℕ, (savedVessels (some limit) vessels).length =
        min vessels.length
          (max limit (vessels.filter fun v => v.isCommandable || v.isPersistent).length) := by
  intro vessels
  refine ⟨rfl, fun limit => ?_⟩
  rw [savedVessels_length, List.countP_eq_length_filter]
  congr 4
  funext v
  cases hc : v.isCommandable <;> cases hp : v.isPersistent <;>
    simp [StoredVessel.isExpendable, hc, hp]
