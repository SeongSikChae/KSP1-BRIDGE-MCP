/-
R18 물에 내린 기체 — 요구사항 ID 이름의 정리.

이 정리들이 증명하는 것은 `WaterModel`에 Lean으로 쓴 게임 모델의 성질이다. 게임이 그 모델대로 움직인다는 것은 증명하지
않는다.

다른 스펙은 이 모듈을 import하지 않는다. 영역이 달라도 요구사항 ID가 같을 수 있어 이름이 겹친다. 같은 정리가
`WaterModel`에 요구사항 ID가 아닌 이름으로 있다.
-/
import WaterModel

open WaterModel OrbitModel DescentModel

/-- `R18-R3`: 잠긴 비율은 0과 1 사이이고, 같은 자세로 더 가라앉아도 줄지 않는다. -/
theorem «R18-R3» : ∀ (p : BuoyantPart ℝ) (up : V3 ℝ),
    (∀ altitude, 0 ≤ p.share ⟨up, altitude⟩ ∧ p.share ⟨up, altitude⟩ ≤ 1) ∧
    ∀ low high, low ≤ high → p.share ⟨up, high⟩ ≤ p.share ⟨up, low⟩ :=
  fun p up => ⟨fun altitude => share_bounds p ⟨up, altitude⟩, fun _ _ => share_le_of_sink p up⟩

/-- `R18-R5`: 어느 부품의 기준점도 상자의 가장 얕은 곳에 있지 않은 자세에서, 부력이 무게와 같은 높이가 있는 것은 무게가 다 잠겼을
때의 부력 이하인 것과 같다. -/
theorem «R18-R5» : ∀ (v : FloatingVessel ℝ) (gravity density : ℝ) (up : V3 ℝ),
    (∀ p ∈ v.parts, p.IsPhysical ∧ p.HasDeepReference up) → 0 < v.mass → 0 < gravity →
    0 < density →
    ((∃ altitude, v.netForce gravity density ⟨up, altitude⟩ = 0) ↔
      gravity * v.mass ≤ gravity * v.fullMass density) :=
  fun v _ _ up sound mass weighs water => exists_balanced_iff v up sound water weighs mass

/-- `R18-R11`: 착수 속력이 충돌 한계의 1.2배 이하이면 어느 방향이든 부서지지 않고, 12배를 넘으면 어느 방향이든 부서진다. -/
theorem «R18-R11» : ∀ (tolerance : ℝ) (up velocity : V3 ℝ), up.dot up = 1 →
    (velocity.norm ≤ tolerance * 1.2 → breaksOnEntry tolerance up velocity = false) ∧
    (tolerance * 12 < velocity.norm → breaksOnEntry tolerance up velocity = true) :=
  fun tolerance up velocity unit =>
    ⟨not_breaksOnEntry tolerance up velocity unit, breaksOnEntry_of_fast tolerance up velocity⟩

/-- `R18-R13`: 잠긴 부품의 정압이 한계 압력을 넘는 것은 한계 깊이보다 깊은 것과 같다. -/
theorem «R18-R13» : ∀ seaPressure limit gravity density depth : ℝ, 0 < gravity → 0 < density →
    ((⟨true, limit⟩ : LoadLimit ℝ).isExceeded
        (partPressure (submergedPressure seaPressure gravity density depth) 0 false) = true ↔
      limitDepth seaPressure gravity density limit < depth) :=
  fun seaPressure limit _ _ depth weighs water =>
    isExceeded_iff_deeper seaPressure limit weighs water depth
