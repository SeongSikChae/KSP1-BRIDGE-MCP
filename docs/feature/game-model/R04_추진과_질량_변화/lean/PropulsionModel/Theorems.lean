module

public import Mathlib.Tactic
public import PropulsionModel.Real
public import PropulsionModel.Intake
public import PropulsionModel.DualMode
public import PropulsionModel.Rcs
public import PropulsionModel.Calculator

/-! 다른 증명이 가져다 쓰는 정리. 요구사항 ID 이름의 정리는 `PropulsionRequirements`에 있다. -/

@[expose] public section

namespace PropulsionModel

open OrbitModel AeroModel

/-! ## `ℝ`에서 본 연산 -/

private theorem num_zero : @OfNat.ofNat ℝ 0 (wholeLiteral 0) = (0 : ℝ) := Nat.cast_zero
private theorem num_one : @OfNat.ofNat ℝ 1 (wholeLiteral 1) = (1 : ℝ) := Nat.cast_one
private theorem lt_iff (a b : ℝ) : OrderedNum.lt a b = true ↔ a < b := by simp [OrderedNum.lt]
private theorem lt_eq (a b : ℝ) : OrderedNum.lt a b = decide (a < b) := by
  rw [Bool.eq_iff_iff, lt_iff, decide_eq_true_iff]
private theorem isSame_iff (a b : ℝ) : isSame a b = true ↔ a = b := by
  unfold isSame
  rw [lt_eq, lt_eq, Bool.and_eq_true, Bool.not_eq_true', Bool.not_eq_true', decide_eq_false_iff_not,
    decide_eq_false_iff_not, not_lt, not_lt, le_antisymm_iff, and_comm]
private theorem greatest_eq (a b : ℝ) : greatest a b = max a b := by
  unfold greatest
  simp only [lt_iff]
  split_ifs with h
  · exact (max_eq_right h.le).symm
  · exact (max_eq_left (not_lt.1 h)).symm
private theorem least_eq (a b : ℝ) : least a b = min a b := by
  unfold least
  simp only [lt_iff]
  split_ifs with h
  · exact (min_eq_right h.le).symm
  · exact (min_eq_left (not_lt.1 h)).symm
private theorem clampUnit_eq (x : ℝ) : clampUnit x = max 0 (min 1 x) := by
  unfold clampUnit; rw [greatest_eq, least_eq, num_zero, num_one]
private theorem clampUnit_nonneg (x : ℝ) : 0 ≤ clampUnit x := by
  rw [clampUnit_eq]; exact le_max_left _ _
private theorem clampUnit_le_one (x : ℝ) : clampUnit x ≤ 1 := by
  rw [clampUnit_eq]; exact max_le zero_le_one (min_le_left _ _)
private theorem clampUnit_self {x : ℝ} (h0 : 0 ≤ x) (h1 : x ≤ 1) : clampUnit x = x := by
  rw [clampUnit_eq, min_eq_right h1, max_eq_right h0]
private theorem total_nil : total ([] : List ℝ) = 0 := num_zero
private theorem total_cons (a : ℝ) (rest : List ℝ) : total (a :: rest) = a + total rest := rfl

theorem standardGravity_eq : (standardGravity : ℝ) = 980665 / 100000 := by
  show (Num.ofNat 980665 / Num.ofNat (10 ^ 5) : ℝ) = _
  simp [Num.ofNat]
theorem standardGravity_pos : 0 < (standardGravity : ℝ) := by rw [standardGravity_eq]; norm_num
theorem settleGap_eq : (settleGap : ℝ) = 1 / 10000 := by
  show (Num.ofNat 1 / Num.ofNat (10 ^ 4) : ℝ) = _
  simp [Num.ofNat]
theorem rcsDeadZone_eq : (rcsDeadZone : ℝ) = 5 / 100 := by
  show (Num.ofNat 5 / Num.ofNat (10 ^ 2) : ℝ) = _
  simp [Num.ofNat]

/-! ## 스로틀 -/

theorem thrust_follows_throttle (e : Engine ℝ) (i : EngineInput ℝ) (s : EngineState ℝ)
    (pressure multiplier : ℝ) (hl : e.isThrottleLocked = false) (hn : e.lag = none)
    (hs : s.isIgnited = true) (hc : i.isControllable = true) (ho : i.independentThrottle = none)
    (h : e.isp i.pressure = e.isp pressure) :
    e.fullThrust i.pressure (e.throttleIn i s) multiplier =
      i.mainThrottle * i.limit * e.fullThrust pressure 1 multiplier := by
  have ht : e.throttleIn i s = i.mainThrottle * i.limit := by
    simp [Engine.throttleIn, nextThrottle, Engine.requestedThrottle, hl, hn, hs, hc, ho]
  rw [ht]; unfold Engine.fullThrust Engine.flow; rw [h]; ring

private theorem blend_gap (t r s : ℝ) : blend t r s - r = (1 - clampUnit s) * (t - r) := by
  unfold blend; ring

private theorem nextThrottle_some (k : ThrottleLag ℝ) (r dt t : ℝ) :
    nextThrottle (some k) r dt t = if |t - r| ≤ 1 / 10000 then r
      else if t < r then blend t r (k.rising * dt) else blend t r (k.falling * dt) := by
  show (if (!OrderedNum.lt settleGap |t - r|) = true then r
    else if OrderedNum.lt t r = true then _ else _) = _
  rw [settleGap_eq]
  simp only [lt_eq, Bool.not_eq_true', decide_eq_false_iff_not, not_lt, decide_eq_true_eq]

/-- 스로틀은 요구값 쪽으로만 가고 넘어가지 않는다. -/
theorem throttle_step (k : ThrottleLag ℝ) (r dt t : ℝ) :
    ∃ left, 0 ≤ left ∧ left ≤ 1 ∧ nextThrottle (some k) r dt t - r = left * (t - r) := by
  rw [nextThrottle_some]
  split_ifs
  · exact ⟨0, le_rfl, zero_le_one, by ring⟩
  · exact ⟨_, by linarith [clampUnit_le_one (k.rising * dt)],
      by linarith [clampUnit_nonneg (k.rising * dt)], blend_gap _ _ _⟩
  · exact ⟨_, by linarith [clampUnit_le_one (k.falling * dt)],
      by linarith [clampUnit_nonneg (k.falling * dt)], blend_gap _ _ _⟩

/-- 요구값이 `r`로 그대로인 `n`프레임 뒤의 스로틀. -/
noncomputable def throttleAfter (k : ThrottleLag ℝ) (r dt start : ℝ) : ℕ → ℝ
  | 0 => start
  | n + 1 => nextThrottle (some k) r dt (throttleAfter k r dt start n)

theorem throttle_within (k : ThrottleLag ℝ) (r dt start : ℝ) (n : ℕ) :
    ∃ left, 0 ≤ left ∧ left ≤ 1 ∧ throttleAfter k r dt start n - r = left * (start - r) := by
  induction n with
  | zero => exact ⟨1, zero_le_one, le_rfl, by simp [throttleAfter]⟩
  | succ n ih =>
    obtain ⟨a, a0, a1, ha⟩ := ih
    obtain ⟨b, b0, b1, hb⟩ := throttle_step k r dt (throttleAfter k r dt start n)
    exact ⟨b * a, mul_nonneg b0 a0, by nlinarith, by
      show nextThrottle _ _ _ _ - r = _
      rw [hb, ha]; ring⟩

theorem throttle_gap (k : ThrottleLag ℝ) (r dt start share : ℝ) (h0 : 0 ≤ share) (h1 : share ≤ 1)
    (hs : share = if start < r then k.rising * dt else k.falling * dt) (n : ℕ)
    (hn : ∀ m < n, 1 / 10000 < |throttleAfter k r dt start m - r|) :
    throttleAfter k r dt start n - r = (1 - share) ^ n * (start - r) := by
  induction n with
  | zero => simp [throttleAfter]
  | succ n ih =>
    have e := ih fun m hm => hn m (by omega)
    have g := hn n (by omega)
    show nextThrottle _ _ _ _ - r = _
    rw [nextThrottle_some, ite_eq_right (not_le.2 g)]
    have q0 : 0 ≤ (1 - share) ^ n := pow_nonneg (by linarith) n
    have same : throttleAfter k r dt start n < r ↔ start < r := by
      constructor
      · intro h
        by_contra hc
        have := mul_nonneg q0 (sub_nonneg.2 (not_lt.1 hc))
        linarith
      · intro h
        have := mul_nonneg q0 (sub_nonneg.2 h.le)
        rcases lt_trichotomy (throttleAfter k r dt start n) r with hl | he | hg
        · exact hl
        · rw [he, sub_self, abs_zero] at g; norm_num at g
        · nlinarith
    by_cases h : start < r
    · rw [ite_eq_left (same.2 h), blend_gap, e]
      rw [ite_eq_left h] at hs
      rw [← hs, clampUnit_self h0 h1]; ring
    · rw [ite_eq_right (mt same.1 h), blend_gap, e]
      rw [ite_eq_right h] at hs
      rw [← hs, clampUnit_self h0 h1]; ring

theorem throttle_settles (k : ThrottleLag ℝ) (r dt start : ℝ) (n : ℕ)
    (h : |throttleAfter k r dt start n - r| ≤ 1 / 10000) : throttleAfter k r dt start (n + 1) = r := by
  show nextThrottle _ _ _ _ = _
  rw [nextThrottle_some, ite_eq_left h]

theorem solid_booster (e : Engine ℝ) (h : e.IsSolidBooster) (i : EngineInput ℝ)
    (propellants : List (Propellant ℝ)) (s : EngineState ℝ) :
    (∀ mainThrottle isControllable, e.frame { i with mainThrottle, isControllable } propellants s =
      e.frame i propellants s) ∧
    e.shutDown s = s ∧ (e.frame i propellants s).state.isIgnited = s.isIgnited := by
  obtain ⟨hl, hc⟩ := h
  have hs : ∀ t : EngineState ℝ, e.shutDown t = t := fun t => by simp [Engine.shutDown, hc]
  refine ⟨fun m c => ?_, hs s, ?_⟩
  · have hr : e.requestedThrottle { i with mainThrottle := m, isControllable := c } s =
        e.requestedThrottle i s := by simp [Engine.requestedThrottle, hl]
    have ht : e.throttleIn { i with mainThrottle := m, isControllable := c } s = e.throttleIn i s := by
      simp only [Engine.throttleIn, hr]
    have hu : e.unitsIn { i with mainThrottle := m, isControllable := c } propellants s =
        e.unitsIn i propellants s := by simp only [Engine.unitsIn, ht]
    simp only [Engine.frame, hr, ht, hu]
  · have hf : ∀ t : EngineState ℝ, t.flameOut.isIgnited = t.isIgnited := fun _ => rfl
    unfold Engine.frame
    dsimp only
    split_ifs <;> simp [hf]

/-! ## 추진제 -/

theorem deprived_iff (threshold units : ℝ) (propellants : List (Propellant ℝ)) :
    isDeprived threshold units propellants = true ↔
      ∃ p ∈ propellants, p.available < units * p.ratio * threshold := by
  simp [isDeprived, lt_iff]

theorem flames_out_iff (e : Engine ℝ) (i : EngineInput ℝ) (propellants : List (Propellant ℝ))
    (s : EngineState ℝ) (hs : s.isIgnited = true)
    (hm : e.flameoutBar ≤ e.flowMultiplier i.airDensity i.mach) (hu : e.unitsIn i propellants s ≠ 0) :
    (e.frame i propellants s).state.isFlamedOut = true ↔
      ∃ p ∈ propellants, p.available < e.unitsIn i propellants s * p.ratio * e.ignitionThreshold := by
  rw [← deprived_iff]
  have h0 : isSame (e.unitsIn i propellants s) (@OfNat.ofNat ℝ 0 (wholeLiteral 0)) = false := by
    rw [num_zero, ← Bool.not_eq_true, isSame_iff]; exact hu
  unfold Engine.frame
  simp only [hs, h0, lt_eq, decide_eq_false (not_lt.2 hm)]
  by_cases h : isDeprived e.ignitionThreshold (e.unitsIn i propellants s) propellants = true
  · simp [h, EngineState.flameOut]
  · simp [h]

theorem thrust_without_flow (e : Engine ℝ) (i : EngineInput ℝ) (propellants : List (Propellant ℝ))
    (s : EngineState ℝ) (h : e.flowMultiplier i.airDensity i.mach < e.flameoutBar) :
    (e.frame i propellants s).thrust = 0 ∧
      (s.isIgnited = true → (e.frame i propellants s).state.isFlamedOut = true) := by
  unfold Engine.frame
  simp only [lt_eq, decide_eq_true h]
  cases s.isIgnited <;> simp [EngineState.flameOut, num_zero]

private theorem limitedShare_all (units : ℝ) (hu : 0 < units) (propellants : List (Propellant ℝ))
    (hr : ∀ p ∈ propellants, 0 < p.ratio) (ha : ∀ p ∈ propellants, units * p.ratio ≤ p.available) :
    (drawLimitedFrom units 1 propellants).share = 1 ∧ (drawLimitedFrom units 1 propellants).usedMass =
      total (propellants.map fun p => units * p.ratio * p.density) := by
  induction propellants with
  | nil => exact ⟨rfl, rfl⟩
  | cons p rest ih =>
    have hp := mul_pos hu (hr p List.mem_cons_self)
    have ht : p.received (units * p.ratio * 1) = units * p.ratio := by
      unfold Propellant.received; rw [least_eq, mul_one]
      exact min_eq_right (ha p List.mem_cons_self)
    have hd : units * p.ratio / (units * p.ratio) = 1 := div_self hp.ne'
    have i := ih (fun q hq => hr q (List.mem_cons_of_mem _ hq))
      fun q hq => ha q (List.mem_cons_of_mem _ hq)
    unfold drawLimitedFrom
    simp only [ht, hd, lt_eq, lt_irrefl, decide_false, Bool.false_and, Bool.false_eq_true, ite_false]
    exact ⟨i.1, by rw [i.2]; rfl⟩

private theorem averagedShare_all (units : ℝ) (hu : 0 < units) (propellants : List (Propellant ℝ))
    (hr : ∀ p ∈ propellants, 0 < p.ratio) (ha : ∀ p ∈ propellants, units * p.ratio ≤ p.available) :
    total ((propellants.map fun p => (p, p.received (units * p.ratio))).map
      fun e => e.2 / (units * e.1.ratio)) = propellants.length ∧
    total ((propellants.map fun p => (p, p.received (units * p.ratio))).map
      fun e => e.2 * e.1.density) = total (propellants.map fun p => units * p.ratio * p.density) := by
  induction propellants with
  | nil => exact ⟨by simp [total_nil], rfl⟩
  | cons p rest ih =>
    have hp := mul_pos hu (hr p List.mem_cons_self)
    have ht : p.received (units * p.ratio) = units * p.ratio := by
      unfold Propellant.received; rw [least_eq]; exact min_eq_right (ha p List.mem_cons_self)
    have i := ih (fun q hq => hr q (List.mem_cons_of_mem _ hq))
      fun q hq => ha q (List.mem_cons_of_mem _ hq)
    simp only [List.map_cons, total_cons, ht, div_self hp.ne', i.1, i.2, List.length_cons]
    exact ⟨by push_cast; ring, trivial⟩

/-- 추진제마다 필요한 양이 있으면 모두 받는다. -/
theorem draw_all (isLimitedByLeast : Bool) (units : ℝ) (hu : 0 < units)
    (propellants : List (Propellant ℝ)) (hn : propellants ≠ [])
    (hr : ∀ p ∈ propellants, 0 < p.ratio) (ha : ∀ p ∈ propellants, units * p.ratio ≤ p.available) :
    (draw isLimitedByLeast units propellants).share = 1 ∧
      (draw isLimitedByLeast units propellants).usedMass =
        total (propellants.map fun p => units * p.ratio * p.density) := by
  have one : clampUnit (1 : ℝ) = 1 := clampUnit_self zero_le_one le_rfl
  cases isLimitedByLeast
  · obtain ⟨a, b⟩ := averagedShare_all units hu propellants hr ha
    have hl : (propellants.length : ℝ) ≠ 0 := by
      simpa using hn
    simp only [draw, drawAveraged, Bool.false_eq_true, ite_false, a, b, and_true]
    show clampUnit ((propellants.length : ℝ) / (propellants.length : ℝ)) = 1
    rw [div_self hl, one]
  · obtain ⟨a, b⟩ := limitedShare_all units hu propellants hr ha
    simp only [draw, ite_true]
    rw [num_one, a, b]; exact ⟨one, rfl⟩

theorem draw_share_bounds (isLimitedByLeast : Bool) (units : ℝ) (propellants : List (Propellant ℝ)) :
    0 ≤ (draw isLimitedByLeast units propellants).share ∧
      (draw isLimitedByLeast units propellants).share ≤ 1 := by
  cases isLimitedByLeast <;> exact ⟨clampUnit_nonneg _, clampUnit_le_one _⟩

/-- 점화했고 유량 배수가 하한 이상이며 태우려는 추진제가 있는 엔진의 추력은, 추진제가 모자라면 0이고 아니면 모두 받을 때의 추력 × 받은 비율이다. -/
theorem thrust_by_share (e : Engine ℝ) (i : EngineInput ℝ) (propellants : List (Propellant ℝ))
    (s : EngineState ℝ) (hs : s.isIgnited = true)
    (hm : e.flameoutBar ≤ e.flowMultiplier i.airDensity i.mach) (hu : e.unitsIn i propellants s ≠ 0) :
    (e.frame i propellants s).thrust =
      if isDeprived e.ignitionThreshold (e.unitsIn i propellants s) propellants then 0
      else e.fullThrust i.pressure (e.throttleIn i s) (e.flowMultiplier i.airDensity i.mach) *
        (draw e.isLimitedByLeast (e.unitsIn i propellants s) propellants).share := by
  have h0 : isSame (e.unitsIn i propellants s) (@OfNat.ofNat ℝ 0 (wholeLiteral 0)) = false := by
    rw [num_zero, ← Bool.not_eq_true, isSame_iff]; exact hu
  unfold Engine.frame
  simp only [hs, h0, lt_eq, decide_eq_false (not_lt.2 hm)]
  by_cases h : isDeprived e.ignitionThreshold (e.unitsIn i propellants s) propellants = true
  · simp [h, num_zero]
  · simp [h]

/-! ## 흡기구 -/

theorem intake_closed (k : Intake ℝ) (resourceDensity capacity dt stored : ℝ) (i : IntakeInput ℝ)
    (h : i.isOpen = false ∨ i.isShielded = true ∨ i.isBlocked = true ∨
      i.hasOxygen = false ∨ i.pressure < k.leastPressure) :
    k.rate resourceDensity i = 0 ∧
      (0 ≤ stored → k.storedAfter resourceDensity capacity dt i stored ≤ stored) := by
  have hg : (i.isClear && k.hasUsableAir i) = false := by
    unfold IntakeInput.isClear Intake.hasUsableAir
    rcases h with h | h | h | h | h
    · simp [h]
    · simp [h]
    · simp [h]
    · simp [h]
    · simp [lt_eq, h]
  refine ⟨by unfold Intake.rate; simp [hg, num_zero], fun h0 => ?_⟩
  unfold Intake.storedAfter
  cases hc : i.isClear
  · simp
  · have hu : k.hasUsableAir i = false := by simpa [hc] using hg
    simpa [hu, num_zero] using h0

/-! ## 두 방식 엔진 -/

private theorem frame_ignited (e : Engine ℝ) (i : EngineInput ℝ) (propellants : List (Propellant ℝ))
    (s : EngineState ℝ) (h : s.isIgnited = false) :
    (e.frame i propellants s).state.isIgnited = false ∧ (e.frame i propellants s).thrust = 0 := by
  unfold Engine.frame; simp [h, num_zero]

private theorem mode_other_ne (m : Mode) : m.other ≠ m := by cases m <;> decide
private theorem mode_other_other (m : Mode) : m.other.other = m := by cases m <;> rfl

private theorem change_idle (d : DualEngine ℝ) (hd : ∀ m, (d.engine m).canShutDown = true)
    (s : DualState ℝ) :
    ((d.change s).engine (d.change s).mode.other).isIgnited = false := by
  unfold DualEngine.change
  simp only [mode_other_other, replace, ite_true]
  cases h : (s.engine s.mode).isIgnited
  · simp [h]
  · simp [Engine.shutDown, hd]

theorem dual_idle (d : DualEngine ℝ) (hd : ∀ m, (d.engine m).canShutDown = true)
    (events : List (DualEvent ℝ)) (s : DualState ℝ)
    (h : (s.engine s.mode.other).isIgnited = false) :
    ((events.foldl d.next s).engine (events.foldl d.next s).mode.other).isIgnited = false := by
  induction events generalizing s with
  | nil => exact h
  | cons event rest ih =>
    apply ih
    cases event with
    | frame i propellants => exact (frame_ignited _ i _ _ h).1
    | changeByHand => exact change_idle d hd s
    | setAutoSwitch b => exact h
    | activate => simpa [DualEngine.next, replace, mode_other_ne] using h
    | shutDown => simpa [DualEngine.next, replace, mode_other_ne] using h
    | check c i propellants =>
      unfold DualEngine.next
      dsimp only
      split_ifs
      · exact change_idle d hd s
      · exact h
    | follow m =>
      unfold DualEngine.next
      dsimp only
      split_ifs
      · exact change_idle d hd s
      · exact h

theorem dual_thrust (d : DualEngine ℝ) (hd : ∀ m, (d.engine m).canShutDown = true)
    (events : List (DualEvent ℝ)) (s : DualState ℝ)
    (h : (s.engine s.mode.other).isIgnited = false) (i : EngineInput ℝ)
    (propellants : Mode → List (Propellant ℝ)) :
    d.thrust i propellants (events.foldl d.next s) (events.foldl d.next s).mode.other = 0 :=
  (frame_ignited _ i _ _ (dual_idle d hd events s h)).2

/-! ## RCS -/

theorem rcs_dead_zone (r : Rcs ℝ) (i : RcsInput ℝ) (propellants : List (Propellant ℝ)) (input : ℝ)
    (h : input ≤ 5 / 100) : (r.nozzleFrame i propellants input).thrust = 0 ∧
      (r.nozzleFrame i propellants input).usedMass = 0 := by
  have hd : OrderedNum.lt rcsDeadZone input = false := by
    rw [rcsDeadZone_eq, lt_eq]; exact decide_eq_false (not_lt.2 h)
  unfold Rcs.nozzleFrame
  simp [hd, num_zero]

/-! ## 질량 -/

private theorem mass_cons (rest : ℝ) (p : Propellant ℝ) (others : List (Propellant ℝ)) :
    vesselMass rest (p :: others) = p.stored * p.density + vesselMass rest others := by
  simp only [vesselMass, List.map_cons, total_cons]; ring

private theorem limited_mass (rest units : ℝ) (propellants : List (Propellant ℝ)) (share : ℝ) :
    vesselMass rest (drawLimitedFrom units share propellants).remaining =
      vesselMass rest propellants - (drawLimitedFrom units share propellants).usedMass := by
  induction propellants generalizing share with
  | nil => simp [drawLimitedFrom, num_zero]
  | cons p others ih =>
    unfold drawLimitedFrom
    simp only [mass_cons, ih, Propellant.after]; ring

private theorem averaged_mass (rest units : ℝ) (propellants : List (Propellant ℝ)) :
    vesselMass rest (drawAveraged units propellants).remaining =
      vesselMass rest propellants - (drawAveraged units propellants).usedMass := by
  unfold drawAveraged
  dsimp only
  have hs : ∀ (p : Propellant ℝ) t, (p.after t).stored = p.stored - t := fun _ _ => rfl
  have hd : ∀ (p : Propellant ℝ) t, (p.after t).density = p.density := fun _ _ => rfl
  induction propellants with
  | nil => simp [total_nil]
  | cons p others ih =>
    simp only [List.map_cons, mass_cons, total_cons, ih, hs, hd]; ring

theorem draw_mass (rest : ℝ) (isLimitedByLeast : Bool) (units : ℝ)
    (propellants : List (Propellant ℝ)) :
    vesselMass rest (draw isLimitedByLeast units propellants).remaining =
      vesselMass rest propellants - (draw isLimitedByLeast units propellants).usedMass := by
  cases isLimitedByLeast
  · exact averaged_mass rest units propellants
  · exact limited_mass rest units propellants _

theorem engine_mass (rest : ℝ) (e : Engine ℝ) (i : EngineInput ℝ) (propellants : List (Propellant ℝ))
    (s : EngineState ℝ) : vesselMass rest (e.frame i propellants s).propellants =
      vesselMass rest propellants - (e.frame i propellants s).usedMass := by
  unfold Engine.frame
  dsimp only
  split_ifs <;> first | exact draw_mass _ _ _ _ | simp [num_zero]

theorem nozzle_mass (rest : ℝ) (r : Rcs ℝ) (i : RcsInput ℝ) (propellants : List (Propellant ℝ))
    (input : ℝ) : vesselMass rest (r.nozzleFrame i propellants input).propellants =
      vesselMass rest propellants - (r.nozzleFrame i propellants input).usedMass := by
  unfold Rcs.nozzleFrame
  dsimp only
  split_ifs
  · simp [num_zero]
  · exact averaged_mass _ _ _

theorem rcs_mass (rest : ℝ) (r : Rcs ℝ) (i : RcsInput ℝ) (propellants : List (Propellant ℝ)) :
    vesselMass rest (r.frame i propellants).propellants =
      vesselMass rest propellants - (r.frame i propellants).usedMass := by
  unfold Rcs.frame
  induction r.nozzles generalizing propellants with
  | nil => simp [Rcs.frameFrom, num_zero]
  | cons n others ih =>
    unfold Rcs.frameFrom
    simp only [ih, nozzle_mass]; ring

/-- 점화했고 유량 배수가 하한 이상이며 태우려는 추진제가 있는 엔진은, 추진제가 모두 비추력에 들고 넉넉하면 한
프레임에 쓴 질량이 소모량 × 프레임의 길이다. -/
theorem engine_used_mass (e : Engine ℝ) (i : EngineInput ℝ) (propellants : List (Propellant ℝ))
    (s : EngineState ℝ) (hs : s.isIgnited = true)
    (hm : e.flameoutBar ≤ e.flowMultiplier i.airDensity i.mach) (hu : 0 < e.unitsIn i propellants s)
    (ht : e.ignitionThreshold ≤ 1) (hc : ∀ p ∈ propellants, p.countsForIsp = true)
    (hd : 0 < mixtureDensity propellants) (hr : ∀ p ∈ propellants, 0 < p.ratio)
    (ha : ∀ p ∈ propellants, e.unitsIn i propellants s * p.ratio ≤ p.available) :
    (e.frame i propellants s).usedMass =
      e.flow (e.throttleIn i s) (e.flowMultiplier i.airDensity i.mach) * i.dt := by
  have h0 : isSame (e.unitsIn i propellants s) (@OfNat.ofNat ℝ 0 (wholeLiteral 0)) = false := by
    rw [num_zero, ← Bool.not_eq_true, isSame_iff]; exact hu.ne'
  have hp : isDeprived e.ignitionThreshold (e.unitsIn i propellants s) propellants = false := by
    rw [← Bool.not_eq_true, deprived_iff]
    rintro ⟨p, hp, h⟩
    have := mul_le_of_le_one_right (mul_pos hu (hr p hp)).le ht
    linarith [ha p hp]
  have hn : propellants ≠ [] := by
    rintro rfl; simp [mixtureDensity, total_nil] at hd
  have hsum : ∀ (units : ℝ) (l : List (Propellant ℝ)), (∀ p ∈ l, p.countsForIsp = true) →
      total (l.map fun p => units * p.ratio * p.density) = units * mixtureDensity l := by
    intro units l
    unfold mixtureDensity
    induction l with
    | nil => intro _; simp [total_nil]
    | cons p others ih =>
      intro h
      simp only [List.map_cons, total_cons, h p List.mem_cons_self, ite_true,
        ih fun q hq => h q (List.mem_cons_of_mem _ hq)]
      ring
  have hmass : (e.frame i propellants s).usedMass =
      (draw e.isLimitedByLeast (e.unitsIn i propellants s) propellants).usedMass := by
    unfold Engine.frame
    simp [hs, h0, lt_eq, decide_eq_false (not_lt.2 hm), hp]
  rw [hmass, (draw_all _ _ hu propellants hn hr ha).2, hsum _ _ hc]
  unfold Engine.unitsIn mixtureUnits
  simp only [num_zero, lt_iff, hd, ite_true]
  exact div_mul_cancel₀ _ hd.ne'

/-! ## 속도 변화와 연소 시간 -/

private theorem exhaust_pos {isp : ℝ} (h : 0 < isp) : 0 < isp * standardGravity :=
  mul_pos h standardGravity_pos

private theorem deltaV_eq (isp a b : ℝ) :
    deltaV isp a b = isp * standardGravity * Real.log (a / b) := rfl

private theorem component_gain (mass flow thrust c T : ℝ) (f : ℝ → ℝ) (hT : 0 ≤ T)
    (isp : ℝ) (hf : 0 ≤ flow) (hm : 0 < massAfter mass flow T)
    (hi : thrust = flow * (isp * standardGravity))
    (h : ∀ t ∈ Set.Icc 0 T, HasDerivWithinAt f (thrust / massAfter mass flow t * c) (Set.Icc 0 T) t) :
    f T - f 0 = deltaV isp mass (massAfter mass flow T) * c := by
  have pos : ∀ t ∈ Set.Icc 0 T, 0 < mass - flow * t := fun t ht => by
    have := mul_le_mul_of_nonneg_left ht.2 hf
    unfold massAfter at hm; linarith
  let k : ℝ → ℝ := fun t => f t + isp * standardGravity * c * Real.log (mass - flow * t)
  have dk : ∀ t ∈ Set.Icc 0 T, HasDerivWithinAt k 0 (Set.Icc 0 T) t := fun t ht => by
    have hp := pos t ht
    have d1 : HasDerivAt (fun u => mass - flow * u) (-flow) t := by
      simpa using ((hasDerivAt_id t).const_mul flow).const_sub mass
    have d2 := ((d1.log hp.ne').const_mul (isp * standardGravity * c)).hasDerivWithinAt
      (s := Set.Icc 0 T)
    have d3 := (h t ht).add d2
    convert d3 using 1
    rw [hi]; unfold massAfter; field_simp; ring
  have hk := constant_of_has_deriv_right_zero
    (fun t ht => (dk t ht).continuousWithinAt)
    (fun t ht => ((dk t ⟨ht.1, ht.2.le⟩).mono_of_mem_nhdsWithin
      (Icc_mem_nhdsGE_of_mem ht))) T ⟨hT, le_rfl⟩
  have m0 := pos 0 ⟨le_rfl, hT⟩
  have m1 := pos T ⟨hT, le_rfl⟩
  rw [deltaV_eq]
  unfold massAfter
  simp only [mul_zero, sub_zero] at m0
  rw [Real.log_div m0.ne' m1.ne']
  simp only [k, mul_zero, sub_zero] at hk
  linarith

theorem velocity_gain (mass flow thrust isp duration : ℝ) (direction : V3 ℝ) (velocity : ℝ → V3 ℝ)
    (hd : 0 ≤ duration) (hf : 0 ≤ flow) (hm : 0 < massAfter mass flow duration)
    (hi : thrust = flow * (isp * standardGravity))
    (h : IsBurn mass flow thrust direction duration velocity) :
    velocity duration - velocity 0 =
      deltaV isp mass (massAfter mass flow duration) • direction := by
  have hx := component_gain mass flow thrust direction.x duration _ hd isp hf hm hi
    fun t ht => (h t ht).1
  have hy := component_gain mass flow thrust direction.y duration _ hd isp hf hm hi
    fun t ht => (h t ht).2.1
  have hz := component_gain mass flow thrust direction.z duration _ hd isp hf hm hi
    fun t ht => (h t ht).2.2
  show (⟨_, _, _⟩ : V3 ℝ) = ⟨_, _, _⟩
  rw [hx, hy, hz]

private theorem massAfterDeltaV_eq (isp start dv : ℝ) :
    massAfterDeltaV isp start dv = start / Real.exp (dv / (isp * standardGravity)) := rfl

/-- 속도 변화 `dv`를 얻은 시각은 `burnTime` 하나뿐이다. -/
theorem burn_time_iff (thrust isp start dv time : ℝ) (ht : 0 < thrust) (hi : 0 < isp)
    (hs : 0 < start) (hm : 0 < massAfter start (flowFor thrust isp) time) :
    deltaV isp start (massAfter start (flowFor thrust isp) time) = dv ↔
      time = burnTime thrust isp start dv := by
  have hu := exhaust_pos hi
  have hf : 0 < flowFor thrust isp := div_pos ht hu
  have hE := Real.exp_pos (dv / (isp * standardGravity))
  have key : deltaV isp start (massAfter start (flowFor thrust isp) time) = dv ↔
      massAfter start (flowFor thrust isp) time = massAfterDeltaV isp start dv := by
    rw [deltaV_eq, massAfterDeltaV_eq, mul_comm, ← eq_div_iff hu.ne',
      ← Real.exp_eq_exp, Real.exp_log (div_pos hs hm), div_eq_iff hm.ne', eq_div_iff hE.ne']
    constructor <;> intro h <;> linarith
  rw [key]; unfold burnTime
  rw [eq_div_iff hf.ne']; unfold massAfter
  constructor <;> intro h <;> linarith

theorem burn_time_eq (thrust isp start dv : ℝ) : burnTime thrust isp start dv =
    start * (1 - Real.exp (-(dv / (isp * standardGravity)))) / flowFor thrust isp := by
  unfold burnTime
  rw [massAfterDeltaV_eq, Real.exp_neg]; ring

theorem burn_time_positive (thrust isp start dv : ℝ) (ht : 0 < thrust) (hi : 0 < isp)
    (hs : 0 < start) (hv : 0 < dv) : 0 < burnTime thrust isp start dv ∧
      0 < massAfter start (flowFor thrust isp) (burnTime thrust isp start dv) := by
  have hu := exhaust_pos hi
  have hf : 0 < flowFor thrust isp := div_pos ht hu
  have h1 : 1 < Real.exp (dv / (isp * standardGravity)) := Real.one_lt_exp_iff.2 (div_pos hv hu)
  have hm : 0 < massAfterDeltaV isp start dv := div_pos hs (Real.exp_pos _)
  constructor
  · refine div_pos (sub_pos.2 ?_) hf
    exact div_lt_self hs h1
  · unfold massAfter burnTime
    rw [mul_div_cancel₀ _ hf.ne']; linarith

/-! ## Δv 계산기 -/

@[simp] private theorem smul_x (c : ℝ) (b : V3 ℝ) : (c • b).x = c * b.x := rfl
@[simp] private theorem smul_y (c : ℝ) (b : V3 ℝ) : (c • b).y = c * b.y := rfl
@[simp] private theorem smul_z (c : ℝ) (b : V3 ℝ) : (c • b).z = c * b.z := rfl

private theorem smul_smul_vec (a b : ℝ) (v : V3 ℝ) : a • (b • v) = (a * b) • v := by
  show (⟨_, _, _⟩ : V3 ℝ) = ⟨_, _, _⟩
  simp only [smul_x, smul_y, smul_z, mul_assoc]

private theorem norm_along {c : ℝ} (hc : 0 ≤ c) {d : V3 ℝ} (hd : d.norm = 1) : (c • d).norm = c := by
  have e : (c • d).dot (c • d) = c * c * d.dot d := by
    simp only [V3.dot, smul_x, smul_y, smul_z]; ring
  show Real.sqrt _ = c
  rw [e, Real.sqrt_mul (mul_self_nonneg c), Real.sqrt_mul_self hc]
  have : Real.sqrt (d.dot d) = 1 := hd
  rw [this, mul_one]

private theorem sum_along (d : V3 ℝ) (scales : List ℝ) :
    sumVectors (scales.map fun c => c • d) = total scales • d := by
  induction scales with
  | nil =>
    show zeroVector = (_ • d : V3 ℝ)
    rw [total_nil]
    show (⟨_, _, _⟩ : V3 ℝ) = ⟨_, _, _⟩
    simp [num_zero]
  | cons c rest ih =>
    show c • d + sumVectors (rest.map fun c => c • d) = _
    rw [ih, total_cons]
    show (⟨_, _, _⟩ : V3 ℝ) = ⟨_, _, _⟩
    simp only [smul_x, smul_y, smul_z, add_mul]

/-- 모든 엔진이 추력을 내고 한 방향으로만 분사한다. -/
def IsParallel (direction : V3 ℝ) (engines : List (CalculatorEngine ℝ)) : Prop :=
  direction.norm = 1 ∧ engines ≠ [] ∧ ∀ e ∈ engines, e.direction = direction ∧ 0 < e.thrust ∧ 0 < e.isp

private theorem total_pos {β : Type} (f : β → ℝ) (l : List β) (hn : l ≠ []) (h : ∀ x ∈ l, 0 < f x) :
    0 < total (l.map f) := by
  have nonneg : ∀ l : List β, (∀ x ∈ l, 0 < f x) → 0 ≤ total (l.map f) := by
    intro l
    induction l with
    | nil => intro _; simp [total_nil]
    | cons x rest ih =>
      intro h
      simp only [List.map_cons, total_cons]
      linarith [h x List.mem_cons_self, ih fun y hy => h y (List.mem_cons_of_mem _ hy)]
  cases l with
  | nil => exact absurd rfl hn
  | cons x rest =>
    simp only [List.map_cons, total_cons]
    linarith [h x List.mem_cons_self, nonneg rest fun y hy => h y (List.mem_cons_of_mem _ hy)]

private theorem total_scaled {β : Type} (f : β → ℝ) (c : ℝ) (l : List β) :
    total (l.map fun x => f x / c) = total (l.map f) / c := by
  induction l with
  | nil => simp [total_nil]
  | cons x rest ih => simp only [List.map_cons, total_cons, ih]; ring

private theorem thrustVector_parallel {d : V3 ℝ} {engines : List (CalculatorEngine ℝ)}
    (h : IsParallel d engines) : thrustVector engines = thrustSum engines • d := by
  unfold thrustVector thrustSum
  rw [← sum_along, List.map_map]
  congr 1
  exact List.map_congr_left fun e he => by simp [(h.2.2 e he).1]

private theorem thrustSum_pos {d : V3 ℝ} {engines : List (CalculatorEngine ℝ)}
    (h : IsParallel d engines) : 0 < thrustSum engines :=
  total_pos _ _ h.2.1 fun e he => (h.2.2 e he).2.1

theorem combined_isp_same (isp : ℝ) (d : V3 ℝ) (engines : List (CalculatorEngine ℝ))
    (h : IsParallel d engines) (hs : ∀ e ∈ engines, e.isp = isp) : combinedIsp engines = isp := by
  have hp := thrustSum_pos h
  cases engines with
  | nil => exact absurd rfl h.2.1
  | cons first rest =>
    show (if _ then _ else _) = _
    split_ifs
    · exact hs first List.mem_cons_self
    · have e : (first :: rest).map (fun e => e.thrust / e.isp) =
          (first :: rest).map fun e => e.thrust / isp :=
        List.map_congr_left fun e he => by rw [hs e he]
      rw [e, total_scaled, div_div_eq_mul_div, mul_comm]
      exact mul_div_cancel_right₀ _ hp.ne'

theorem segment_deltaV (isp : ℝ) (hi : 0 < isp) (d : V3 ℝ) (start : ℝ) (s : Segment ℝ)
    (h : IsParallel d s.engines) (hs : ∀ e ∈ s.engines, e.isp = isp) (h0 : 0 < s.endMass)
    (h1 : s.endMass ≤ start) : segmentDeltaV start s = deltaV isp start s.endMass := by
  have hp := thrustSum_pos h
  unfold segmentDeltaV
  simp only [num_zero, lt_iff, hp, ite_true]
  rw [combined_isp_same isp d _ h hs, thrustVector_parallel h, smul_smul_vec,
    div_mul_cancel₀ _ hp.ne']
  refine norm_along ?_ h.1
  rw [deltaV_eq]
  exact mul_nonneg (exhaust_pos hi).le (Real.log_nonneg ((one_le_div h0).2 h1))

/-- 비추력이 같고 추력이 나란하면 계산기의 구간을 나누는 법은 결과를 바꾸지 않는다. -/
theorem stage_deltaV (isp : ℝ) (hi : 0 < isp) (d : V3 ℝ) (segments : List (Segment ℝ)) (start : ℝ)
    (h0 : 0 < start) (hs : ∀ s ∈ segments, IsParallel d s.engines ∧ (∀ e ∈ s.engines, e.isp = isp) ∧
      0 < s.endMass) (hm : (start :: segments.map (·.endMass)).IsChain (· ≥ ·)) :
    stageDeltaV start segments = deltaV isp start (massAtEnd start segments) := by
  induction segments generalizing start with
  | nil =>
    show (_ : ℝ) = _
    rw [deltaV_eq]; unfold massAtEnd stageDeltaV
    rw [div_self h0.ne', Real.log_one, mul_zero, num_zero]
  | cons s rest ih =>
    obtain ⟨hp, he, hq⟩ := hs s List.mem_cons_self
    simp only [List.map_cons, List.isChain_cons_cons] at hm
    unfold stageDeltaV massAtEnd
    rw [segment_deltaV isp hi d start s hp he hq hm.1,
      ih s.endMass hq (fun t ht => hs t (List.mem_cons_of_mem _ ht)) hm.2]
    have hend : 0 < massAtEnd s.endMass rest := by
      clear ih hm
      induction rest generalizing s with
      | nil => exact hq
      | cons t others jh =>
        obtain ⟨a, b, c⟩ := hs t (List.mem_cons_of_mem _ List.mem_cons_self)
        exact jh t (fun u hu => by
          rcases List.mem_cons.1 hu with rfl | hu
          · exact ⟨a, b, c⟩
          · exact hs u (List.mem_cons_of_mem _ (List.mem_cons_of_mem _ hu))) a b c
    simp only [deltaV_eq]
    rw [Real.log_div h0.ne' hq.ne', Real.log_div hq.ne' hend.ne', Real.log_div h0.ne' hend.ne']
    ring

private theorem efficiency_parallel {d : V3 ℝ} {engines : List (CalculatorEngine ℝ)}
    (h : IsParallel d engines) : exhaustEfficiency engines = 1 := by
  have hf : (engines.filter fun e => OrderedNum.lt (@OfNat.ofNat ℝ 0 (wholeLiteral 0)) e.thrust) =
      engines := by
    rw [List.filter_eq_self]
    intro e he; rw [num_zero, lt_iff]; exact (h.2.2 e he).2.1
  have hv : engines.map (fun e => (e.isp * standardGravity) • e.direction) =
      (engines.map fun e => e.isp * standardGravity).map fun c => c • d := by
    rw [List.map_map]; exact List.map_congr_left fun e he => by simp [(h.2.2 e he).1]
  have hs : ((engines.map fun e => e.isp * standardGravity).map fun c => c • d).map V3.norm =
      engines.map fun e => e.isp * standardGravity := by
    rw [List.map_map, List.map_map]
    exact List.map_congr_left fun e he => norm_along (exhaust_pos (h.2.2 e he).2.2).le h.1
  have hp : 0 < total (engines.map fun e => e.isp * standardGravity) :=
    total_pos _ _ h.2.1 fun e he => exhaust_pos (h.2.2 e he).2.2
  unfold exhaustEfficiency
  dsimp only
  rw [hf, hv, hs, num_zero, ite_eq_left ((lt_iff _ _).2 hp), sum_along, norm_along hp.le h.1, div_self hp.ne']

private theorem flowSum_pos {d : V3 ℝ} {engines : List (CalculatorEngine ℝ)}
    (h : IsParallel d engines) : 0 < flowSum engines :=
  total_pos _ _ h.2.1 fun e he => div_pos (h.2.2 e he).2.1 (exhaust_pos (h.2.2 e he).2.2)

/-- 진공 비추력이 서로 다른 엔진이 섞이면, 합친 비추력은 추력의 합과 소모량의 합이 정하는 비추력이다. -/
theorem combined_isp_mixed (first : CalculatorEngine ℝ) (rest : List (CalculatorEngine ℝ))
    (h : ∃ e ∈ rest, e.vacuumIsp ≠ first.vacuumIsp) :
    combinedIsp (first :: rest) =
      thrustSum (first :: rest) / (flowSum (first :: rest) * standardGravity) := by
  have hg := standardGravity_pos
  have hn : (rest.all fun e => isSame e.vacuumIsp first.vacuumIsp) = false := by
    rw [← Bool.not_eq_true, List.all_eq_true]
    obtain ⟨e, he, hne⟩ := h
    exact fun hall => hne ((isSame_iff _ _).1 (hall e he))
  have hf : flowSum (first :: rest) =
      total ((first :: rest).map fun e => e.thrust / e.isp) / standardGravity := by
    rw [← total_scaled]; unfold flowSum flowFor
    congr 1; exact List.map_congr_left fun e _ => by rw [div_div]
  show (if _ then _ else _) = _
  rw [ite_eq_right (by simp [hn]), hf, div_mul_cancel₀ _ hg.ne']

/-- 추력이 나란하고 계산기가 합친 비추력이 실제 소모량과 맞으면, 계산기가 말하는 시간은 그 속도 변화를 얻는
시간보다 길지 않다. -/
theorem calculator_time_le (d : V3 ℝ) (usesVacuumValues : Bool)
    (engines : List (CalculatorEngine ℝ)) (start dv time : ℝ)
    (h : IsParallel d engines)
    (hc : combinedIsp engines = thrustSum engines / (flowSum engines * standardGravity))
    (hs : 0 < start) (hv : 0 < dv) (hm : 0 < massAfter start (flowSum engines) time)
    (ht : deltaV (thrustSum engines / (flowSum engines * standardGravity)) start
      (massAfter start (flowSum engines) time) = dv) :
    calculatorBurnTime usesVacuumValues engines start dv ≤ time := by
  have hg := standardGravity_pos
  have hT := thrustSum_pos h
  have hF := flowSum_pos h
  set isp := thrustSum engines / (flowSum engines * standardGravity) with hispdef
  have hi : 0 < isp := div_pos hT (mul_pos hF hg)
  have hu := exhaust_pos hi
  have hflow : flowSum engines = flowFor (thrustSum engines) isp := by
    unfold flowFor; rw [hispdef]; field_simp
  rw [hflow] at ht hm
  rw [(burn_time_iff _ _ _ _ _ hT hi hs hm).1 ht]
  have hn : (thrustVector engines).norm = thrustSum engines := by
    rw [thrustVector_parallel h, norm_along hT.le h.1]
  set x := dv / (isp * standardGravity) with hx
  have hx0 : 0 < x := div_pos hv hu
  have hdv : dv = x * (isp * standardGravity) := by rw [hx, div_mul_cancel₀ _ hu.ne']
  have hE := Real.exp_pos x
  have hh := Real.exp_pos (x / 2)
  have hsq : Real.exp x = Real.exp (x / 2) * Real.exp (x / 2) := by
    rw [← Real.exp_add]; congr 1; ring
  have heff : (if usesVacuumValues then exhaustEfficiency engines else (1 : ℝ)) = 1 := by
    cases usesVacuumValues
    · rfl
    · exact efficiency_parallel h
  have hfin : dv / standardGravity / combinedIsp engines /
      (if usesVacuumValues then exhaustEfficiency engines else (1 : ℝ)) = x := by
    rw [heff, hc, div_one, div_div, mul_comm standardGravity]
  have hroot : Real.sqrt (thrustSum engines / start * (thrustSum engines / (start / Real.exp x))) =
      thrustSum engines / start * Real.exp (x / 2) := by
    rw [show thrustSum engines / start * (thrustSum engines / (start / Real.exp x)) =
      (thrustSum engines / start * Real.exp (x / 2)) * (thrustSum engines / start * Real.exp (x / 2))
      by rw [hsq]; field_simp]
    exact Real.sqrt_mul_self (mul_pos (div_pos hT hs) hh).le
  have hcalc : calculatorBurnTime usesVacuumValues engines start dv =
      dv / (thrustSum engines / start * Real.exp (x / 2)) := by
    unfold calculatorBurnTime
    rw [num_one]
    show dv / Real.sqrt ((thrustVector engines).norm / start * ((thrustVector engines).norm /
      (start / Real.exp (dv / standardGravity / combinedIsp engines /
        (if usesVacuumValues then exhaustEfficiency engines else (1 : ℝ)))))) = _
    rw [hfin, hn, hroot]
  have hexact : burnTime (thrustSum engines) isp start dv =
      (start - start / Real.exp x) / (thrustSum engines / (isp * standardGravity)) := rfl
  have hsinh := Real.self_le_sinh_iff.2 (by linarith : 0 ≤ x / 2)
  rw [Real.sinh_eq, Real.exp_neg] at hsinh
  have hmain : x * Real.exp (x / 2) ≤ Real.exp x - 1 := by
    have := mul_le_mul_of_nonneg_right hsinh hh.le
    have e : (Real.exp (x / 2) - (Real.exp (x / 2))⁻¹) / 2 * Real.exp (x / 2) =
        (Real.exp x - 1) / 2 := by rw [hsq]; field_simp
    rw [e] at this; linarith
  rw [hcalc, hexact]
  have l : dv / (thrustSum engines / start * Real.exp (x / 2)) =
      start * (isp * standardGravity) / (thrustSum engines * Real.exp x) * (x * Real.exp (x / 2)) := by
    rw [hdv, hsq]; field_simp
  have r : (start - start / Real.exp x) / (thrustSum engines / (isp * standardGravity)) =
      start * (isp * standardGravity) / (thrustSum engines * Real.exp x) * (Real.exp x - 1) := by
    field_simp
  rw [l, r]
  exact mul_le_mul_of_nonneg_left hmain (by positivity)

end PropulsionModel
