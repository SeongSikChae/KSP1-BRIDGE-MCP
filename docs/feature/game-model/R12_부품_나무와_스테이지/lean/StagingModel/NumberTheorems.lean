module

public import StagingModel.Separation
public import StagingModel.CoupleTheorems
public import Mathlib.Data.Finset.Card
public import Mathlib.Data.Int.Order.Basic

/-! 스테이지 번호의 성질. -/

@[expose] public section

namespace StagingModel

theorem StageSettings.ownDefault_nonneg (s : StageSettings) (arriving : Int) :
    0 ≤ s.ownDefault arriving := by
  unfold StageSettings.ownDefault
  split <;> omega

theorem defaultStage_nonneg {c : Craft} (h : c.IsTree) (settings : Nat → StageSettings) {part : Nat}
    (hp : part ∈ c.parts) : 0 ≤ defaultStage settings (c.path part) := by
  have hhead := (h.path_spec hp).2.1
  cases hl : c.path part with
  | nil => simp [hl] at hhead
  | cons q above => exact StageSettings.ownDefault_nonneg _ _

theorem stageOf_staged (c : Craft) (settings : Nat → StageSettings) (placed : Nat → Option Int)
    {part : Nat} (h : (settings part).isStaged = true) :
    c.stageOf settings placed part = (placed part).getD (defaultStage settings (c.path part)) := by
  simp [Craft.stageOf, Craft.inherit, h]

theorem passedStage_first {settings : Nat → StageSettings} {number : Nat → Int} {source : Nat}
    {above : List Nat} (hs : ((settings source).isStaged && (settings source).passesDown) = true) :
    ∀ {near : List Nat},
      (∀ q ∈ near, ((settings q).isStaged && (settings q).passesDown) = false) →
      passedStage settings number (near ++ source :: above) = number source
  | [], _ => by simp [passedStage, hs]
  | q :: near, h => by
    rw [List.cons_append, passedStage, h q (by simp)]
    exact passedStage_first hs fun r hr => h r (List.mem_cons_of_mem _ hr)

theorem passedStage_none {settings : Nat → StageSettings} {number : Nat → Int} :
    ∀ {path : List Nat},
      (∀ q ∈ path, ((settings q).isStaged && (settings q).passesDown) = false) →
      passedStage settings number path = -1
  | [], _ => rfl
  | q :: path, h => by
    rw [passedStage, h q (by simp)]
    exact passedStage_none fun r hr => h r (List.mem_cons_of_mem _ hr)

/-- 자기 번호가 없는 부품은 아이콘이 있고 스테이지가 켜졌고 번호를 물려주는 가장 가까운 위쪽 부품 `source`와 번호가 같다. -/
theorem stageOf_passed (c : Craft) (settings : Nat → StageSettings) (placed : Nat → Option Int)
    {part source : Nat} {near above : List Nat} (h : (settings part).isStaged = false)
    (hpath : c.path part = near ++ source :: above)
    (hnear : ∀ q ∈ near, ((settings q).isStaged && (settings q).passesDown) = false)
    (hs : ((settings source).isStaged && (settings source).passesDown) = true) :
    c.stageOf settings placed part = c.stageOf settings placed source := by
  have hstaged : (settings source).isStaged = true := (Bool.and_eq_true_iff.mp hs).1
  rw [stageOf_staged c settings placed hstaged]
  simp [Craft.stageOf, Craft.inherit, h, hpath, passedStage_first hs hnear]

theorem stageOf_unpassed (c : Craft) (settings : Nat → StageSettings) (placed : Nat → Option Int)
    {part : Nat} (h : (settings part).isStaged = false)
    (hpath : ∀ q ∈ c.path part, ((settings q).isStaged && (settings q).passesDown) = false) :
    c.stageOf settings placed part = -1 := by
  simp [Craft.stageOf, Craft.inherit, h, passedStage_none hpath]

/-! ### 당긴 번호 -/

theorem closedStage_eq_card (used : List Int) (number : Int) :
    closedStage used number = ((used.toFinset.filter (· < number)).card : Int) := by
  have : (used.toFinset.filter (· < number)) = (used.dedup.filter fun q => q < number).toFinset := by
    ext q; simp
  rw [closedStage, this, List.toFinset_card_of_nodup (used.nodup_dedup.filter _)]

theorem closedStage_lt {used : List Int} {one other : Int} (h1 : one ∈ used) (h : one < other) :
    closedStage used one < closedStage used other := by
  rw [closedStage_eq_card, closedStage_eq_card, Nat.cast_lt]
  refine Finset.card_lt_card (Finset.ssubset_iff_of_subset ?_ |>.mpr ⟨one, ?_, ?_⟩)
  · intro q hq
    rw [Finset.mem_filter] at hq ⊢
    exact ⟨hq.1, hq.2.trans h⟩
  · simp [h1, h]
  · simp

/-- 당겨도 번호의 차례가 그대로다. -/
theorem closedStage_lt_iff {used : List Int} {one other : Int} (h1 : one ∈ used)
    (h2 : other ∈ used) : closedStage used one < closedStage used other ↔ one < other := by
  refine ⟨fun h => ?_, closedStage_lt h1⟩
  by_contra hn
  rcases (not_lt.mp hn).lt_or_eq with hx | hx
  · exact absurd (closedStage_lt h2 hx) (not_lt.mpr h.le)
  · simp [hx] at h

/-- 당긴 번호는 0부터 빈 곳 없이 이어진다. -/
theorem closedStage_range (used : List Int) (number : Int) :
    (∃ one ∈ used, closedStage used one = number) ↔ 0 ≤ number ∧ number < used.dedup.length := by
  classical
  set k := used.toFinset.card with hk
  have hlen : used.dedup.length = k := by
    rw [hk, List.card_toFinset]
  let position : Int → Nat := fun q => (used.toFinset.filter (· < q)).card
  have hpos : ∀ q, closedStage used q = (position q : Int) := closedStage_eq_card used
  have himage : used.toFinset.image position = Finset.range k := by
    refine Finset.eq_of_subset_of_card_le ?_ ?_
    · intro n hn
      obtain ⟨q, hq, rfl⟩ := Finset.mem_image.mp hn
      refine Finset.mem_range.mpr (Finset.card_lt_card ?_)
      exact Finset.filter_ssubset.mpr ⟨q, hq, by simp⟩
    · rw [Finset.card_range, Finset.card_image_of_injOn]
      intro a ha b hb hab
      have ha' : a ∈ used := List.mem_toFinset.mp ha
      have hb' : b ∈ used := List.mem_toFinset.mp hb
      have e : closedStage used a = closedStage used b := by
        rw [hpos, hpos]; exact congrArg _ hab
      rcases lt_trichotomy a b with hx | hx | hx
      · exact absurd e (closedStage_lt ha' hx).ne
      · exact hx
      · exact absurd e.symm (closedStage_lt hb' hx).ne
  constructor
  · rintro ⟨q, hq, rfl⟩
    have : position q ∈ Finset.range k :=
      himage ▸ Finset.mem_image_of_mem _ (List.mem_toFinset.mpr hq)
    rw [hpos, hlen]
    exact ⟨Int.natCast_nonneg _, by exact_mod_cast Finset.mem_range.mp this⟩
  · rintro ⟨h0, h1⟩
    obtain ⟨n, rfl⟩ := Int.eq_ofNat_of_zero_le h0
    have : n ∈ used.toFinset.image position := by
      rw [himage, Finset.mem_range]; rw [hlen] at h1; exact_mod_cast h1
    obtain ⟨q, hq, hn⟩ := Finset.mem_image.mp this
    exact ⟨q, List.mem_toFinset.mp hq, by rw [hpos, hn]⟩

/-! ### 켜기 -/

theorem litParts_blocked (v : StagedCraft) : v.litParts true = [] := by simp [StagedCraft.litParts]

theorem litParts_last (v : StagedCraft) (h : v.current = 0) (isBlocked : Bool) :
    v.litParts isBlocked = [] := by simp [StagedCraft.litParts, h]

/-! ### 분리와 도킹 -/

/-- 도킹해도 빈 번호를 당기기 전까지 자기 번호를 갖는 부품의 번호는 저마다 그대로다. -/
theorem couple_number (stays goes : StagedCraft) (stayingPart goingPart : Nat)
    (hd : ∀ q ∈ stays.craft.parts, q ∉ goes.craft.parts) :
    (∀ part ∈ stays.craft.parts, (stays.settings part).isStaged = true →
        (stays.couple goes stayingPart goingPart).number part = stays.number part) ∧
      (goingPart ∈ goes.craft.parts → ∀ part ∈ goes.craft.parts,
        (goes.settings part).isStaged = true →
          (stays.couple goes stayingPart goingPart).number part = goes.number part) := by
  constructor
  · intro part hp hs
    unfold StagedCraft.couple
    split
    · rfl
    · simp [Craft.inherit, hd part hp, hs]
  · intro hg part hp hs
    have : goingPart ∉ stays.craft.parts := fun hx => hd _ hx hg
    unfold StagedCraft.couple
    simp [Craft.inherit, this, hp, hs]

/-- 부품을 차례로 끊은 뒤 옛 뿌리 쪽에 남는 것은 끊긴 부품이 길에 없는 부품이다. -/
theorem trimEach_spec : ∀ (cuts : List Nat) {c : Craft}, c.IsTree →
    (c.trimEach cuts).IsTree ∧ (c.trimEach cuts).root = c.root ∧
      ∀ part, part ∈ (c.trimEach cuts).parts ↔
        part ∈ c.parts ∧ ∀ q ∈ cuts, (c.parent q).isSome → q ∉ c.path part := by
  intro cuts
  induction cuts with
  | nil => intro c h; exact ⟨h, rfl, by simp [Craft.trimEach]⟩
  | cons first rest ih =>
    intro c h
    by_cases hs : (c.parent first).isSome
    · have e : c.trimEach (first :: rest) = (c.without first).trimEach rest := by
        simp [Craft.trimEach, hs]
      obtain ⟨ht, hsame⟩ := h.without_spec hs
      obtain ⟨h1, h2, h3⟩ := ih ht
      rw [e]
      refine ⟨h1, h2, fun part => ?_⟩
      rw [h3]
      constructor
      · rintro ⟨hp, hall⟩
        have hp' := Craft.mem_without.mp hp
        refine ⟨hp'.1, fun q hq hqs hmem => ?_⟩
        rcases List.mem_cons.mp hq with rfl | hq
        · exact hp'.2 hmem
        · have hqin : q ∈ (c.without first).parts := Craft.mem_without.mpr
            ⟨(h.path_spec hp'.1).2.2.2 _ hmem,
              fun hx => hp'.2 (h.isBelow_trans hp'.1 hmem hx)⟩
          exact hall q hq (by rw [(hsame q hqin).1]; exact hqs) (by rw [(hsame part hp).2]; exact hmem)
      · rintro ⟨hp, hall⟩
        have hp' := Craft.mem_without.mpr ⟨hp, hall first (by simp) hs⟩
        refine ⟨hp', fun q hq hqs hmem => ?_⟩
        rw [(hsame part hp').2] at hmem
        have hqin : q ∈ (c.without first).parts := Craft.mem_without.mpr
          ⟨(h.path_spec hp).2.2.2 _ hmem,
            fun hx => hall first (by simp) hs (h.isBelow_trans hp hmem hx)⟩
        exact hall q (List.mem_cons_of_mem _ hq) (by rw [← (hsame q hqin).1]; exact hqs) hmem
    · have e : c.trimEach (first :: rest) = c.trimEach rest := by simp [Craft.trimEach, hs]
      obtain ⟨h1, h2, h3⟩ := ih h
      rw [e]
      refine ⟨h1, h2, fun part => ?_⟩
      rw [h3]
      constructor
      · rintro ⟨hp, hall⟩
        refine ⟨hp, fun q hq hqs => ?_⟩
        rcases List.mem_cons.mp hq with rfl | hq
        · exact absurd hqs hs
        · exact hall q hq hqs
      · exact fun ⟨hp, hall⟩ => ⟨hp, fun q hq => hall q (List.mem_cons_of_mem _ hq)⟩

/-- 옛 뿌리 쪽에 남은 기체는 갈라진 기체들 가운데 하나다. -/
theorem trimEach_mem_cutEach : ∀ (cuts : List Nat) {c : Craft} {crafts : List Craft}, c ∈ crafts →
    c.trimEach cuts ∈ cutEach crafts cuts
  | [], _, _, h => h
  | first :: rest, c, crafts, h => by
    refine trimEach_mem_cutEach rest (crafts := crafts.flatMap (·.cut first))
      (List.mem_flatMap.mpr ⟨c, h, ?_⟩)
    unfold Craft.cut
    by_cases hs : (c.parent first).isSome <;> simp [hs]

theorem foldr_max_lt {bound : Int} {stages : List Int} {limit : Int} (h : bound < limit) :
    stages.foldr max bound < limit ↔ ∀ s ∈ stages, s < limit := by
  induction stages with
  | nil => simpa using h
  | cons s rest ih => simp [ih]

/-- 부품은 떨어지는 번호보다 큰 번호까지 켜는 동안 옛 뿌리 쪽에 남고, 그 번호를 켜면 떨어진다. -/
theorem dropStage_spec {c : Craft} (h : c.IsTree) {cuts : List CutPoint}
    (hcuts : ∀ k ∈ cuts, (c.parent k.part).isSome) {part : Nat} (hp : part ∈ c.parts) {stage : Int}
    (hstage : 0 ≤ stage) :
    part ∈ (c.trimEach (cutsThrough cuts stage)).parts ↔ c.dropStage cuts part < stage := by
  rw [(trimEach_spec _ h).2.2, Craft.dropStage, foldr_max_lt (by omega)]
  constructor
  · rintro ⟨-, hall⟩ s hs
    obtain ⟨k, hk, rfl⟩ := List.mem_map.mp hs
    obtain ⟨hk, hb⟩ := List.mem_filter.mp hk
    by_contra hn
    refine hall k.part (List.mem_map.mpr ⟨k, List.mem_filter.mpr ⟨hk, ?_⟩, rfl⟩) (hcuts k hk)
      (Craft.isBelow_iff.mp hb)
    simpa using hn
  · refine fun hall => ⟨hp, fun q hq _ hmem => ?_⟩
    obtain ⟨k, hk, rfl⟩ := List.mem_map.mp hq
    obtain ⟨hk, hle⟩ := List.mem_filter.mp hk
    have := hall k.stage (List.mem_map.mpr
      ⟨k, List.mem_filter.mpr ⟨hk, Craft.isBelow_iff.mpr hmem⟩, rfl⟩)
    simp at hle
    omega

end StagingModel
