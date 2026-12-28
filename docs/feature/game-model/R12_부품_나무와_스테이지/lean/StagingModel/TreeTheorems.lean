module

public import StagingModel.Tree
public import Mathlib.Data.List.Perm.Basic
public import Mathlib.Data.List.Nodup

/-! 부품 나무를 가르는 것의 성질. -/

@[expose] public section

namespace StagingModel

variable {parent : Nat → Option Nat}

theorem IsPathUp.unique : ∀ {one other : List Nat}, IsPathUp parent one → IsPathUp parent other →
    one.head? = other.head? → one = other
  | [], [], _, _, _ => rfl
  | [], _ :: _, _, _, h => by simp at h
  | _ :: _, [], _, _, h => by simp at h
  | p :: one, q :: other, h1, h2, h => by
    obtain rfl : p = q := by simpa using h
    rw [IsPathUp.unique h1.2 h2.2 (h1.1.symm.trans h2.1)]

theorem IsPathUp.of_append : ∀ {front back : List Nat}, IsPathUp parent (front ++ back) →
    IsPathUp parent back
  | [], _, h => h
  | _ :: _, _, h => IsPathUp.of_append (front := _) h.2

theorem IsPathUp.nodup : ∀ {up : List Nat}, IsPathUp parent up → up.Nodup
  | [], _ => List.nodup_nil
  | p :: above, h => by
    refine List.nodup_cons.mpr ⟨fun hp => ?_, IsPathUp.nodup h.2⟩
    obtain ⟨front, back, rfl⟩ := List.append_of_mem hp
    have := IsPathUp.unique h (IsPathUp.of_append (front := p :: front) h) rfl
    have := congrArg List.length this
    simp at this
    omega

theorem climb_eq : ∀ {limit : Nat} {up : List Nat} {part : Nat}, IsPathUp parent up →
    up.head? = some part → up.length ≤ limit → climb parent limit part = up
  | _, [], _, _, h, _ => by simp at h
  | 0, _ :: _, _, _, _, h => by simp at h
  | limit + 1, p :: above, part, hup, h, hlen => by
    obtain rfl : p = part := by simpa using h
    rw [climb, hup.1]
    cases above with
    | nil => rfl
    | cons q rest => simp [climb_eq hup.2 rfl (by simpa using hlen)]

namespace Craft

variable {c : Craft}

/-- 뿌리까지의 길을 이루는 것이 무엇인지. -/
theorem IsTree.path_spec (h : c.IsTree) {part : Nat} (hp : part ∈ c.parts) :
    IsPathUp c.parent (c.path part) ∧ (c.path part).head? = some part ∧
      (c.path part).getLast? = some c.root ∧ ∀ q ∈ c.path part, q ∈ c.parts := by
  obtain ⟨up, hup, hhead, hlast, hin⟩ := h.reaches part hp
  have : c.path part = up :=
    climb_eq hup hhead (hup.nodup.subperm hin).length_le
  rw [this]
  exact ⟨hup, hhead, hlast, hin⟩

theorem path_eq (h : c.IsTree) {up : List Nat} {part : Nat} (hp : part ∈ c.parts)
    (hup : IsPathUp c.parent up) (hhead : up.head? = some part) : c.path part = up :=
  (h.path_spec hp).1.unique hup ((h.path_spec hp).2.1.trans hhead.symm)

theorem IsTree.root_parent (h : c.IsTree) : c.parent c.root = none := by
  obtain ⟨up, hup, _, hlast, _⟩ := h.reaches _ h.root_mem
  obtain ⟨front, rfl⟩ := List.getLast?_eq_some_iff.mp hlast
  simpa using (hup.of_append).1

theorem IsTree.mem_of_parent (h : c.IsTree) {part above : Nat} (hp : c.parent part = some above) :
    part ∈ c.parts ∧ above ∈ c.parts := by
  have hm : part ∈ c.parts := by
    by_contra hn
    simp [h.outside _ hn] at hp
  refine ⟨hm, ?_⟩
  obtain ⟨hup, hhead, _, hin⟩ := h.path_spec hm
  cases hl : c.path part with
  | nil => simp [hl] at hhead
  | cons q rest =>
    rw [hl] at hup hhead hin
    obtain rfl : q = part := by simpa using hhead
    have := hup.1.symm.trans hp
    exact hin _ (List.mem_cons_of_mem _ (List.mem_of_mem_head? this))

/-- 부모가 있는 부품의 길은 자신 뒤에 부모의 길을 이은 것이다. -/
theorem IsTree.path_cons (h : c.IsTree) {part above : Nat} (hp : c.parent part = some above) :
    c.path part = part :: c.path above := by
  obtain ⟨hm, ha⟩ := h.mem_of_parent hp
  obtain ⟨hup, hhead, _, _⟩ := h.path_spec ha
  exact path_eq h hm ⟨hp.trans hhead.symm, hup⟩ rfl

theorem IsTree.path_root (h : c.IsTree) : c.path c.root = [c.root] :=
  path_eq h h.root_mem ⟨h.root_parent, trivial⟩ rfl

theorem IsTree.eq_root (h : c.IsTree) {part : Nat} (hp : part ∈ c.parts)
    (hn : c.parent part = none) : part = c.root := by
  have hup := path_eq h hp (up := [part]) ⟨hn, trivial⟩ rfl
  have := (h.path_spec hp).2.2.1
  simpa [hup] using this

/-- 뿌리에서부터의 귀납법. -/
theorem IsTree.induction (h : c.IsTree) {motive : Nat → Prop} (root : motive c.root)
    (child : ∀ part above, c.parent part = some above → motive above → motive part) :
    ∀ part ∈ c.parts, motive part := by
  intro part hp
  obtain ⟨up, hup, hhead, -, hin⟩ := h.reaches part hp
  induction up generalizing part with
  | nil => simp at hhead
  | cons q rest ih =>
    obtain rfl : q = part := by simpa using hhead
    cases rest with
    | nil => rw [h.eq_root hp hup.1]; exact root
    | cons above rest =>
      exact child _ above hup.1
        (ih above (hin _ (by simp)) hup.2 rfl fun r hr => hin r (List.mem_cons_of_mem _ hr))

theorem isBelow_iff {branch part : Nat} : c.isBelow branch part = true ↔ branch ∈ c.path part := by
  simp [isBelow]

theorem IsTree.self_mem_path (h : c.IsTree) {part : Nat} (hp : part ∈ c.parts) :
    part ∈ c.path part := List.mem_of_mem_head? (h.path_spec hp).2.1

theorem IsTree.root_mem_path (h : c.IsTree) {part : Nat} (hp : part ∈ c.parts) :
    c.root ∈ c.path part := List.mem_of_getLast? (h.path_spec hp).2.2.1

/-- 길 위의 부품의 길은 그 길의 뒷부분이다. -/
theorem IsTree.path_suffix (h : c.IsTree) {part above : Nat} (hp : part ∈ c.parts)
    (ha : above ∈ c.path part) : ∃ front, c.path part = front ++ c.path above := by
  obtain ⟨front, back, hs⟩ := List.append_of_mem ha
  obtain ⟨hup, _, _, hin⟩ := h.path_spec hp
  exact ⟨front, by rw [path_eq h (hin _ ha) (hs ▸ hup).of_append rfl, hs]⟩

theorem IsTree.isBelow_trans (h : c.IsTree) {low mid high : Nat} (hl : low ∈ c.parts)
    (hm : mid ∈ c.path low) (hh : high ∈ c.path mid) : high ∈ c.path low := by
  obtain ⟨front, hs⟩ := h.path_suffix hl hm
  rw [hs]; exact List.mem_append_right _ hh

theorem IsTree.isBelow_antisymm (h : c.IsTree) {one other : Nat} (hm : one ∈ c.parts)
    (h1 : other ∈ c.path one) (h2 : one ∈ c.path other) : one = other := by
  have ho := (h.path_spec hm).2.2.2 _ h1
  obtain ⟨f1, e1⟩ := h.path_suffix hm h1
  obtain ⟨f2, e2⟩ := h.path_suffix ho h2
  have : f1 = [] := by
    have := congrArg List.length e1
    have := congrArg List.length e2
    simp at *
    exact List.eq_nil_of_length_eq_zero (by omega)
  subst this
  have hs := (h.path_spec hm).2.1
  rw [e1, List.nil_append, (h.path_spec ho).2.1] at hs
  exact (Option.some.inj hs).symm

/-- 한 길 위의 두 부품은 하나가 다른 것의 위에 있다. -/
theorem IsTree.isBelow_total (h : c.IsTree) {part one other : Nat} (hp : part ∈ c.parts)
    (h1 : one ∈ c.path part) (h2 : other ∈ c.path part) :
    one ∈ c.path other ∨ other ∈ c.path one := by
  obtain ⟨f, e⟩ := h.path_suffix hp h1
  rw [e] at h2
  rcases List.mem_append.mp h2 with hf | hb
  · left
    obtain ⟨a, b, rfl⟩ := List.append_of_mem hf
    have ho : other ∈ c.path part := by rw [e]; simp
    have hin := h.path_spec hp
    have : c.path other = other :: b ++ c.path one := by
      refine path_eq h (hin.2.2.2 _ ho) ?_ rfl
      have := hin.1
      rw [e, List.append_assoc] at this
      exact this.of_append
    rw [this]
    exact List.mem_append_right _ (h.self_mem_path (hin.2.2.2 _ h1))
  · exact .inr hb

/-! ### 가르기 -/

theorem sub_parent {root part : Nat} {keeps : Nat → Bool} : (c.sub root keeps).parent part =
    if part ∈ c.parts ∧ keeps part = true ∧ part ≠ root then c.parent part else none := rfl

theorem mem_sub {root part : Nat} {keeps : Nat → Bool} :
    part ∈ (c.sub root keeps).parts ↔ part ∈ c.parts ∧ keeps part = true := by simp [sub]

theorem mem_without {branch part : Nat} :
    part ∈ (c.without branch).parts ↔ part ∈ c.parts ∧ branch ∉ c.path part := by
  simp [without, mem_sub, isBelow]

theorem mem_branch {branch part : Nat} :
    part ∈ (c.branch branch).parts ↔ part ∈ c.parts ∧ branch ∈ c.path part := by
  simp [Craft.branch, mem_sub, isBelow]

/-- 남은 쪽의 부품은 부모도, 뿌리까지의 길도 그대로다. -/
theorem IsTree.without_spec (h : c.IsTree) {branch : Nat} (hb : (c.parent branch).isSome) :
    (c.without branch).IsTree ∧
      ∀ part ∈ (c.without branch).parts, (c.without branch).parent part = c.parent part ∧
        (c.without branch).path part = c.path part := by
  obtain ⟨above, hb⟩ := Option.isSome_iff_exists.mp hb
  have hbp := (h.mem_of_parent hb).1
  have hne : branch ≠ c.root := fun e => by simp [e, h.root_parent] at hb
  have hroot : c.root ∈ (c.without branch).parts :=
    mem_without.mpr ⟨h.root_mem, by simpa [h.path_root] using hne⟩
  have hpar : ∀ part ∈ (c.without branch).parts,
      (c.without branch).parent part = c.parent part := by
    intro part hp
    have hp' := mem_without.mp hp
    by_cases e : part = c.root
    · simp [without, sub_parent, e, h.root_parent]
    · simp [without, sub_parent, hp'.1, e, isBelow, hp'.2]
  have hin : ∀ part ∈ (c.without branch).parts, ∀ q ∈ c.path part,
      q ∈ (c.without branch).parts := by
    intro part hp q hq
    have hp' := mem_without.mp hp
    exact mem_without.mpr ⟨(h.path_spec hp'.1).2.2.2 _ hq,
      fun hx => hp'.2 (h.isBelow_trans hp'.1 hq hx)⟩
  have hup : ∀ up : List Nat, (∀ q ∈ up, q ∈ (c.without branch).parts) → IsPathUp c.parent up →
      IsPathUp (c.without branch).parent up := by
    intro up
    induction up with
    | nil => intros; trivial
    | cons q rest ih =>
      intro hq hup
      exact ⟨(hpar q (hq q (by simp))).trans hup.1,
        ih (fun r hr => hq r (List.mem_cons_of_mem _ hr)) hup.2⟩
  have htree : (c.without branch).IsTree := by
    refine ⟨h.nodup.filter _, hroot, ?_, ?_⟩
    · intro part hp
      rw [mem_without, not_and_or, not_not] at hp
      rcases hp with hp | hp
      · simp [without, sub_parent, hp]
      · simp [without, sub_parent, isBelow, hp]
    · intro part hp
      obtain ⟨hs, hh, hl, _⟩ := h.path_spec (mem_without.mp hp).1
      exact ⟨c.path part, hup _ (hin part hp) hs, hh, hl, hin part hp⟩
  refine ⟨htree, fun part hp => ⟨hpar part hp, ?_⟩⟩
  obtain ⟨hs, hh, _⟩ := h.path_spec (mem_without.mp hp).1
  exact path_eq htree hp (hup _ (hin part hp) hs) hh

/-- 떨어진 가지의 부품은, 끊긴 부품을 빼면 부모가 그대로이고, 길은 끊긴 부품까지로 줄어든다. -/
theorem IsTree.branch_spec (h : c.IsTree) {branch : Nat} (hb : branch ∈ c.parts) :
    (c.branch branch).IsTree ∧ (c.branch branch).parent branch = none ∧
      (∀ part ∈ (c.branch branch).parts, part ≠ branch →
        (c.branch branch).parent part = c.parent part) ∧
      ∀ part ∈ (c.branch branch).parts, ∀ q,
        q ∈ (c.branch branch).path part ↔ q ∈ c.path part ∧ branch ∈ c.path q := by
  have hself := h.self_mem_path hb
  have hroot : branch ∈ (c.branch branch).parts := mem_branch.mpr ⟨hb, hself⟩
  have hnone : (c.branch branch).parent branch = none := by simp [Craft.branch, sub_parent]
  have hpar : ∀ part ∈ (c.branch branch).parts, part ≠ branch →
      (c.branch branch).parent part = c.parent part := by
    intro part hp e
    have hp' := mem_branch.mp hp
    simp [Craft.branch, sub_parent, hp'.1, e, isBelow, hp'.2]
  -- 가지 안의 길
  have key : ∀ part ∈ c.parts, branch ∈ c.path part → ∃ up : List Nat,
      IsPathUp (c.branch branch).parent up ∧ up.head? = some part ∧ up.getLast? = some branch ∧
        ∀ q, q ∈ up ↔ q ∈ c.path part ∧ branch ∈ c.path q := by
    refine h.induction ?_ ?_
    · intro hr
      obtain rfl : branch = c.root := by simpa [h.path_root] using hr
      exact ⟨[c.root], ⟨hnone, trivial⟩, rfl, rfl, fun q => by
        rw [h.path_root]; constructor
        · intro hq; obtain rfl : q = c.root := by simpa using hq
          exact ⟨hq, by simp [h.path_root]⟩
        · exact fun hq => hq.1⟩
    · intro part above hp ih hbr
      have hm := h.mem_of_parent hp
      by_cases e : part = branch
      · subst e
        refine ⟨[part], ⟨hnone, trivial⟩, rfl, rfl, fun q => ?_⟩
        constructor
        · intro hq
          obtain rfl : q = part := by simpa using hq
          exact ⟨hself, hself⟩
        · intro hq
          simp [h.isBelow_antisymm hb hq.1 hq.2]
      · have hba : branch ∈ c.path above := by
          rw [h.path_cons hp] at hbr
          rcases List.mem_cons.mp hbr with hx | hx
          · exact absurd hx.symm e
          · exact hx
        obtain ⟨up, h1, h2, h3, h4⟩ := ih hba
        refine ⟨part :: up, ⟨?_, h1⟩, rfl, ?_, fun q => ?_⟩
        · rw [hpar part (mem_branch.mpr ⟨hm.1, hbr⟩) e, hp, h2]
        · rw [List.getLast?_cons, h3]; rfl
        · rw [List.mem_cons, h4, h.path_cons hp, List.mem_cons]
          constructor
          · rintro (rfl | hq)
            · exact ⟨.inl rfl, hbr⟩
            · exact ⟨.inr hq.1, hq.2⟩
          · rintro ⟨rfl | hq, hb'⟩
            · exact .inl rfl
            · exact .inr ⟨hq, hb'⟩
  have htree : (c.branch branch).IsTree := by
    refine ⟨h.nodup.filter _, hroot, ?_, ?_⟩
    · intro part hp
      rw [mem_branch, not_and_or] at hp
      rcases hp with hp | hp
      · simp [Craft.branch, sub_parent, hp]
      · simp [Craft.branch, sub_parent, isBelow, hp]
    · intro part hp
      have hp' := mem_branch.mp hp
      obtain ⟨up, h1, h2, h3, h4⟩ := key part hp'.1 hp'.2
      refine ⟨up, h1, h2, h3, fun q hq => ?_⟩
      have := (h4 q).mp hq
      exact mem_branch.mpr ⟨(h.path_spec hp'.1).2.2.2 _ this.1, this.2⟩
  refine ⟨htree, hnone, hpar, fun part hp q => ?_⟩
  have hp' := mem_branch.mp hp
  obtain ⟨up, h1, h2, _, h4⟩ := key part hp'.1 hp'.2
  rw [path_eq htree hp h1 h2, h4]

/-- 가르면 부품이 빠지거나 겹치지 않고 두 쪽으로 나뉜다. -/
theorem IsTree.cut_parts (h : c.IsTree) (branch : Nat) :
    ((c.without branch).parts ++ (c.branch branch).parts).Perm c.parts ∧
      ((c.without branch).parts ++ (c.branch branch).parts).Nodup := by
  have hperm : ((c.without branch).parts ++ (c.branch branch).parts).Perm c.parts := by
    refine List.Perm.trans List.perm_append_comm ?_
    have := List.filter_append_perm (c.isBelow branch) c.parts
    simpa [without, Craft.branch, sub] using this
  exact ⟨hperm, hperm.nodup_iff.mpr h.nodup⟩

/-! ### 끊는 순서 -/

theorem sub_sub {r1 r2 : Nat} {k1 k2 : Nat → Bool} (hr : ∀ part, k2 part = true → part = r1 →
    part = r2 ∨ c.parent part = none) :
    (c.sub r1 k1).sub r2 k2 = c.sub r2 fun part => k1 part && k2 part := by
  refine Craft.mk.injEq .. |>.mpr ⟨rfl, ?_, ?_⟩
  · simp [sub, List.filter_filter, Bool.and_comm]
  · funext part
    simp only [mem_sub, sub_parent, Bool.and_eq_true]
    by_cases h1 : part ∈ c.parts <;> by_cases h2 : k1 part = true <;>
      by_cases h3 : k2 part = true <;> by_cases h4 : part = r2 <;>
      by_cases h5 : part = r1 <;> simp_all

theorem sub_congr {root : Nat} {k1 k2 : Nat → Bool} (h : ∀ part ∈ c.parts, k1 part = k2 part) :
    c.sub root k1 = c.sub root k2 := by
  refine Craft.mk.injEq .. |>.mpr ⟨rfl, List.filter_congr h, ?_⟩
  funext part
  by_cases hp : part ∈ c.parts
  · simp [hp, h part hp]
  · simp [hp]

theorem without_sub (root : Nat) (keeps : Nat → Bool) (branch : Nat) :
    (c.sub root keeps).without branch =
      (c.sub root keeps).sub root fun q => !(c.sub root keeps).isBelow branch q := rfl

/-- 갈린 나무에서도 나무다. -/
theorem IsTree.of_mem_cut (h : c.IsTree) {part : Nat} {piece : Craft} (hm : piece ∈ c.cut part) :
    piece.IsTree := by
  unfold cut at hm
  split at hm
  · rename_i hs
    obtain ⟨above, ha⟩ := Option.isSome_iff_exists.mp hs
    rcases List.mem_pair.mp hm with rfl | rfl
    · exact (h.without_spec hs).1
    · exact (h.branch_spec (h.mem_of_parent ha).1).1
  · simp at hm; exact hm ▸ h

theorem cut_none {part : Nat} (h : c.parent part = none) : c.cut part = [c] := by simp [cut, h]

theorem cut_some {part : Nat} (h : (c.parent part).isSome) :
    c.cut part = [c.without part, c.branch part] := by simp [cut, h]

theorem sub_parent_none {root part : Nat} {keeps : Nat → Bool} (h : c.parent part = none) :
    (c.sub root keeps).parent part = none := by simp [sub_parent, h]

theorem cut_cut_of_none {one other : Nat} (h : c.parent one = none) :
    (c.cut other).flatMap (·.cut one) = c.cut other := by
  unfold cut
  split
  · simp [without, Craft.branch, sub_parent_none h]
  · simp [h]

/-- `one`을 뺀 나머지를 다시 `other`에서 가른 두 쪽. -/
theorem IsTree.without_cut (h : c.IsTree) {one other : Nat} (hs1 : (c.parent one).isSome) :
    (c.without one).without other =
        c.sub c.root (fun q => !c.isBelow one q && !c.isBelow other q) ∧
      (c.without one).branch other =
        c.sub other (fun q => !c.isBelow one q && c.isBelow other q) := by
  obtain ⟨-, hpath⟩ := h.without_spec hs1
  have hroot := h.root_parent
  constructor
  · rw [without, without, sub_sub (by intro p _ hp; exact .inl hp)]
    refine sub_congr fun q hq => ?_
    by_cases hb : c.isBelow one q = true
    · simp [hb]
    · have := (hpath q (mem_without.mpr ⟨hq, by simpa [isBelow] using hb⟩)).2
      rw [without] at this
      simp only [isBelow] at this ⊢
      rw [this]
  · rw [Craft.branch, without, sub_sub (by intro p _ hp; exact .inr (hp ▸ hroot))]
    refine sub_congr fun q hq => ?_
    by_cases hb : c.isBelow one q = true
    · simp [hb]
    · have := (hpath q (mem_without.mpr ⟨hq, by simpa [isBelow] using hb⟩)).2
      rw [without] at this
      simp only [isBelow] at this ⊢
      rw [this]

/-- `other`가 `one`의 아래에 있을 때, `one`의 가지를 다시 `other`에서 가른 두 쪽. -/
theorem IsTree.branch_cut (h : c.IsTree) {one other : Nat} (h1 : one ∈ c.parts)
    (hne : one ≠ other) (hb : one ∈ c.path other) :
    (c.branch one).without other =
        c.sub one (fun q => c.isBelow one q && !c.isBelow other q) ∧
      (c.branch one).branch other = c.branch other := by
  obtain ⟨-, -, -, hpath⟩ := h.branch_spec h1
  have hmem : ∀ q ∈ c.parts, c.isBelow one q = true →
      ((c.branch one).isBelow other q = c.isBelow other q) := by
    intro q hq hbq
    have := hpath q (mem_branch.mpr ⟨hq, isBelow_iff.mp hbq⟩) other
    rw [Bool.eq_iff_iff, isBelow_iff, isBelow_iff, this]
    exact ⟨fun x => x.1, fun x => ⟨x, hb⟩⟩
  constructor
  · change ((c.sub one _).sub one _) = _
    rw [sub_sub (by intro p _ hp; exact .inl hp)]
    refine sub_congr fun q hq => ?_
    by_cases hbq : c.isBelow one q = true
    · rw [← hmem q hq hbq]
    · simp [hbq]
  · have hnot : ¬ other ∈ c.path one := fun hx => hne (h.isBelow_antisymm h1 hx hb)
    have hself : (c.branch one).path one = [one] := (h.branch_spec h1).1.path_root
    change ((c.sub one _).sub other _) = _
    rw [sub_sub (by
      intro p hp e
      subst e
      have : other ∈ (c.branch p).path p := isBelow_iff.mp hp
      rw [hself] at this
      exact absurd (List.mem_singleton.mp this).symm hne)]
    refine sub_congr fun q hq => ?_
    by_cases hbq : c.isBelow one q = true
    · rw [← hmem q hq hbq, hbq]; rfl
    · have : c.isBelow other q = false := by
        rw [Bool.eq_false_iff]
        exact fun hx => hbq (isBelow_iff.mpr (h.isBelow_trans hq (isBelow_iff.mp hx) hb))
      simp [hbq, this]

theorem cut_swap_below (h : c.IsTree) {one other : Nat} (hs1 : (c.parent one).isSome)
    (hs2 : (c.parent other).isSome) (hne : one ≠ other) (hb : one ∈ c.path other) :
    ((c.cut one).flatMap (·.cut other)).Perm ((c.cut other).flatMap (·.cut one)) := by
  obtain ⟨a1, ha1⟩ := Option.isSome_iff_exists.mp hs1
  obtain ⟨a2, ha2⟩ := Option.isSome_iff_exists.mp hs2
  have h1 := (h.mem_of_parent ha1).1
  have h2 := (h.mem_of_parent ha2).1
  have hnot : ¬ other ∈ c.path one := fun hx => hne (h.isBelow_antisymm h1 hx hb)
  have e1 : (c.without one).parent other = none := by
    simp [without, sub_parent, isBelow, hb]
  have e2 : ((c.branch one).parent other).isSome := by
    simp [(h.branch_spec h1).2.2.1 other (mem_branch.mpr ⟨h2, hb⟩) (Ne.symm hne), ha2]
  have e3 : ((c.without other).parent one).isSome := by
    simp [((h.without_spec hs2).2 one (mem_without.mpr ⟨h1, hnot⟩)).1, ha1]
  have e4 : (c.branch other).parent one = none := by
    simp [Craft.branch, sub_parent, isBelow, hnot]
  have w1 := h.without_cut (other := one) hs2
  have w2 := h.branch_cut h1 hne hb
  rw [cut_some hs1, cut_some hs2]
  simp only [List.flatMap_cons, List.flatMap_nil, List.append_nil, cut_none e1, cut_some e2,
    cut_some e3, cut_none e4, w1.1, w1.2, w2.1, w2.2]
  have r1 : c.without one =
      c.sub c.root (fun q => !c.isBelow other q && !c.isBelow one q) := by
    refine sub_congr fun q hq => ?_
    by_cases hx : c.isBelow other q = true
    · simp [isBelow_iff.mpr (h.isBelow_trans hq (isBelow_iff.mp hx) hb)]
    · simp [hx]
  have r2 : c.sub one (fun q => c.isBelow one q && !c.isBelow other q) =
      c.sub one (fun q => !c.isBelow other q && c.isBelow one q) :=
    sub_congr fun q _ => Bool.and_comm _ _
  rw [← r1, r2]
  simp

/-- 두 부품을 끊는 차례를 바꿔도 갈라진 기체들이 같다. -/
theorem IsTree.cut_swap (h : c.IsTree) (one other : Nat) :
    ((c.cut one).flatMap (·.cut other)).Perm ((c.cut other).flatMap (·.cut one)) := by
  by_cases hne : one = other
  · rw [hne]
  rcases ho1 : c.parent one with _ | a1
  · rw [cut_cut_of_none ho1, cut_none ho1]; simp
  rcases ho2 : c.parent other with _ | a2
  · rw [cut_cut_of_none ho2, cut_none ho2]; simp
  have hs1 : (c.parent one).isSome := by simp [ho1]
  have hs2 : (c.parent other).isSome := by simp [ho2]
  by_cases hb : one ∈ c.path other
  · exact cut_swap_below h hs1 hs2 hne hb
  by_cases hb' : other ∈ c.path one
  · exact (cut_swap_below h hs2 hs1 (Ne.symm hne) hb').symm
  have h1 := (h.mem_of_parent ho1).1
  have h2 := (h.mem_of_parent ho2).1
  have e1 : ((c.without one).parent other).isSome := by
    simp [((h.without_spec hs1).2 other (mem_without.mpr ⟨h2, hb⟩)).1, ho2]
  have e2 : (c.branch one).parent other = none := by
    simp [Craft.branch, sub_parent, isBelow, hb]
  have e3 : ((c.without other).parent one).isSome := by
    simp [((h.without_spec hs2).2 one (mem_without.mpr ⟨h1, hb'⟩)).1, ho1]
  have e4 : (c.branch other).parent one = none := by
    simp [Craft.branch, sub_parent, isBelow, hb']
  have w1 := h.without_cut (other := other) hs1
  have w2 := h.without_cut (other := one) hs2
  have hex : ∀ q ∈ c.parts, ¬ (c.isBelow one q = true ∧ c.isBelow other q = true) := by
    intro q hq ⟨x, y⟩
    rcases h.isBelow_total hq (isBelow_iff.mp x) (isBelow_iff.mp y) with z | z
    · exact hb z
    · exact hb' z
  have r1 : c.sub other (fun q => !c.isBelow one q && c.isBelow other q) = c.branch other := by
    refine sub_congr fun q hq => ?_
    have := hex q hq
    by_cases hx : c.isBelow one q = true <;> by_cases hy : c.isBelow other q = true <;> simp_all
  have r2 : c.sub one (fun q => !c.isBelow other q && c.isBelow one q) = c.branch one := by
    refine sub_congr fun q hq => ?_
    have := hex q hq
    by_cases hx : c.isBelow one q = true <;> by_cases hy : c.isBelow other q = true <;> simp_all
  have r3 : c.sub c.root (fun q => !c.isBelow one q && !c.isBelow other q) =
      c.sub c.root (fun q => !c.isBelow other q && !c.isBelow one q) :=
    sub_congr fun q _ => Bool.and_comm _ _
  rw [cut_some hs1, cut_some hs2]
  simp only [List.flatMap_cons, List.flatMap_nil, List.append_nil, cut_some e1, cut_none e2,
    cut_some e3, cut_none e4, w1.1, w1.2, w2.1, w2.2, r1, r2, r3]
  simp only [List.cons_append, List.nil_append]
  exact List.Perm.cons _ (List.Perm.swap _ _ _)

end Craft

theorem cutEach_isTree : ∀ (cuts : List Nat) {crafts : List Craft}, (∀ c ∈ crafts, c.IsTree) →
    ∀ c ∈ cutEach crafts cuts, c.IsTree
  | [], _, h => h
  | part :: cuts, crafts, h => by
    refine cutEach_isTree cuts (crafts := crafts.flatMap (·.cut part)) fun c hc => ?_
    obtain ⟨d, hd, hcd⟩ := List.mem_flatMap.mp hc
    exact (h d hd).of_mem_cut hcd

theorem cutEach_perm_crafts : ∀ (cuts : List Nat) {one other : List Craft}, one.Perm other →
    (cutEach one cuts).Perm (cutEach other cuts)
  | [], _, _, h => h
  | _ :: cuts, _, _, h => cutEach_perm_crafts cuts (h.flatMap_right _)

/-- 부품을 끊는 차례를 바꿔도 갈라진 기체들이 같다. -/
theorem cutEach_perm {crafts : List Craft} (h : ∀ c ∈ crafts, c.IsTree) {one other : List Nat}
    (hp : one.Perm other) : (cutEach crafts one).Perm (cutEach crafts other) := by
  induction hp generalizing crafts with
  | nil => exact .refl _
  | cons part _ ih =>
    have := cutEach_isTree [part] h
    exact ih this
  | swap one other rest =>
    refine cutEach_perm_crafts rest ?_
    simp only [List.flatMap_assoc]
    exact List.Perm.flatMap_left _ fun c hc => (h c hc).cut_swap other one
  | trans _ _ ih1 ih2 => exact (ih1 h).trans (ih2 h)

end StagingModel
