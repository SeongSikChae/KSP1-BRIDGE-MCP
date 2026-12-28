import SituationModel.Loading
import SituationModel.Saving

/-! 불러오기와 물리 붙들기, 저장할 수 있는 조건, 저장에서 빠지는 잔해에 관한 정리. -/

namespace SituationModel

open OrbitModel WarpModel

/-- 불러오거나 내린 뒤, 활성 기체인지와 거리가 그대로면 상황이 바뀌어도 되돌아가지 않는다. -/
theorem nextLoaded_stable (isActive : Bool) (n later : Neighbor ℝ) (isLoaded : Bool)
    (hd : later.distance = n.distance) (hc : nextLoaded isActive n isLoaded ≠ isLoaded) :
    nextLoaded isActive later (nextLoaded isActive n isLoaded) = nextLoaded isActive n isLoaded := by
  have hl : ∀ s, ((loadDistance s : ℕ) : ℝ) = 2250 := fun s => by simp [loadDistance]
  have hu : ∀ s, (2500 : ℝ) ≤ ((unloadDistance s : ℕ) : ℝ) := fun s => by
    cases s <;> norm_num [unloadDistance]
  cases isActive
  · cases isLoaded
    · have hnear : n.distance < 2250 := by
        simpa [nextLoaded, hl] using hc
      simp [nextLoaded, hl, hd, hnear]
    · have h : ((unloadDistance n.situation : ℕ) : ℝ) < n.distance ∧ 2250 ≤ n.distance := by
        simpa [nextLoaded, hl] using hc
      simp [nextLoaded, hl, hd, h.1, h.2]
  · simp [nextLoaded]

/-- 붙드는 조건이 하나라도 있으면 레일에 있는 기체는 레일에 남는다. -/
theorem heldMode_rails (x : ReleaseCheck) (next : Mode)
    (h : x.isSwitchHeld = true ∨ x.isLoaded = false ∨
      (x.frames < (if x.isLanded then 75 else 25) ∧ x.hasGroundPart = false) ∨
      ((x.isLanded = true ∨ x.isSplashed = true) ∧ x.usesRotatingFrame = false)) :
    heldMode x .rails next = .rails := by
  have hf : x.isFree = false := by
    rcases h with h | h | ⟨h, hg⟩ | ⟨h | h, hr⟩
    · simp [ReleaseCheck.isFree, h]
    · simp [ReleaseCheck.isFree, h]
    · have : isHoldOver x.isLanded x.frames = false := decide_eq_false (not_le.mpr h)
      simp [ReleaseCheck.isFree, this, hg]
    · simp [ReleaseCheck.isFree, h, hr]
    · simp [ReleaseCheck.isFree, h, hr]
  simp [heldMode, hf]

/-- 저장할 수 있는 조건. -/
theorem block_eq_none_iff (x : SaveReading ℝ) :
    x.block = none ↔ x.isDestroyed = true ∨
      (x.isOnLadder = false ∧ x.hasAnyOnLadder = false ∧ x.situation ≠ .flying ∧
        (x.situation = .subOrbital → 500 ≤ x.distance ∨ x.distance = -1) ∧
        (x.isLandedOrSplashed = false → x.geeForce ≤ 1 / 10) ∧
        (x.isLandedOrSplashed = true → x.surfaceSpeedSquared ≤ 9 / 100)) := by
  have h500 : (Num.ofNat 500 : ℝ) = 500 := by
    change ((500 : ℕ) : ℝ) = 500
    norm_num
  have h01 : (decimal 1 1 : ℝ) = 1 / 10 := by
    change ((1 : ℕ) : ℝ) / ((10 ^ 1 : ℕ) : ℝ) = _
    norm_num
  have h09 : (decimal 9 2 : ℝ) = 9 / 100 := by
    change ((9 : ℕ) : ℝ) / ((10 ^ 2 : ℕ) : ℝ) = _
    norm_num
  have hm : IsMissing x.distance ↔ x.distance = -1 := by
    have : (missing : ℝ) = -1 := by
      change -((1 : ℕ) : ℝ) = -1
      norm_num
    unfold IsMissing
    rw [this, not_lt, not_lt]
    exact ⟨fun h => le_antisymm h.2 h.1, fun h => by rw [h]; exact ⟨le_rfl, le_rfl⟩⟩
  have hc : x.distance < 500 ∧ ¬IsMissing x.distance ↔ ¬(500 ≤ x.distance ∨ x.distance = -1) := by
    rw [hm, not_or, not_le]
  unfold SaveReading.block
  rw [h500, h01, h09]
  simp only [hc, ← not_lt (a := (1 / 10 : ℝ)), ← not_lt (a := (9 / 100 : ℝ))]
  by_cases near : 500 ≤ x.distance ∨ x.distance = -1 <;>
    by_cases pushed : 1 / 10 < x.geeForce <;>
    by_cases moving : 9 / 100 < x.surfaceSpeedSquared <;>
    simp only [near, pushed, moving] <;>
    cases x.isDestroyed <;> cases x.isOnLadder <;> cases x.hasAnyOnLadder <;>
    cases x.isLandedOrSplashed <;> cases x.situation <;> simp

/-! ## 저장에서 빠지는 잔해 -/

theorem dropExpendable_split (excess : Nat) (vessels : List StoredVessel) :
    ∃ front back, vessels = front ++ back ∧
      dropExpendable excess vessels = front.filter (fun v => !v.isExpendable) ++ back := by
  induction vessels generalizing excess with
  | nil => exact ⟨[], [], rfl, by cases excess <;> rfl⟩
  | cons v rest ih =>
    cases excess with
    | zero => exact ⟨[], v :: rest, rfl, rfl⟩
    | succ excess =>
      cases hv : v.isExpendable
      · obtain ⟨front, back, h1, h2⟩ := ih (excess + 1)
        exact ⟨v :: front, back, by rw [h1]; rfl, by simp [dropExpendable, hv, h2]⟩
      · obtain ⟨front, back, h1, h2⟩ := ih excess
        exact ⟨v :: front, back, by rw [h1]; rfl, by simp [dropExpendable, hv, h2]⟩

theorem dropExpendable_length (excess : Nat) (vessels : List StoredVessel) :
    (dropExpendable excess vessels).length =
      vessels.length - min excess (vessels.countP StoredVessel.isExpendable) := by
  induction vessels generalizing excess with
  | nil => cases excess <;> rfl
  | cons v rest ih =>
    have hle : rest.countP StoredVessel.isExpendable ≤ rest.length := List.countP_le_length
    cases excess with
    | zero => simp [dropExpendable]
    | succ excess =>
      cases hv : v.isExpendable
      · simp only [dropExpendable, hv, Bool.false_eq_true, ite_false, List.length_cons, ih,
          List.countP_cons, Nat.add_zero]
        omega
      · simp only [dropExpendable, hv, List.length_cons, ih, List.countP_cons, ite_true]
        omega

/-- 저장에서 빠지는 것은 먼저 더해진 것부터 어느 곳까지의, 빠질 수 있는 기체 전부다. -/
theorem savedVessels_split (limit : Option Nat) (vessels : List StoredVessel) :
    ∃ front back, vessels = front ++ back ∧
      savedVessels limit vessels = front.filter (fun v => !v.isExpendable) ++ back := by
  cases limit with
  | none => exact ⟨[], vessels, rfl, rfl⟩
  | some limit => exact dropExpendable_split _ _

/-- 저장에 남는 기체의 수. -/
theorem savedVessels_length (limit : Nat) (vessels : List StoredVessel) :
    (savedVessels (some limit) vessels).length =
      min vessels.length (max limit (vessels.countP fun v => !v.isExpendable)) := by
  have h : vessels.length = vessels.countP StoredVessel.isExpendable +
      vessels.countP fun v => !v.isExpendable := by
    simpa using List.length_eq_countP_add_countP StoredVessel.isExpendable (l := vessels)
  rw [savedVessels, dropExpendable_length]
  omega

end SituationModel
