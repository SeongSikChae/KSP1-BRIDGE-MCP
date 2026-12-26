/-
R02 물리 상태와 시간 가속 — 요구사항 ID 이름의 정리.

이 정리들이 증명하는 것은 `WarpModel`에 Lean으로 쓴 게임 모델의 성질이다. 게임이 그 모델대로 움직인다는 것은
증명하지 않는다.

다른 스펙은 이 모듈을 import하지 않는다. 영역이 달라도 요구사항 ID가 같을 수 있어 이름이 겹친다. 다른 스펙이 가져다 쓰는
정리는 `WarpModel`의 `Theorems`·`TimingTheorems`에 요구사항 ID가 아닌 이름으로 있다.
-/
import WarpModel

open WarpModel

/-- `R02-R1`: 레일에서 같은 천체에 머무는 동안은 몇 번 갱신해도 궤도 요소가 그대로이고 위치·속도는 그 요소와 마지막
시각만으로 정해진다. 물리 상태의 갱신은 위치·속도를 물리 엔진의 것으로 두고 요소를 거기서 다시 구한다. -/
theorem «R02-R1» : ∀ {Elements Motion Time : Type} (evaluate : Elements → Time → Motion)
    (fit : Motion → Time → Elements) (s : Tracked Elements Motion) (simulated : Motion)
    (times : List Time) (last : Time),
    (∀ t, s.update evaluate fit .rails simulated t = s.coast evaluate [t]) ∧
    (s.coast evaluate (times ++ [last])).elements = s.elements ∧
    (s.coast evaluate (times ++ [last])).motion = evaluate s.elements last ∧
    (s.update evaluate fit .physics simulated last).motion = simulated ∧
    (s.update evaluate fit .physics simulated last).elements = fit simulated last :=
  fun evaluate _ s _ times last => ⟨fun _ => rfl, s.coast_elements evaluate _,
    s.coast_motion evaluate times last, rfl, rfl⟩

/-- `R02-R4`: 배율을 묶는 조건이 하나라도 있으면 어느 단을 요청해도 1배다. -/
theorem «R02-R4» : ∀ {α : Type} [NatCast α] [Add α] [Sub α] [Mul α] [Div α] [LT α] [DecidableEq α]
    (f : WarpInput α) (requested : Nat), f.Blocked →
    railsRates.getD (f.allowedStep requested) 0 = 1 := by
  intro α _ _ _ _ _ _ _ f requested h
  rw [f.allowedStep_blocked requested h]; rfl

/-- `R02-R5`: 떠 있는 기체에 묶는 조건이 없고, 요청한 단으로 한 프레임을 지난 뒤 대기 밖이며 고도 0 이상이고,
근지점이 대기와 지형보다 250 m 넘게 높고, 구간의 끝이 가깝지 않으면 요청한 단이 그대로 허용된다. -/
theorem «R02-R5» : ∀ {α : Type} [NatCast α] [Add α] [Sub α] [Mul α] [Div α] [LT α] [DecidableEq α]
    (f : WarpInput α) (requested : Nat), ¬ f.Blocked → f.landedOrSplashed = false →
    ¬ f.Descends requested → f.ClearPeriapsis → ¬ f.TransitionNear →
    f.allowedStep requested = requested :=
  fun f requested => f.allowedStep_clear requested

/-- `R02-R6`: 떠 있는 기체에 묶는 조건이 없고 근지점이 그만큼 높지 않으며 구간의 끝이 가깝지 않으면, 허용되는 단은 0이거나
한 프레임을 지난 뒤의 고도가 그 단에 필요한 고도 이상인 단이다. 그보다 높고 요청한 단 이하인 단은 모두 한 프레임을
지난 뒤 대기 안이거나 고도 0 아래이거나 필요한 고도보다 낮다. -/
theorem «R02-R6» : ∀ {α : Type} [NatCast α] [Add α] [Sub α] [Mul α] [Div α] [LT α] [DecidableEq α]
    (f : WarpInput α) (requested : Nat), ¬ f.Blocked → f.landedOrSplashed = false →
    ¬ f.ClearPeriapsis → ¬ f.TransitionNear →
    f.allowedStep requested ≤ requested ∧
      (f.allowedStep requested ≠ 0 → ¬ f.BelowLimit (f.allowedStep requested)) ∧
      ∀ i, f.allowedStep requested < i → i ≤ requested → f.Descends i ∨ f.BelowLimit i :=
  fun f requested => f.allowedStep_low requested

/-- `R02-R7`: 구간의 끝이 가까우면 어느 단을 요청해도 50배를 넘지 않는다. -/
theorem «R02-R7» : ∀ {α : Type} [NatCast α] [Add α] [Sub α] [Mul α] [Div α] [LT α] [DecidableEq α]
    (f : WarpInput α) (requested : Nat), f.TransitionNear →
    railsRates.getD (f.allowedStep requested) 0 ≤ 50 :=
  fun f requested => f.allowedStep_near_transition requested

/-- `R02-R15`: `overrideOrbit`이 참이면 활성 기체는 있던 상태 그대로이고, 다른 기체는 내리는 거리보다 멀면 레일, 아니면
있던 상태 그대로다. 거짓이면 활성 기체는 레일 가속 중에만 레일이다. 다른 기체는 레일 가속 중이거나 레일로 바뀌는 거리나
내리는 거리보다 멀면 레일, 그렇지 않고 물리로 바뀌는 거리보다 가깝고 물리 가속도 아니면 물리, 나머지는 있던 상태
그대로다. 물리로 바뀌는 거리는 레일로 바뀌는 거리와 내리는 거리보다 늘 짧다. -/
theorem «R02-R15» : ∀ {α : Type} [NatCast α] [LT α] (n : Neighbor α) (mode : Mode),
    (∀ railsWarp, activeMode true railsWarp mode = mode) ∧
    (∀ railsWarp, activeMode false railsWarp mode = if railsWarp then .rails else .physics) ∧
    (n.overrideOrbit = true →
      (n.BeyondUnload → n.nextMode mode = .rails) ∧
      (¬ n.BeyondUnload → n.nextMode mode = mode)) ∧
    (n.overrideOrbit = false →
      (n.railsWarp = true ∨ n.Far ∨ n.BeyondUnload → n.nextMode mode = .rails) ∧
      (n.railsWarp = false → ¬ n.Far → ¬ n.BeyondUnload → n.Near → n.physicsWarp = false →
        n.nextMode mode = .physics) ∧
      (n.railsWarp = false → ¬ n.Far → ¬ n.BeyondUnload → ¬ n.Near ∨ n.physicsWarp = true →
        n.nextMode mode = mode)) ∧
    ∀ situation, unpackDistance situation < packDistance situation ∧
      unpackDistance situation < unloadDistance situation :=
  fun n mode => ⟨fun _ => rfl, fun _ => rfl, n.nextMode_override mode,
    fun free => ⟨n.nextMode_rails mode free, n.nextMode_physics mode free, n.nextMode_same mode free⟩,
    fun situation => ⟨unpackDistance_lt_packDistance situation,
      unpackDistance_lt_unloadDistance situation⟩⟩

/-- `R02-R16`: 레일이고 떠 있는 기체는 그 고도의 기압이 1 kPa를 넘으면, `overrideOrbit`이 참이거나 비행 장면에서 활성
기체와의 거리가 레일로 바뀌는 거리보다 가까운 경우가 아닌 한 제거되고, 이 조건 가운데 하나라도 빠지면 제거되지 않는다.
그래서 `overrideOrbit`이 거짓이면, 레일로 바뀌는 거리보다 먼 기체는 어떤 상태였든 그런 기압에서 제거된다. -/
theorem «R02-R16» : ∀ {α : Type} [NatCast α] [LT α] (n : Neighbor α) (mode : Mode)
    (landedOrSplashed inFlightScene : Bool) (pressure : α), (∀ a b : α, a < b → ¬ b < a) →
    (mode = .rails → n.overrideOrbit = false → landedOrSplashed = false →
      ((1 : Nat) : α) < pressure →
      ¬ (inFlightScene = true ∧
        n.distance < ((packDistance n.situation : Nat) : α)) →
      n.Removed mode landedOrSplashed inFlightScene pressure) ∧
    (mode = .physics ∨ n.overrideOrbit = true ∨ landedOrSplashed = true ∨
      ¬ ((1 : Nat) : α) < pressure ∨
      (inFlightScene = true ∧
        n.distance < ((packDistance n.situation : Nat) : α)) →
      ¬ n.Removed mode landedOrSplashed inFlightScene pressure) ∧
    (n.overrideOrbit = false → n.Far → ((1 : Nat) : α) < pressure →
      n.Removed (n.nextMode mode) false inFlightScene pressure) :=
  fun n mode landedOrSplashed inFlightScene pressure asymm =>
    ⟨fun rails free flying dense away => ⟨rails, free, flying, dense, away⟩,
      n.not_removed mode landedOrSplashed inFlightScene pressure,
      fun free far dense =>
        n.removed_after_nextMode mode inFlightScene pressure free far asymm dense⟩

/-- `R02-R17`: 렌더 프레임에 든 물리 프레임은 몇 번이든 모두 그 렌더 프레임이 시작될 때의 상태로 갱신하고, 상태는 물리
프레임을 모두 지난 뒤 한 번 바뀐다. 상태가 바뀔 때 위치·속도와 궤도 요소는 그대로다. -/
theorem «R02-R17» : ∀ {Elements Motion α : Type} [Add α] [Mul α]
    (evaluate : Elements → α → Motion) (fit : Motion → α → Elements) (transition : Mode → Mode)
    (s : FrameState Elements Motion α) (frames : List (PhysicsFrame Motion α))
    (p : PhysicsFrame Motion α) (rate : α),
    s.physicsFrames evaluate fit [] = s ∧
    (s.physicsFrames evaluate fit frames).mode = s.mode ∧
    (s.physicsFrames evaluate fit (frames ++ [p])).tracked =
      (s.physicsFrames evaluate fit frames).tracked.update evaluate fit s.mode p.simulated
        (s.physicsFrames evaluate fit (frames ++ [p])).time ∧
    (s.renderFrame evaluate fit transition frames rate).mode = transition s.mode ∧
    (s.renderFrame evaluate fit transition frames rate).tracked =
      (s.physicsFrames evaluate fit frames).tracked :=
  fun evaluate fit transition s frames p _ =>
    have kept := s.physicsFrames_mode evaluate fit frames
    ⟨rfl, kept, by rw [s.physicsFrames_concat evaluate fit frames p, ← kept]; rfl,
      congrArg transition kept, rfl⟩

/-- `R02-R18`: 물리 프레임마다 게임 시각은 배율이 1일 때 지나는 시간에 그 물리 프레임이 시작될 때의 배율을 곱한 만큼
지나고, 그 물리 프레임에 바뀐 배율은 다음 물리 프레임부터 쓰인다. 기체는 그렇게 지난 시각으로 갱신된다. 레일이든 물리
상태든 같다. -/
theorem «R02-R18» : ∀ {Elements Motion α : Type} [Add α] [Mul α]
    (evaluate : Elements → α → Motion) (fit : Motion → α → Elements) (transition : Mode → Mode)
    (s : FrameState Elements Motion α) (frames : List (PhysicsFrame Motion α))
    (p : PhysicsFrame Motion α) (rate : α),
    s.physicsFrames evaluate fit [] = s ∧
    (s.physicsFrames evaluate fit (frames ++ [p])).time =
      (s.physicsFrames evaluate fit frames).time +
        p.step * (s.physicsFrames evaluate fit frames).rate ∧
    (s.physicsFrames evaluate fit (frames ++ [p])).rate = p.rate ∧
    (s.mode = .rails → (s.physicsFrames evaluate fit (frames ++ [p])).tracked.motion =
      evaluate (s.physicsFrames evaluate fit frames).tracked.elements
        (s.physicsFrames evaluate fit (frames ++ [p])).time) ∧
    (s.mode = .physics → (s.physicsFrames evaluate fit (frames ++ [p])).tracked =
      ⟨fit p.simulated (s.physicsFrames evaluate fit (frames ++ [p])).time, p.simulated⟩) ∧
    (s.renderFrame evaluate fit transition frames rate).time =
      (s.physicsFrames evaluate fit frames).time ∧
    (s.renderFrame evaluate fit transition frames rate).rate = rate := by
  intro Elements Motion α _ _ evaluate fit transition s frames p rate
  have kept := s.physicsFrames_mode evaluate fit frames
  rw [s.physicsFrames_concat evaluate fit frames p]
  refine ⟨rfl, rfl, rfl, fun rails => ?_, fun physics => ?_, rfl, rfl⟩
  · simp [FrameState.physicsFrame, kept, rails, Tracked.update]
  · simp [FrameState.physicsFrame, kept, physics, Tracked.update]

/-- `R02-R19`: 화면의 배율 버튼과 수정 키 없이 누른 증감 키는 `CanTimeWarpHigh`가, 수정 키와 함께 누른 증감 키는
`CanTimeWarpLow`가 꺼져 있으면 배율의 방식과 단을 그대로 두고, 켜져 있으면 조작이 정한 것으로 한다. 지금 방식과 다른
설정은 보지 않는다. -/
theorem «R02-R19» : ∀ (high low modifier : Bool) (current requested : WarpSetting),
    WarpControl.button.apply high low current requested =
      (if high then requested else current) ∧
    (WarpControl.key modifier).apply high low current requested =
      (if modifier then (if low then requested else current)
        else (if high then requested else current)) := by
  intro high low modifier current requested
  cases high <;> cases low <;> cases modifier <;> exact ⟨rfl, rfl⟩

section

attribute [local instance] Lean.Grind.Semiring.natCast

/-- `R02-R20`: 레일 가속에서 배율을 즉시 바꾸면 곧바로 새 배율이 된다. 아니면 첫 물리 프레임까지는 배율이 그대로이고,
그때의 배율이 이미 새 배율인 때를 빼고, 물리 프레임마다 앞서 목표로 하던 배율에서 새 배율까지 바꾼 뒤 지난 시간에
비례한 값이 된다. 비율은 1에서 멈춘다. 자동 가속이 끝에 1배로 내릴 때는 그때의 실제 배율에서 시작한다. -/
theorem «R02-R20» : ∀ {α : Type} [Lean.Grind.Field α] [LE α] [LT α] [Std.LawfulOrderLT α]
    [Std.IsLinearOrder α] [Lean.Grind.OrderedRing α] [DecidableEq α]
    (s : RateClock α) (goal target a : α) (advances : List α), (∀ x ∈ a :: advances, 0 ≤ x) →
    ((s.change goal true).rate = goal ∧
      ((s.change goal true).frames (a :: advances)).rate = goal) ∧
    (s.rate = goal → ((s.change goal false).frames (a :: advances)).rate = goal) ∧
    (s.change goal false).rate = s.rate ∧
    (s.rate ≠ goal → ((s.change goal false).frames (a :: advances)).rate =
      s.goal + (goal - s.goal) * changeProgress (a :: advances).sum) ∧
    ((s.brake target).frames (a :: advances)).rate =
      s.rate + (1 - s.rate) * changeProgress (a :: advances).sum ∧
    (∀ p : α, 0 ≤ p → p ≤ 1 → changeProgress p = p) ∧
    ∀ p : α, 1 ≤ p → changeProgress p = 1 := by
  intro α _ _ _ _ _ _ _ s goal target a advances forward
  refine ⟨⟨rfl, ((s.change goal true).frames_rate_of_goal _ rfl).1⟩,
    fun same => ((s.change goal false).frames_rate_of_goal _ same).1, rfl,
    fun moving => (s.change goal false).frames_rate a advances forward
      (show ((0 : Nat) : α) = 0 by grind) moving, ?_, changeProgress_of_unit, ?_⟩
  · by_cases one : s.rate = 1
    · have := ((s.brake target).frames_rate_of_goal (a :: advances)
        (show s.rate = ((1 : Nat) : α) by grind)).1
      rw [this, one]; show ((1 : Nat) : α) = _; grind
    · have := (s.brake target).frames_rate a advances forward (show ((0 : Nat) : α) = 0 by grind)
        (show s.rate ≠ ((1 : Nat) : α) by grind)
      rw [this]; show s.rate + (((1 : Nat) : α) - s.rate) * _ = _; grind
  · intro p high; unfold changeProgress; grind

/-- `R02-R21`: 배율이 일정하다가 즉시가 아니게 다른 배율로 바뀌고, 다 바뀔 때까지 다시 바꾸지 않으며 지난 시간이 물리
프레임마다 0.02초씩 늘면, 배율은 물리 프레임 50번에 다 바뀌고, 그동안 지나는 게임 시간은 앞 배율의 0.51배와
새 배율의 0.49배를 더한 것이다. 여기서 게임이 어림하는 두 배율의 평균을 빼면 앞 배율에서 새 배율을 뺀 것의
0.01배다. -/
theorem «R02-R21» : ∀ {α : Type} [Lean.Grind.Field α] [LE α] [LT α] [Std.LawfulOrderLT α]
    [Std.IsLinearOrder α] [Lean.Grind.OrderedRing α] [DecidableEq α]
    (s : RateClock α) (goal : α), s.rate = s.goal → s.goal ≠ goal →
    (∀ k < 50, ((s.change goal false).frames (List.replicate k (1 / 50))).rate ≠ goal) ∧
    ((s.change goal false).frames (List.replicate 50 (1 / 50))).rate = goal ∧
    ((s.change goal false).frames (List.replicate 50 (1 / 50))).time - s.time =
      51 / 100 * s.goal + 49 / 100 * goal ∧
    estimatedChangeTime s.goal goal = (s.goal + goal) / 2 ∧
    ((s.change goal false).frames (List.replicate 50 (1 / 50))).time - s.time -
      estimatedChangeTime s.goal goal = (s.goal - goal) / 100 := by
  intro α _ _ _ _ _ _ _ s goal steady moving
  have frame : (1 / 50 : α) = railsFrameStep := by unfold railsFrameStep; grind
  have along : ∀ k ≤ 50, (s.change goal false).frames (List.replicate k (1 / 50)) =
      RateClock.along s.time s.goal goal k := by
    intro k within
    rw [frame, ← RateClock.frames_full s.time s.goal goal moving k within]
    show RateClock.frames ⟨s.time, s.rate, s.goal, goal, _⟩ _ = _
    rw [steady]
  rw [along 50 (by omega), estimatedChangeTime_eq _ _ moving]
  refine ⟨fun k less eq => ?_, ?_, ?_, rfl, ?_⟩
  · rw [along k (by omega)] at eq
    have high := Lean.Grind.OrderedRing.natCast_lt_natCast_of_lt (R := α) k 50 less
    have : s.goal + (goal - s.goal) * k / 50 = goal := eq
    have : (goal - s.goal) * (50 - k) = 0 := by grind
    grind
  all_goals simp only [RateClock.along]; grind

/-- `R02-R22`: 자동 가속 중이 아닐 때 요청한 자동 가속은 요청한 때의 남은 시간이 첫째 기준보다 짧으면 단
0을 고른다. 아니면 남은 시간을 배율로 나눈 값이 둘째 기준 이하가 되는 가장 낮은 단, 없으면 가장 높은 단을 찾아,
그 값이 첫째 기준보다 작으면 한 단 아래를, 아니면 그 단을 고른다. 단마다의 배율은 배율 표의 값이다. -/
theorem «R02-R22» : ∀ {α : Type} [Lean.Grind.Field α] [LT α] (remaining enough shortest : α),
    (∀ i < 8, railsRate i = ((railsRates.getD i 0 : Nat) : α)) ∧
    (remaining < enough → autoWarpStep remaining enough shortest = 0) ∧
    (¬ remaining < enough → ∃ i ≤ 7,
      (i = 7 ∨ ¬ shortest < remaining / railsRate i) ∧
      (∀ j < i, shortest < remaining / railsRate j) ∧
      (remaining / railsRate i < enough → autoWarpStep remaining enough shortest = i - 1) ∧
      (¬ remaining / railsRate i < enough → autoWarpStep remaining enough shortest = i)) := by
  intro α _ _ remaining enough shortest
  refine ⟨railsRate_eq, fun near => ?_, fun far => ?_⟩
  · unfold autoWarpStep; exact ite_eq_left near
  · have spec := lowestShortStep_spec remaining shortest
    refine ⟨_, spec.1, spec.2.1, spec.2.2, fun short => ?_, fun long => ?_⟩ <;>
      unfold autoWarpStep <;> rw [ite_eq_right far]
    · exact ite_eq_left short
    · exact ite_eq_right long

/-- `R02-R23`: 자동 가속 중이 아닐 때 자동 가속을 요청하면 고른 단과 한 단 위 가운데 낮은 단의 허용
단으로 바꾼다. 그 뒤 내리기 시작하기 전까지 물리 프레임마다, 시각이 지나고 배율을 맞추기 전에 떠 있고 배율이 1을 넘는데 지금 단이 허용되지
않으면 허용 단으로 낮추고, 배율을 맞춘 뒤에 그 단이 고른 단보다 낮고 그때 고른 단의 허용 단이 더 높으면 그 허용 단으로
즉시가 아니게 올린다. 올리지 않으면 낮추고 배율을 맞춘 그대로다. -/
theorem «R02-R23» : ∀ {α : Type} [NatCast α] [Add α] [Sub α] [Mul α] [Div α] [LT α] [DecidableEq α]
    (clock : RateClock α) (step chosen : Nat) (allowed : Nat → Nat) (target : α) (s : AutoWarp α)
    (f : AutoWarpFrame α), (∀ allowed, grantedStep allowed 0 = 0) ∧
    (∀ allowed i, i ≠ 0 → grantedStep allowed i = allowed i) ∧
    AutoWarp.request clock step chosen allowed =
      ⟨clock.change (railsRate (grantedStep allowed (min (step + 1) chosen))) false,
        grantedStep allowed (min (step + 1) chosen), .warping⟩ ∧
    (s.phase = .warping → s.frame target chosen f = (s.driven chosen f).check target) ∧
    (f.flying = true → ((1 : Nat) : α) < s.clock.rate → grantedStep f.allowedBefore s.step ≠ s.step →
      s.cap f = ⟨s.clock.change (railsRate (grantedStep f.allowedBefore s.step)) f.lowersAtOnce,
        grantedStep f.allowedBefore s.step, s.phase⟩) ∧
    (f.flying = false ∨ ¬ ((1 : Nat) : α) < s.clock.rate ∨
      grantedStep f.allowedBefore s.step = s.step → s.cap f = s) ∧
    let capped := ({ s with clock := s.clock.tick f.advance } : AutoWarp α).cap f
    let settled := capped.clock.settle
    capped.step = (s.cap f).step ∧
    (capped.step < chosen → capped.step < f.allowedAfter chosen →
      s.driven chosen f = ⟨settled.change (railsRate (f.allowedAfter chosen)) false,
        f.allowedAfter chosen, s.phase⟩ ∧ (s.driven chosen f).clock.rate = settled.rate) ∧
    (¬ (capped.step < chosen ∧ capped.step < f.allowedAfter chosen) →
      s.driven chosen f = ⟨settled, capped.step, s.phase⟩ ∧
      (s.driven chosen f).clock.goal = capped.clock.goal) := by
  intro α _ _ _ _ _ _ _ clock step chosen allowed target s f
  refine ⟨?_, ?_, ?_, fun h => s.frame_warping target chosen f h, ?_, ?_, s.cap_step f f.advance,
    fun low high => ?_, fun stay => ?_⟩
  · intro allowed; simp [grantedStep]
  · intro allowed i h; simp [grantedStep, h]
  · simp only [AutoWarp.request, AutoWarp.setStep]
  · intro flying fast lower
    unfold AutoWarp.cap; exact ite_eq_left ⟨flying, fast, lower⟩
  · intro h
    unfold AutoWarp.cap
    refine ite_eq_right ?_
    rintro ⟨flying, fast, lower⟩
    rcases h with h | h | h
    · rw [flying] at h; cases h
    · exact h fast
    · exact lower h
  · have eq := s.driven_raised chosen f low high
    rw [eq]; exact ⟨rfl, rfl⟩
  · have eq := s.driven_kept chosen f stay
    rw [eq]; exact ⟨rfl, RateClock.settle_goal _⟩

/-- `R02-R24`: 자동 가속이 단 0이 아닌 채 내리기 시작하면, 게임 시각을 목표 시각에서 어림 시간과 물리 프레임 반 개에
지나는 게임 시간을 뺀 시각으로 고쳐 놓고 그때의 배율에서 1배로 내린다. 고친 시각은 고치기 전보다 늦지 않다.
두 배율이 같으면 어림 시간은 0이다. -/
theorem «R02-R24» : ∀ {α : Type} [Lean.Grind.Field α] [LE α] [LT α] [Std.LawfulOrderLT α]
    [Std.IsLinearOrder α] [Lean.Grind.OrderedRing α] [DecidableEq α] (target : α) (chosen : Nat)
    (s : AutoWarp α) (f : AutoWarpFrame α), s.phase = .warping →
    (s.driven chosen f).step ≠ 0 →
    ¬ (s.driven chosen f).clock.time <
      target - estimatedChangeTime (s.driven chosen f).clock.rate 1 →
    let before := (s.driven chosen f).clock
    let after := s.frame target chosen f
    after.clock = ⟨target - estimatedChangeTime before.rate 1 - 1 / 50 * before.rate / 2, before.rate,
      before.rate, 1, 0⟩ ∧
    after.step = 0 ∧
    after.phase = (if before.rate = 1 then .finished else .braking) ∧
    (0 ≤ before.rate → after.clock.time ≤ before.time) ∧
    (∀ v : α, estimatedChangeTime v v = 0) ∧
    ∀ g, after.phase = .braking → (after.frame target chosen g).clock = after.clock.frame g.advance ∧
      (after.frame target chosen g).step = 0 := by
  intro α _ _ _ _ _ _ _ target chosen s f phase step late before after
  have one : ((1 : Nat) : α) = 1 := by grind
  have zero : ((0 : Nat) : α) = 0 := by grind
  have eq : after = ⟨before.brake target, 0, if before.rate = ((1 : Nat) : α) then .finished
      else .braking⟩ := by
    show s.frame target chosen f = _
    rw [s.frame_warping target chosen f phase]
    unfold AutoWarp.check
    refine (ite_eq_right step).trans (ite_eq_right ?_)
    unfold brakeTime; rw [one]; exact late
  have clock : after.clock = ⟨target - estimatedChangeTime before.rate 1 - 1 / 50 * before.rate / 2,
      before.rate, before.rate, 1, 0⟩ := by
    rw [eq]; simp only [RateClock.brake, brakeTime, railsFrameStep, one, zero]
    congr 1; grind
  refine ⟨clock, by rw [eq], by rw [eq, one], fun nonneg => ?_, estimatedChangeTime_self,
    fun g braking => ?_⟩
  · rw [clock]
    show target - estimatedChangeTime before.rate 1 - 1 / 50 * before.rate / 2 ≤ before.time
    have : ¬ before.time < target - estimatedChangeTime before.rate 1 := late
    grind
  · have zeroStep : after.step = 0 := by rw [eq]
    constructor
    · unfold AutoWarp.frame; rw [braking]
    · unfold AutoWarp.frame; rw [braking]; exact zeroStep

/-- `R02-R25`: 첫째 기준이 8초 이상이고 1배에서 요청한 자동 가속이, 다른 조작 없이 단이 0이어서 끝나지
않고 도중에 단 0으로 떨어지지도 않으며, 배율을 바꾼 뒤 지난 시간이 물리 프레임마다 늘며 1배로 내리는 동안에는
0.02초씩 늘면, 마칠 때까지 게임 시각은 목표 시각을 넘지 않고, 1배가 되어 마치는 때의 시각은 목표 시각보다
0.01초 앞이다. -/
theorem «R02-R25» : ∀ {α : Type} [Lean.Grind.Field α] [LE α] [LT α] [Std.LawfulOrderLT α]
    [Std.IsLinearOrder α] [Lean.Grind.OrderedRing α] [DecidableEq α] (target enough shortest : α)
    (clock : RateClock α) (allowed : Nat → Nat) (frames : List (AutoWarpFrame α))
    (f : AutoWarpFrame α), 8 ≤ enough → clock.rate = 1 → clock.goal = 1 →
    let chosen := autoWarpStep (target - clock.time) enough shortest
    let requested := AutoWarp.request clock 0 chosen allowed
    requested.Undisturbed target chosen (frames ++ [f]) →
    let s := requested.frames target chosen frames
    s.phase ≠ .finished → s.clock.time ≤ target ∧
      ((s.frame target chosen f).phase = .finished → (s.frame target chosen f).clock.rate = 1 ∧
        (s.frame target chosen f).clock.time = target - 1 / 100) :=
  fun target enough shortest clock allowed frames f long rate goal calm =>
    AutoWarp.never_late target enough shortest clock allowed frames f long rate goal calm

/-- `R02-R26`: 자동 가속이 1 이상인 배율에서 1배로 내리기 시작해 다시 바꾸지 않고, 잰 시간이 줄지 않으며
실제보다 많아야 `ε`초(0 이상 0.02 이하) 모자라면, 물리 프레임 51번 안에 1배가 되고, 처음 1배가 되는 때의
시각은 목표 시각을 많아야 0.01초와 그 배율에서 1을 뺀 것의 1.02`ε`배를 더한 만큼 넘는다. -/
theorem «R02-R26» : ∀ {α : Type} [Lean.Grind.Field α] [LE α] [LT α] [Std.LawfulOrderLT α]
    [Std.IsLinearOrder α] [Lean.Grind.OrderedRing α] [DecidableEq α] (s : RateClock α)
    (target ε : α) (advances : List α), 1 ≤ s.rate → 0 ≤ ε → ε ≤ 1 / 50 → 51 ≤ advances.length →
    (∀ x ∈ advances, 0 ≤ x) →
    (∀ k ≤ advances.length, (k : α) / 50 - ε ≤ (advances.take k).sum) →
    ∃ n ≤ 51, ((s.brake target).frames (advances.take n)).rate = 1 ∧
      (∀ k < n, ((s.brake target).frames (advances.take k)).rate ≠ 1) ∧
      ((s.brake target).frames (advances.take n)).time ≤
        target + 1 / 100 + 51 / 50 * (s.rate - 1) * ε :=
  fun s target ε advances => s.brake_late target ε advances

/-- `R02-R27`: 레일 가속 방식일 때, 알람 시각 전의 렌더 프레임에서 단이 0이거나 알람까지 남은 시간이 그
렌더 프레임에서 알람을 보기 시작할 때의 배율의 1.2배 이상이면 그대로 둔다. 아니면, 남은 시간이 지금 단에서 한 단씩
1배까지 내리는 어림 시간의 합보다 짧을 때 자동 가속을 취소하고 한 단 아래의 허용 단으로 즉시 낮추고, 그렇지 않을
때는 그 알람을 볼 때의 배율이 목표 배율 이하일 때만 자동 가속을 취소하고 즉시가 아니게 낮춘다. -/
theorem «R02-R27» : ∀ {α : Type} [Lean.Grind.Field α] [LE α] [LT α] [Std.LawfulOrderLT α]
    [Std.IsLinearOrder α] [Lean.Grind.OrderedRing α] [DecidableEq α] (s : AutoWarp α)
    (alarm seenRate : α) (allowed : Nat → Nat), s.clock.time < alarm →
    let lowered := grantedStep allowed (s.step - 1)
    (s.step = 0 ∨ ¬ alarm - s.clock.time < 6 / 5 * seenRate → s.seeAlarm alarm seenRate allowed = s) ∧
    (s.step ≠ 0 → alarm - s.clock.time < 6 / 5 * seenRate →
      (alarm - s.clock.time < stepDownTime s.step →
        s.seeAlarm alarm seenRate allowed = (s.setStep lowered true).cancel) ∧
      (¬ alarm - s.clock.time < stepDownTime s.step →
        (s.clock.rate ≤ s.clock.goal →
          s.seeAlarm alarm seenRate allowed = (s.setStep lowered false).cancel) ∧
        (s.clock.goal < s.clock.rate → s.seeAlarm alarm seenRate allowed = s))) ∧
    (∀ t : AutoWarp α, t.cancel.clock = t.clock ∧ t.cancel.step = t.step ∧
      (t.phase ≠ .finished → t.cancel.phase = .stopped)) ∧
    stepDownTime (α := α) 0 = 0 ∧
    ∀ i < 7, stepDownTime (α := α) (i + 1) = stepDownTime i +
      estimatedChangeTime (railsRate (i + 1)) (railsRate i) := by
  intro α _ _ _ _ _ _ _ s alarm seenRate allowed early lowered
  have near : AlarmNear alarm s.clock.time seenRate ↔ alarm - s.clock.time < 6 / 5 * seenRate := by
    unfold AlarmNear; constructor <;> intro h <;> grind
  have seen : s.seeAlarm alarm seenRate allowed = s.approachAlarm alarm seenRate allowed :=
    ite_eq_left early
  rw [seen]; unfold AutoWarp.approachAlarm
  refine ⟨fun h => ite_eq_left (by rwa [near]), fun step close => ?_,
    fun t => ⟨rfl, rfl, fun h => ite_eq_right h⟩, (by show ((0 : Nat) : α) = 0; grind),
    stepDownTime_succ⟩
  rw [ite_eq_right (by rw [near]; exact fun h => h.elim step (fun no => no close))]
  refine ⟨fun short => ite_eq_left short, fun long => ?_⟩
  rw [ite_eq_right long]
  exact ⟨fun steady => ite_eq_right (by grind), fun falling => ite_eq_left falling⟩

/-- `R02-R28`: 렌더 프레임에서 게임 시각이 알람 시각 이상이면 자동 가속을 취소하고 배율을 즉시 1배로 한다. 그 뒤 배율을
바꾸지 않으면 1배에 머문다. -/
theorem «R02-R28» : ∀ {α : Type} [Lean.Grind.Field α] [LE α] [LT α] [Std.LawfulOrderLT α]
    [Std.IsLinearOrder α] [Lean.Grind.OrderedRing α] (s : AutoWarp α) (alarm seenRate : α)
    (allowed : Nat → Nat) (advances : List α), alarm ≤ s.clock.time →
    let rung := s.seeAlarm alarm seenRate allowed
    rung.step = 0 ∧ rung.clock.rate = 1 ∧ rung.clock.time = s.clock.time ∧
      (s.phase ≠ .finished → rung.phase = .stopped) ∧ (rung.clock.frames advances).rate = 1 := by
  intro α _ _ _ _ _ _ s alarm seenRate allowed advances late rung
  have eq : rung = s.ringAlarm := ite_eq_right (by grind)
  have rate : rung.clock.rate = 1 := by rw [eq]; exact railsRate_zero
  have goal : rung.clock.goal = 1 := by rw [eq]; exact railsRate_zero
  refine ⟨by rw [eq]; rfl, rate, by rw [eq]; rfl, fun h => by rw [eq]; exact ite_eq_right h, ?_⟩
  rw [(rung.clock.frames_rate_of_goal advances (rate.trans goal.symm)).1, goal]

/-- `R02-R29`: 떠 있는 레일 기체가 옛 요소로 낸 위치에서 다른 천체에 속하고 전환을 막는 것이 없으면, 그 물리 프레임의 위치는
옛 요소로 낸 그대로이고, 요소는 그 물리 프레임 안의 경계 시각에 옮긴 위치·속도에서 새 천체 기준으로 다시 구한 것이 되어,
다음 물리 프레임의 위치·속도는 새 요소로 낸 것이다(속도는 그 물리 프레임에 또 바뀌지 않을 때). 다른 천체에 속하지 않으면 요소와 기준 천체가 그대로다. -/
theorem «R02-R29» : ∀ {Body Elements Position Velocity α : Type} [LE α]
    (rules : OrbitRules Body Elements Position Velocity α)
    (s : RailsOrbit Body Elements Position Velocity) (f g : RailsFrame α),
    let old := rules.evaluate s.body s.elements
    let next := rules.dominant s.body (old f.time).1 f.time
    let elements := rules.fit next (rules.rebase s.body next f.boundary (old f.boundary)) f.boundary
    let after := s.frame rules f
    after.origin = s.body ∧ after.position = (old f.time).1 ∧
    (next = s.body → after.body = s.body ∧ after.elements = s.elements) ∧
    (next ≠ s.body → f.overrideOrbit = false → f.frameShift = false →
      f.begins ≤ f.boundary ∧ f.boundary ≤ f.time ∧ after.body = next ∧ after.elements = elements ∧
      (after.frame rules g).origin = next ∧
      (after.frame rules g).position = (rules.evaluate next elements g.time).1 ∧
      (rules.dominant next (rules.evaluate next elements g.time).1 g.time = next ∨
          g.overrideOrbit = true ∨ g.frameShift = true →
        (after.frame rules g).velocity = some (rules.evaluate next elements g.time).2)) := by
  intro Body Elements Position Velocity α _ rules s f g old next elements after
  have position : ∀ (s : RailsOrbit Body Elements Position Velocity) (f : RailsFrame α),
      (s.frame rules f).origin = s.body ∧
      (s.frame rules f).position = (rules.evaluate s.body s.elements f.time).1 := by
    intro s f; unfold RailsOrbit.frame; dsimp only; split <;> exact ⟨rfl, rfl⟩
  refine ⟨(position s f).1, (position s f).2, fun stay => ?_, fun other lifted unlocked => ?_⟩
  · have eq : after = _ := s.frame_stay rules f (.inl stay)
    rw [eq]; exact ⟨rfl, rfl⟩
  · have free : ¬ f.Held := by unfold RailsFrame.Held; rw [lifted, unlocked]; simp
    have eq : after = _ := s.frame_change rules f other free
    refine ⟨f.boundary_within.1, f.boundary_within.2, by rw [eq]; rfl, by rw [eq]; rfl, ?_, ?_, ?_⟩
    · rw [(position after g).1, eq]; rfl
    · rw [(position after g).2, eq]; rfl
    · intro stay
      have kept : after.reached rules g = after.body ∨ g.Held := by rw [eq]; exact stay
      rw [after.frame_stay rules g kept, eq]; rfl

/-- `R02-R30`: 전환 멈춤이거나 전환 잠금인 동안은 떠 있는 레일 기체가 다른 천체에 속하는 곳에 가도 요소와 기준 천체가
그대로이고 위치·속도는 옛 요소로 낸 것이다. 둘 다 풀린 물리 프레임에 다른 천체에 속하면 그 물리 프레임에 바뀐다. -/
theorem «R02-R30» : ∀ {Body Elements Position Velocity α : Type} [LE α]
    (rules : OrbitRules Body Elements Position Velocity α)
    (s : RailsOrbit Body Elements Position Velocity) (frames : List (RailsFrame α))
    (f g : RailsFrame α),
    (∀ h ∈ frames ++ [f], h.overrideOrbit = true ∨ h.frameShift = true) →
    let old := rules.evaluate s.body s.elements
    let held := s.frames rules (frames ++ [f])
    held = ⟨s.body, s.elements, s.body, (old f.time).1, some (old f.time).2⟩ ∧
    (g.overrideOrbit = false → g.frameShift = false →
      let next := rules.dominant s.body (old g.time).1 g.time
      next ≠ s.body → (held.frame rules g).body = next ∧ (held.frame rules g).elements =
        rules.fit next (rules.rebase s.body next g.boundary (old g.boundary)) g.boundary ∧
        (held.frame rules g).position = (old g.time).1) := by
  intro Body Elements Position Velocity α _ rules s frames f g blocked old held
  have kept := s.frames_held rules frames (fun h mem => blocked h (List.mem_append_left _ mem))
  have eq : held = ⟨s.body, s.elements, s.body, (old f.time).1, some (old f.time).2⟩ := by
    show (frames ++ [f]).foldl _ s = _
    rw [List.foldl_append]
    show (s.frames rules frames).frame rules f = _
    rw [RailsOrbit.frame_stay _ _ _ (.inr (blocked f (by simp))), kept.1, kept.2]
  refine ⟨eq, fun lifted unlocked => ?_⟩
  intro next other
  have free : ¬ g.Held := by unfold RailsFrame.Held; rw [lifted, unlocked]; simp
  have moved : held.reached rules g ≠ held.body := by rw [eq]; exact other
  rw [held.frame_change rules g moved free, eq]; exact ⟨rfl, rfl, rfl⟩

/-- `R02-R31`: 자동 가속 중이 아닐 때 요청한 자동 가속은 `CanTimeWarpHigh`와
`CanTimeWarpLow`가 무엇이든 받아들여지고 같은 단으로 시작해 같게 나아간다. -/
theorem «R02-R31» : ∀ {α : Type} [NatCast α] [Add α] [Sub α] [Mul α] [Div α] [LT α] [DecidableEq α]
    (high low high' low' : Bool) (target enough shortest : α) (clock : RateClock α) (step : Nat)
    (allowed : Nat → Nat) (frames : List (AutoWarpFrame α)),
    let chosen := autoWarpStep (target - clock.time) enough shortest
    AutoWarp.start high low clock step chosen allowed =
      some (AutoWarp.request clock step chosen allowed) ∧
    (AutoWarp.start high low clock step chosen allowed).map
        (fun s => s.frames target chosen frames) =
      (AutoWarp.start high' low' clock step chosen allowed).map
        (fun s => s.frames target chosen frames) :=
  fun _ _ _ _ _ _ _ _ _ _ _ => ⟨rfl, rfl⟩

/-- `R02-R32`: 화면의 배율 버튼과, 자동 가속이 내리기 전에 물리 프레임이 먼저 처리한 것이 아닌 증감 키는 `R02-R19`의
조건대로 배율의 방식과 단을 정한다. 받아들인 배율 버튼은 자동 가속을 취소하고, 받아들이지 않은 것은 자동 가속을 그대로
둔다. 자동 가속이 내리기 전에 그 렌더 프레임에 물리 프레임이 있으면, 증감 키는 두 설정과 수정
키에 상관없이 먼저 한 단을 바꾸려 하고(단 0에서 내리는 키는 빼고), 그대로 허용되면 자동 가속을 취소하며, 그 결과에서
`R02-R19`의 조건대로 한 번 더 처리된다. -/
theorem «R02-R32» : ∀ {α : Type} [NatCast α] [LT α]
    (waiting physicsFrame high low modifier up instant : Bool) (current pressed : WarpSetting)
    (requested : WarpSetting → WarpSetting) (s : AutoWarp α) (allowed : Nat → Nat) (step : Nat),
    let respond := WarpControl.respond waiting physicsFrame high low
    let usual := fun setting => if modifier then (if low then requested setting else setting)
      else (if high then requested setting else setting)
    respond .button current pressed requested = (if high then requested current else current) ∧
    (high = false → s.clickButton high low step instant = s) ∧
    (high = true → (s.clickButton high low step instant).step = step ∧
      (s.phase ≠ .finished → (s.clickButton high low step instant).phase = .stopped)) ∧
    (waiting = false ∨ physicsFrame = false →
      respond (.key modifier) current pressed requested = usual current) ∧
    (waiting = true → physicsFrame = true →
      respond (.key modifier) current pressed requested = usual pressed) ∧
    (up = false → s.step = 0 → s.pressKey up allowed = s) ∧
    (up = true ∨ s.step ≠ 0 →
      let wanted := if up then s.step + 1 else s.step - 1
      (s.pressKey up allowed).step = grantedStep allowed wanted ∧
      (grantedStep allowed wanted = wanted → s.phase = .warping →
        (s.pressKey up allowed).phase = .stopped) ∧
      (grantedStep allowed wanted ≠ wanted → (s.pressKey up allowed).phase = s.phase)) := by
  intro α _ _ waiting physicsFrame high low modifier up instant current pressed requested s allowed
    step respond usual
  refine ⟨rfl, fun off => ?_, fun on => ?_, ?_, ?_, ?_, ?_⟩
  · rw [off]; rfl
  · rw [on]; exact ⟨rfl, fun running => ite_eq_right running⟩
  · intro h
    have : (waiting && physicsFrame) = false := by rcases h with h | h <;> simp [h]
    simp only [respond, usual, WarpControl.respond, WarpControl.apply, WarpControl.accepted, this]
    cases modifier <;> rfl
  · intro a b
    simp only [respond, usual, WarpControl.respond, WarpControl.apply, WarpControl.accepted, a, b]
    cases modifier <;> rfl
  · intro a b; exact ite_eq_left ⟨a, b⟩
  · intro h wanted
    have go : ¬ (up = false ∧ s.step = 0) := by
      rintro ⟨a, b⟩; rcases h with h | h
      · rw [a] at h; cases h
      · exact h b
    unfold AutoWarp.pressKey
    rw [ite_eq_right go]
    show (ite (grantedStep allowed wanted = wanted) _ _ : AutoWarp α).step = _ ∧
      (_ → _ → (ite (grantedStep allowed wanted = wanted) _ _ : AutoWarp α).phase = _) ∧
      (_ → (ite (grantedStep allowed wanted = wanted) _ _ : AutoWarp α).phase = _)
    refine ⟨by split <;> rfl, fun same warping => ?_, fun differs => ?_⟩
    · rw [ite_eq_left same]; exact ite_eq_right (by show s.phase ≠ _; rw [warping]; simp)
    · rw [ite_eq_right differs]; rfl

/-- `R02-R33`: 물리 프레임마다 게임 시각은 배율이 1일 때 지나는 시간에 그 물리 프레임이 시작될 때의 배율을 곱한 만큼
지나고, 레일이든 물리 상태든 기체는 그렇게 지난 시각으로 갱신된다. 게임이 물리 프레임 끝에 시각을 고쳐 놓으면 갱신된 레일
기체는 그대로이고 다음 물리 프레임은 고친 시각에서 이어 간다. 고쳐 놓지 않으면 `physicsFrames`와 같다. -/
theorem «R02-R33» : ∀ {Elements Motion α : Type} [Add α] [Mul α]
    (evaluate : Elements → α → Motion) (fit : Motion → α → Elements)
    (s : FrameState Elements Motion α) (frames : List (PhysicsFrame Motion α × Option α))
    (plain : List (PhysicsFrame Motion α)) (p : PhysicsFrame Motion α) (corrected : Option α),
    let before := s.clockedFrames evaluate fit frames
    let after := s.clockedFrames evaluate fit (frames ++ [(p, corrected)])
    let passed := before.time + p.step * before.rate
    s.clockedFrames evaluate fit [] = s ∧
    after.time = corrected.getD passed ∧ after.rate = p.rate ∧ after.mode = s.mode ∧
    (s.mode = .rails → after.tracked = ⟨before.tracked.elements,
      evaluate before.tracked.elements passed⟩) ∧
    (s.mode = .physics → corrected = none →
      after.tracked = ⟨fit p.simulated passed, p.simulated⟩) ∧
    s.clockedFrames evaluate fit (plain.map fun p => (p, none)) =
      s.physicsFrames evaluate fit plain := by
  intro Elements Motion α _ _ evaluate fit s frames plain p corrected before after passed
  have kept : before.mode = s.mode := s.clockedFrames_mode evaluate fit frames
  have eq : after = before.clockedFrame evaluate fit (p, corrected) :=
    s.clockedFrames_concat evaluate fit frames (p, corrected)
  refine ⟨rfl, by rw [eq]; rfl, by rw [eq]; rfl, by rw [eq]; exact kept, fun rails => ?_,
    fun physics _ => ?_, s.clockedFrames_uncorrected evaluate fit plain⟩
  · rw [eq]; show before.tracked.update evaluate fit before.mode _ _ = _
    rw [kept, rails]; rfl
  · rw [eq]; show before.tracked.update evaluate fit before.mode _ _ = _
    rw [kept, physics]; rfl

/-- `R02-R34`: 단을 올리거나 목표 시각을 기다리는 물리 프레임의 끝에 단이 0이면 시각을 고치지 않고 자동 가속을 끝낸다.
아니면 게임 시각이 목표 시각에서 1배로 내리는 어림 시간을 뺀 시각 전일 때는 그대로 이어 가고, 그 시각 이상이면 내리기
시작한다. 끝내거나 취소한 자동 가속은 그 뒤 물리 프레임에서 단을 올리지도, 내리기 시작하지도, 시각을 고치지도 않는다. -/
theorem «R02-R34» : ∀ {α : Type} [Lean.Grind.Field α] [LT α] [DecidableEq α] (target : α)
    (chosen : Nat) (s : AutoWarp α) (f : AutoWarpFrame α), s.phase = .warping →
    let driven := s.driven chosen f
    let start := target - estimatedChangeTime driven.clock.rate 1
    (driven.step = 0 → (s.frame target chosen f).phase = .stopped ∧
      (s.frame target chosen f).clock = driven.clock) ∧
    (driven.step ≠ 0 → driven.clock.time < start → s.frame target chosen f = driven) ∧
    (driven.step ≠ 0 → ¬ driven.clock.time < start →
      (s.frame target chosen f).phase = .braking ∨ (s.frame target chosen f).phase = .finished) ∧
    ∀ t : AutoWarp α, t.phase = .stopped →
      let capped := ({ t with clock := t.clock.tick f.advance } : AutoWarp α).cap f
      t.frame target chosen f = ⟨capped.clock.settle, capped.step, .stopped⟩ := by
  intro α _ _ _ target chosen s f phase driven start
  have one : ((1 : Nat) : α) = 1 := by grind
  have begins : start = brakeTime target driven.clock.rate := by
    show target - estimatedChangeTime driven.clock.rate 1 = _; unfold brakeTime; rw [one]
  rw [s.frame_warping target chosen f phase, begins]
  show (driven.step = 0 → (driven.check target).phase = _ ∧ (driven.check target).clock = _) ∧
    (driven.step ≠ 0 → _ → driven.check target = driven) ∧
    (driven.step ≠ 0 → _ → (driven.check target).phase = _ ∨ (driven.check target).phase = _) ∧
    _
  unfold AutoWarp.check
  refine ⟨fun h => ?_, fun h early => ?_, fun h late => ?_, fun t stopped => ?_⟩
  · rw [ite_eq_left h]; exact ⟨rfl, rfl⟩
  · rw [ite_eq_right h, ite_eq_left early]
  · rw [ite_eq_right h, ite_eq_right late]
    show ite _ _ _ = _ ∨ ite _ _ _ = _
    split
    · exact .inr rfl
    · exact .inl rfl
  · obtain ⟨clock, step, _⟩ := t
    cases stopped
    have phase := AutoWarp.cap_phase (⟨clock.tick f.advance, step, .stopped⟩ : AutoWarp α) f
    show (⟨_, _, (AutoWarp.cap _ f).phase⟩ : AutoWarp α) = _
    rw [phase]

/-- `R02-R35`: 앞 렌더 프레임에서 알람 시각 전이었고, 그 뒤 게임이 시각을 고쳐 놓더라도 고치기 전보다 늦게 고치지 않으면,
이번 렌더 프레임에서 알람 시각을 지나친 시간은 그 사이 물리 프레임마다 지난 게임 시간의 합보다 짧다. 그 합은 물리
프레임마다 배율이 1일 때 지나는 시간에 그때의 배율을 곱한 것을 더한 것이다. -/
theorem «R02-R35» : ∀ {Elements Motion α : Type} [Lean.Grind.Field α] [LE α] [LT α]
    [Std.LawfulOrderLT α] [Std.IsLinearOrder α] [Lean.Grind.OrderedRing α]
    (evaluate : Elements → α → Motion) (fit : Motion → α → Elements)
    (s : FrameState Elements Motion α) (alarm : α)
    (frames : List (PhysicsFrame Motion α × Option α)), s.time < alarm →
    (∀ before frame after, frames = before ++ frame :: after → ∀ corrected ∈ frame.2,
      corrected ≤ ((s.clockedFrames evaluate fit before).physicsFrame evaluate fit frame.1).time) →
    (s.clockedFrames evaluate fit frames).time - alarm < s.elapsed evaluate fit frames ∧
    s.elapsed evaluate fit [] = 0 ∧
    ∀ frame rest, s.elapsed evaluate fit (frame :: rest) =
      frame.1.step * s.rate + (s.clockedFrame evaluate fit frame).elapsed evaluate fit rest := by
  intro Elements Motion α _ _ _ _ _ _ evaluate fit s alarm frames early backward
  have := s.clockedFrames_time_le evaluate fit frames backward
  refine ⟨by grind, ?_, fun _ _ => rfl⟩
  show ((0 : Nat) : α) = 0; grind

end