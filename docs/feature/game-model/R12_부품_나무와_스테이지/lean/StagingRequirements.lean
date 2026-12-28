/-
R12 부품 나무와 스테이지 — 요구사항 ID 이름의 정리.

이 정리들이 증명하는 것은 `StagingModel`에 Lean으로 쓴 게임 모델의 성질이다. 게임이 그 모델대로 움직인다는 것은 증명하지
않는다.

다른 스펙은 이 모듈을 import하지 않는다. 영역이 달라도 요구사항 ID가 같을 수 있어 이름이 겹친다. 여기의 정리는
`StagingModel`에 요구사항 ID가 아닌 이름으로 있는 정리에서 증명한다.
-/
import StagingModel

open StagingModel

/-- `R12-R6`: 부품의 기본 번호는 0 이상이다. -/
theorem «R12-R6» : ∀ (c : Craft), c.IsTree → ∀ (settings : Nat → StageSettings), ∀ part ∈ c.parts,
    0 ≤ defaultStage settings (c.path part) :=
  fun _ h settings _ hp => defaultStage_nonneg h settings hp

/-- `R12-R7`: 아이콘이 있고 스테이지가 켜진 부품의 번호는 정해진 번호이고, 정해진 번호가 없으면 기본 번호다. -/
theorem «R12-R7» : ∀ (c : Craft) (settings : Nat → StageSettings) (placed : Nat → Option Int)
    (part : Nat), (settings part).hasIcon = true → (settings part).isOn = true →
    (∀ number, placed part = some number → c.stageOf settings placed part = number) ∧
      (placed part = none →
        c.stageOf settings placed part = defaultStage settings (c.path part)) := by
  intro c settings placed part h1 h2
  rw [stageOf_staged c settings placed (by simp [StageSettings.isStaged, h1, h2])]
  exact ⟨fun number h => by simp [h], fun h => by simp [h]⟩

/-- `R12-R8`: 번호를 물려줄 때, 아이콘이 없거나 스테이지가 꺼진 부품이 받는 번호는 뿌리까지의 길에서 가장 가까운, 아이콘이 있고
스테이지가 켜졌고 번호를 물려주는 부품의 번호다. 그런 부품이 없으면 -1이다. -/
theorem «R12-R8» : ∀ (c : Craft) (settings : Nat → StageSettings) (placed : Nat → Option Int)
    (part : Nat), ¬((settings part).hasIcon = true ∧ (settings part).isOn = true) →
    let passes := fun q =>
      (settings q).hasIcon = true ∧ (settings q).isOn = true ∧ (settings q).passesDown = true
    (∀ (near above : List Nat) (source : Nat), c.path part = near ++ source :: above →
        (∀ q ∈ near, ¬passes q) → passes source →
          c.stageOf settings placed part = c.stageOf settings placed source) ∧
      ((∀ q ∈ c.path part, ¬passes q) → c.stageOf settings placed part = -1) := by
  intro c settings placed part h passes
  have hoff : (settings part).isStaged = false := by
    simpa [StageSettings.isStaged] using h
  have hiff : ∀ q, ((settings q).isStaged && (settings q).passesDown) = true ↔ passes q := by
    intro q
    simp [StageSettings.isStaged, passes, and_assoc]
  constructor
  · intro near above source hpath hnear hs
    exact stageOf_passed c settings placed hoff hpath
      (fun q hq => Bool.eq_false_iff.mpr fun hx => hnear q hq ((hiff q).mp hx)) ((hiff source).mpr hs)
  · intro hnone
    exact stageOf_unpassed c settings placed hoff
      fun q hq => Bool.eq_false_iff.mpr fun hx => hnone q hq ((hiff q).mp hx)

/-- `R12-R10`: 빈 번호를 당겨도 쓰인 번호의 크고 작은 차례는 그대로다. -/
theorem «R12-R10» : ∀ (used : List Int), ∀ one ∈ used, ∀ other ∈ used,
    (closedStage used one < closedStage used other ↔ one < other) :=
  fun _ _ h1 _ h2 => closedStage_lt_iff h1 h2

/-- `R12-R11`: 당긴 번호는 0부터, 쓰인 서로 다른 번호의 개수보다 1 작은 수까지 빈 곳 없이 이어진다. -/
theorem «R12-R11» : ∀ (used : List Int) (number : Int),
    (∃ one ∈ used, closedStage used one = number) ↔ 0 ≤ number ∧ number < used.dedup.length :=
  closedStage_range

/-- `R12-R15`: 켜기가 막혀 있거나 지금 스테이지가 0이면 아무 부품도 켜지지 않는다. -/
theorem «R12-R15» : ∀ (v : StagedCraft) (isBlocked : Bool), isBlocked = true ∨ v.current = 0 →
    v.litParts isBlocked = [] := by
  rintro v isBlocked (rfl | h)
  · exact litParts_blocked v
  · exact litParts_last v h isBlocked

/-- `R12-R19`: 부모가 있는 부품을 끊으면 기체가 두 나무로 갈라진다. 부품은 빠지거나 겹치지 않고, 새 기체에는 끊긴 부품과 그
아래 가지가 들고, 새 뿌리는 끊긴 부품이고, 남은 쪽의 뿌리는 옛 뿌리다. 끊긴 부품이 아니면 부모도 그대로다. -/
theorem «R12-R19» : ∀ (c : Craft), c.IsTree → ∀ part, (c.parent part).isSome = true →
    ∃ rest piece : Craft, c.cut part = [rest, piece] ∧ rest.IsTree ∧ piece.IsTree ∧
      (rest.parts ++ piece.parts).Perm c.parts ∧ (rest.parts ++ piece.parts).Nodup ∧
      (∀ q, q ∈ piece.parts ↔ q ∈ c.parts ∧ part ∈ c.path q) ∧
      rest.root = c.root ∧ piece.root = part ∧ piece.parent part = none ∧
      (∀ q ∈ rest.parts, rest.parent q = c.parent q) ∧
      ∀ q ∈ piece.parts, q ≠ part → piece.parent q = c.parent q := by
  intro c h part hs
  obtain ⟨above, ha⟩ := Option.isSome_iff_exists.mp hs
  have hw := h.without_spec hs
  have hb := h.branch_spec (h.mem_of_parent ha).1
  have hp := h.cut_parts part
  exact ⟨c.without part, c.branch part, Craft.cut_some hs, hw.1, hb.1, hp.1, hp.2,
    fun _ => Craft.mem_branch, rfl, rfl, hb.2.1, fun q hq => (hw.2 q hq).1, hb.2.2.1⟩

/-- `R12-R20`: 여러 부품을 끊은 결과로 갈라진 기체들은 끊는 차례와 상관없이 같다. -/
theorem «R12-R20» : ∀ (c : Craft), c.IsTree → ∀ (cuts reordered : List Nat), cuts.Perm reordered →
    (cutEach [c] cuts).Perm (cutEach [c] reordered) :=
  fun _ h _ _ hp => cutEach_perm (by simpa using h) hp

/-- `R12-R24`: 서로 다른 두 기체가 도킹하면 한 나무가 된다. 부품은 두 기체의 것을 합친 것이고, 뿌리는 남는 기체의 뿌리다. -/
theorem «R12-R24» : ∀ (stays goes : Craft), stays.IsTree → goes.IsTree →
    (∀ q ∈ stays.parts, q ∉ goes.parts) →
    ∀ stayingPart ∈ stays.parts, ∀ goingPart ∈ goes.parts,
      (stays.couple goes stayingPart goingPart).IsTree ∧
        (stays.couple goes stayingPart goingPart).parts = stays.parts ++ goes.parts ∧
        (stays.couple goes stayingPart goingPart).root = stays.root :=
  fun _ _ hs hg hd _ h1 _ h2 => couple_isTree hs hg hd h1 h2

/-- `R12-R27`: 도킹한 두 부품을 떼면 두 기체의 부품 나무가 도킹하기 전과 같다. 두 부품을 어느 차례로 적어도 같다. -/
theorem «R12-R27» : ∀ (stays goes : Craft), stays.IsTree → goes.IsTree →
    (∀ q ∈ stays.parts, q ∉ goes.parts) →
    ∀ stayingPart ∈ stays.parts, ∀ goingPart ∈ goes.parts,
      (stays.couple goes stayingPart goingPart).uncouple goingPart stayingPart goes.root =
          (stays, goes) ∧
        (stays.couple goes stayingPart goingPart).uncouple stayingPart goingPart goes.root =
          (stays, goes) :=
  fun _ _ hs hg hd _ h1 _ h2 => couple_uncouple hs hg hd h1 h2

/-- `R12-R28`: 도킹은 빈 번호를 당기기 전까지 아이콘이 있고 스테이지가 켜진 부품의 번호를 바꾸지 않는다. -/
theorem «R12-R28» : ∀ (stays goes : StagedCraft),
    (∀ q ∈ stays.craft.parts, q ∉ goes.craft.parts) →
    ∀ stayingPart ∈ stays.craft.parts, ∀ goingPart ∈ goes.craft.parts,
      (∀ part ∈ stays.craft.parts, (stays.settings part).isStaged = true →
          (stays.couple goes stayingPart goingPart).number part = stays.number part) ∧
        ∀ part ∈ goes.craft.parts, (goes.settings part).isStaged = true →
          (stays.couple goes stayingPart goingPart).number part = goes.number part :=
  fun stays goes hd stayingPart _ goingPart h2 =>
    let spec := couple_number stays goes stayingPart goingPart hd
    ⟨spec.1, spec.2 h2⟩

/-- `R12-R31`: 스테이지를 큰 번호부터 켜면, 부품은 떨어지는 번호보다 큰 번호까지 켠 동안 옛 뿌리 쪽에 남고, 떨어지는 번호를 켠 뒤에는
남지 않는다. 떨어지는 번호가 -1이면 0까지 켜도 남는다. -/
theorem «R12-R31» : ∀ (c : Craft), c.IsTree → ∀ cuts : List CutPoint,
    (∀ k ∈ cuts, (c.parent k.part).isSome = true) → ∀ part ∈ c.parts, ∀ stage : Int, 0 ≤ stage →
      (part ∈ (c.trimEach (cutsThrough cuts stage)).parts ↔ c.dropStage cuts part < stage) :=
  fun _ h _ hcuts _ hp _ hstage => dropStage_spec h hcuts hp hstage
