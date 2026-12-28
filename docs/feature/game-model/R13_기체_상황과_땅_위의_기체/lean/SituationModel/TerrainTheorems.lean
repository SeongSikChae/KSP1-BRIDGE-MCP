module

public import SituationModel.Terrain

/-! 지형 높이의 상한과 지형 아래로 내려간 기체의 제거에 관한 정리. -/

public section

namespace SituationModel

open OrbitModel

/-- 단계마다 표면을 스스로 말한 최고보다 많이 올리지 않으면, 표면은 게임이 쓰는 최고 반지름을 넘지 않는다. -/
theorem surfaceRadius_le_highestRadius (radius : ℝ) (steps : List (TerrainStep ℝ))
    (h : ∀ step ∈ steps, step.change ≤ step.declared) :
    surfaceRadius radius steps ≤ highestRadius radius steps := by
  suffices ∀ (steps : List (TerrainStep ℝ)) (low high : ℝ), low ≤ high →
      (∀ step ∈ steps, step.change ≤ step.declared) →
      surfaceRadius low steps ≤ highestRadius high steps from this steps radius radius le_rfl h
  intro steps
  induction steps with
  | nil => intro low high hle _; exact hle
  | cons step rest ih =>
    intro low high hle hs
    exact ih _ _ (add_le_add hle (hs step List.mem_cons_self))
      fun s hmem => hs s (List.mem_cons_of_mem _ hmem)

/-- 기체가 제거되는 것은 땅이나 물에 닿아 있지 않고, 물리를 붙드는 프레임이 끝났고, 고도가 한계보다 낮은 것과 같다. -/
theorem burial_ne_spared_iff (x : DepthCheck ℝ) :
    x.burial ≠ .spared ↔
      x.isLandedOrSplashed = false ∧ x.isHoldOver = true ∧ x.altitude < x.lowest := by
  unfold DepthCheck.burial
  cases x.isLandedOrSplashed <;> cases x.isHoldOver <;> by_cases h : x.altitude < x.lowest <;>
    cases x.isLoaded <;> simp [h]

/-- 제거 한계는 지형의 고도이고, 그것이 −1이면 불러온 기체는 −250 m, 아니면 −0.1 m다. -/
theorem lowest_eq (x : DepthCheck ℝ) :
    (x.terrain ≠ -1 → x.lowest = x.terrain) ∧
      (x.terrain = -1 → x.lowest = if x.isLoaded then -250 else -(1 / 10)) := by
  have hm : (missing : ℝ) = -1 := by
    change -((1 : ℕ) : ℝ) = -1
    norm_num
  have hi : IsMissing x.terrain ↔ x.terrain = -1 := by
    unfold IsMissing
    rw [hm, not_lt, not_lt]
    constructor
    · rintro ⟨h1, h2⟩; exact le_antisymm h2 h1
    · rintro h; rw [h]; exact ⟨le_rfl, le_rfl⟩
  have h1 : (-Num.ofNat 250 : ℝ) = -250 := by
    change -((250 : ℕ) : ℝ) = -250
    norm_num
  have h2 : (-decimal 1 1 : ℝ) = -(1 / 10) := by
    change -(((1 : ℕ) : ℝ) / ((10 ^ 1 : ℕ) : ℝ)) = _
    norm_num
  constructor
  · intro h
    simp [DepthCheck.lowest, hi, h]
  · intro h
    simp only [DepthCheck.lowest, hi.mpr h, ite_true, h1, h2]

end SituationModel
