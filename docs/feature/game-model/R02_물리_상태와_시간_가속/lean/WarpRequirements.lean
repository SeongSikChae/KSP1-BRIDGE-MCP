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

/-- `R02-R9`: 활성 기체는 레일 가속 중에만 레일이다. 다른 기체는 레일 가속 중이거나 레일로 바뀌는 거리나
내리는 거리보다 멀면 레일, 그렇지 않고 물리로 바뀌는 거리보다 가깝고 물리 가속도 아니면 물리, 나머지는 있던 상태
그대로다. 물리로 바뀌는 거리는 레일로 바뀌는 거리와 내리는 거리보다 늘 짧다. -/
theorem «R02-R9» : ∀ {α : Type} [NatCast α] [LT α] (n : Neighbor α) (mode : Mode),
    (∀ railsWarp, activeMode railsWarp = .rails ↔ railsWarp = true) ∧
    (n.railsWarp = true ∨ n.Far ∨ n.BeyondUnload → n.nextMode mode = .rails) ∧
    (n.railsWarp = false → ¬ n.Far → ¬ n.BeyondUnload → n.Near → n.physicsWarp = false →
      n.nextMode mode = .physics) ∧
    (n.railsWarp = false → ¬ n.Far → ¬ n.BeyondUnload → ¬ n.Near ∨ n.physicsWarp = true →
      n.nextMode mode = mode) ∧
    ∀ situation, unpackDistance situation < packDistance situation ∧
      unpackDistance situation < unloadDistance situation :=
  fun n mode => ⟨by decide, n.nextMode_rails mode, n.nextMode_physics mode, n.nextMode_same mode,
    fun situation => ⟨unpackDistance_lt_packDistance situation,
      unpackDistance_lt_unloadDistance situation⟩⟩

/-- `R02-R10`: 레일이고 떠 있는 기체는 그 고도의 기압이 1 kPa를 넘으면, 비행 장면에서 활성 기체와의 거리가 레일로
바뀌는 거리보다 가까운 경우가 아닌 한 제거되고, 이 조건 가운데 하나라도 빠지면 제거되지 않는다. 그래서 레일로
바뀌는 거리보다 먼 기체는 어떤 상태였든 그런 기압에서 제거된다. -/
theorem «R02-R10» : ∀ {α : Type} [NatCast α] [LT α] (n : Neighbor α) (mode : Mode)
    (landedOrSplashed inFlightScene : Bool) (pressure : α), (∀ a b : α, a < b → ¬ b < a) →
    (mode = .rails → landedOrSplashed = false → ((1 : Nat) : α) < pressure →
      ¬ (inFlightScene = true ∧
        n.distance < ((packDistance n.situation : Nat) : α)) →
      n.Removed mode landedOrSplashed inFlightScene pressure) ∧
    (mode = .physics ∨ landedOrSplashed = true ∨ ¬ ((1 : Nat) : α) < pressure ∨
      (inFlightScene = true ∧
        n.distance < ((packDistance n.situation : Nat) : α)) →
      ¬ n.Removed mode landedOrSplashed inFlightScene pressure) ∧
    (n.Far → ((1 : Nat) : α) < pressure →
      n.Removed (n.nextMode mode) false inFlightScene pressure) :=
  fun n mode landedOrSplashed inFlightScene pressure asymm =>
    ⟨fun rails flying dense away => ⟨rails, flying, dense, away⟩,
      n.not_removed mode landedOrSplashed inFlightScene pressure,
      fun far dense => n.removed_after_nextMode mode inFlightScene pressure far asymm dense⟩
