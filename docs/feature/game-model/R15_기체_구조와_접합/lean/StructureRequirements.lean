/-
R15 기체 구조와 접합 — 요구사항 ID 이름의 정리.

이 정리들이 증명하는 것은 `StructureModel`에 Lean으로 쓴 게임 모델의 성질이다. 게임이 그 모델대로 움직인다는 것은 증명하지
않는다.

다른 스펙은 이 모듈을 import하지 않는다. 영역이 달라도 요구사항 ID가 같을 수 있어 이름이 겹친다. 같은 정리가
`StructureModel`에 요구사항 ID가 아닌 이름으로 있다.
-/
import StructureModel

open StructureModel

/-- `R15-R5`: 첫 접합이 붙들린 줄이 한쪽으로만 하중을 받으면, 접합들을 더 단단한 것으로 바꿔도 끝의 기울기가 늘지 않는다. -/
theorem «R15-R5» : ∀ soft firm : List (Link ℝ), IsStiffened soft firm → IsOutward soft →
    (∀ l ∈ soft, l.hold.IsSound) → (∀ l ∈ firm, l.hold.IsSound) →
    (∀ l ∈ soft, 0 ≤ l.force ∧ 0 ≤ l.torque) →
    0 ≤ tipTilt firm ∧ tipTilt firm ≤ tipTilt soft :=
  fun _ _ h ho hs hf hl => stiffer_tilts_less h ho hs hf hl

/-- `R15-R7`: 휘는 접합 하나로 이어진 두 덩어리에서, 받는 힘이 접합을 꺾으면 어림한 주기가 있고 그것이 둘이 접합에서 흔들리는
주기다. 앞은 한쪽이 붙들렸을 때, 뒤는 둘 다 붙들리지 않았을 때다. -/
theorem «R15-R7» :
    (∀ (l : Link ℝ) (stiffness : ℝ), l.IsSound → 0 < stiffness →
      let line := [{ l with hold := .spring stiffness }]
      (∃ x ∈ bend line, x.kink ≠ 0) →
      ∃ period, heldPeriod line = some period ∧
        ∀ drop tilt : ℝ → ℝ, IsHeldSwing l stiffness drop tilt → (∃ t, tilt t ≠ 0) →
          IsPeriodOf period tilt) ∧
    ∀ (a b : Link ℝ) (stiffness : ℝ), a.IsSound → b.IsSound → 0 < stiffness →
      let line := [a, { b with hold := .spring stiffness }]
      (∃ x ∈ bend (afloat line), x.kink ≠ 0) →
      ∃ period, freePeriod line = some period ∧
        ∀ dropA tiltA dropB tiltB : ℝ → ℝ, IsFreeSwing a b stiffness dropA tiltA dropB tiltB →
          (∃ t, tiltB t - tiltA t ≠ 0) → IsPeriodOf period fun t => tiltB t - tiltA t :=
  ⟨fun _ _ hl hk hm => held_period_exact hl hk hm,
    fun _ _ _ ha hb hk hm => free_period_exact ha hb hk hm⟩

/-- `R15-R10`: 하중과 균형을 이룬 기체에 접합을 더해 다시 균형을 이루면, 하중이 미는 쪽으로 움직인 만큼은 늘지 않는다. -/
theorem «R15-R10» : ∀ (ties added : List Tie) (held : ℕ → Prop) (centers : ℕ → Planar)
    (pushes : List Push) (before after : ℕ → Move), TiesSound (ties ++ added) →
    Rests ties held centers pushes before → Rests (ties ++ added) held centers pushes after →
    0 ≤ yielding pushes after ∧ yielding pushes after ≤ yielding pushes before :=
  fun _ _ _ _ _ _ _ hs hb ha => added_ties_yield_less hs hb ha
