/-
R02 물리 상태와 시간 가속 — 요구사항 ID 이름의 정리.

이 정리들이 증명하는 것은 `WarpModel`에 Lean으로 쓴 게임 모델의 성질이다. 게임이 그 모델대로 움직인다는 것은
증명하지 않는다.

다른 스펙은 이 모듈을 import하지 않는다. 영역이 달라도 요구사항 ID가 같을 수 있어 이름이 겹친다. 같은 정리가
`WarpModel`에 요구사항 ID가 아닌 이름으로 있다.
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