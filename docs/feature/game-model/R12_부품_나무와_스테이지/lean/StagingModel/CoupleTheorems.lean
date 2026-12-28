module

public import StagingModel.TreeTheorems

/-! 부품 나무를 뒤집고 합치는 것의 성질. -/

@[expose] public section

namespace StagingModel

theorem IsPathUp.congr {one other : Nat → Option Nat} : ∀ {up : List Nat},
    (∀ q ∈ up, one q = other q) → IsPathUp one up → IsPathUp other up
  | [], _, _ => trivial
  | q :: _, h, hup => ⟨(h q (by simp)).symm.trans hup.1,
      IsPathUp.congr (fun r hr => h r (List.mem_cons_of_mem _ hr)) hup.2⟩

theorem reverseLinks_append (first : Option Nat) (back : List Nat) (parent : Nat → Option Nat)
    (q : Nat) : ∀ front : List Nat, reverseLinks first (front ++ back) parent q =
      if q ∈ front then reverseLinks first front parent q
      else reverseLinks (front.getLast?.or first) back parent q := by
  intro front
  induction front generalizing first with
  | nil => simp
  | cons p rest ih =>
    simp only [List.cons_append, reverseLinks, List.mem_cons, ih]
    by_cases h : q = p
    · simp [h]
    · cases rest with
      | nil => simp [h]
      | cons r rest => simp [h, List.getLast?_cons]

theorem reverseLinks_outside {first : Option Nat} {parent : Nat → Option Nat} {q : Nat} :
    ∀ {links : List Nat}, q ∉ links → reverseLinks first links parent q = parent q := by
  intro links h
  induction links generalizing first with
  | nil => rfl
  | cons p rest ih =>
    simp only [List.mem_cons, not_or] at h
    simp [reverseLinks, h.1, ih h.2]

/-- 뒤집은 길은 거꾸로 올라간다. -/
theorem reverseLinks_isPathUp {parent : Nat → Option Nat} {links : List Nat} (h : links.Nodup) :
    IsPathUp (reverseLinks none links parent) links.reverse := by
  induction links using List.reverseRecOn with
  | nil => trivial
  | append_singleton front last ih =>
    have hn := List.nodup_append.mp h
    have hlast : last ∉ front := fun hx => hn.2.2 _ hx _ (by simp) rfl
    rw [List.reverse_append, List.reverse_singleton, List.singleton_append]
    refine ⟨?_, IsPathUp.congr (fun q hq => ?_) (ih hn.1)⟩
    · rw [reverseLinks_append, ite_eq_right hlast]
      simp [reverseLinks]
    · rw [reverseLinks_append, ite_eq_left (List.mem_reverse.mp hq)]

/-- 뒤집은 것을 다시 뒤집으면 처음과 같다. -/
theorem reverseLinks_back {parent : Nat → Option Nat} {links : List Nat}
    (h : IsPathUp parent links) :
    reverseLinks none links.reverse (reverseLinks none links parent) = parent := by
  have hn := h.nodup
  have hup := reverseLinks_isPathUp (parent := reverseLinks none links parent)
    (List.nodup_reverse.mpr hn)
  rw [List.reverse_reverse] at hup
  funext q
  by_cases hq : q ∈ links
  · obtain ⟨front, back, rfl⟩ := List.append_of_mem hq
    exact (IsPathUp.of_append hup).1.trans (IsPathUp.of_append h).1.symm
  · rw [reverseLinks_outside (by simpa using hq), reverseLinks_outside hq]

namespace Craft

variable {c : Craft}

theorem reroot_path_up (h : c.IsTree) {part q : Nat} (hp : part ∈ c.parts) (hq : q ∈ c.path part) :
    ∃ up : List Nat, IsPathUp (c.reroot part).parent up ∧ up.head? = some q ∧
      up.getLast? = some part ∧ ∀ r ∈ up, r ∈ c.parts := by
  obtain ⟨hup, hhead, _, hin⟩ := h.path_spec hp
  obtain ⟨front, back, e⟩ := List.append_of_mem hq
  have hrev := reverseLinks_isPathUp (parent := c.parent) hup.nodup
  refine ⟨q :: front.reverse, ?_, rfl, ?_, fun r hr => ?_⟩
  · have : IsPathUp (c.reroot part).parent (c.path part).reverse := hrev
    rw [e] at this
    simp only [List.reverse_append, List.reverse_cons, List.append_assoc,
      List.singleton_append] at this
    exact this.of_append
  · rw [e] at hhead
    cases front with
    | nil => simpa using hhead
    | cons a rest =>
      have : a = part := by simpa using hhead
      simp [List.getLast?_cons, this]
  · refine hin r ?_
    rw [e]
    rcases List.mem_cons.mp hr with rfl | hr
    · simp
    · exact List.mem_append_left _ (List.mem_reverse.mp hr)

/-- 뒤집어도 부품은 그대로이고 나무다. -/
theorem IsTree.reroot (h : c.IsTree) {part : Nat} (hp : part ∈ c.parts) :
    (c.reroot part).IsTree := by
  refine ⟨h.nodup, hp, ?_, ?_⟩
  · intro q hq
    have : q ∉ c.path part := fun hx => hq ((h.path_spec hp).2.2.2 _ hx)
    exact (reverseLinks_outside this).trans (h.outside q hq)
  · refine h.induction (reroot_path_up h hp (h.root_mem_path hp)) ?_
    intro q above hpar ih
    by_cases hq : q ∈ c.path part
    · exact reroot_path_up h hp hq
    · obtain ⟨up, h1, h2, h3, h4⟩ := ih
      have hstep : (c.reroot part).parent q = some above := (reverseLinks_outside hq).trans hpar
      refine ⟨q :: up, ⟨hstep.trans h2.symm, h1⟩, rfl, ?_, fun r hr => ?_⟩
      · change up.getLast? = some part at h3
        change (q :: up).getLast? = some part
        rw [List.getLast?_cons, h3]; rfl
      · rcases List.mem_cons.mp hr with rfl | hr
        · exact (h.mem_of_parent hpar).1
        · exact h4 r hr

/-- 뒤집은 기체를 옛 뿌리로 다시 뒤집으면 처음과 같다. -/
theorem IsTree.reroot_back (h : c.IsTree) {part : Nat} (hp : part ∈ c.parts) :
    (c.reroot part).reroot c.root = c := by
  obtain ⟨hup, _, hlast, _⟩ := h.path_spec hp
  have hpath : (c.reroot part).path c.root = (c.path part).reverse :=
    path_eq (h.reroot hp) h.root_mem (reverseLinks_isPathUp hup.nodup)
      (by rw [List.head?_reverse, hlast])
  refine Craft.mk.injEq .. |>.mpr ⟨rfl, rfl, ?_⟩
  rw [hpath]
  exact reverseLinks_back hup

variable {added : Craft} {target : Nat}

theorem graft_parent_of_base (h : added.IsTree) (hd : ∀ q ∈ c.parts, q ∉ added.parts) {part : Nat}
    (hp : part ∈ c.parts) : (c.graft added target).parent part = c.parent part := by
  have : part ≠ added.root := fun e => hd _ hp (e ▸ h.root_mem)
  simp [graft, this, hd _ hp]

theorem graft_parent_of_added {part : Nat} (hp : part ∈ added.parts) (hr : part ≠ added.root) :
    (c.graft added target).parent part = added.parent part := by
  simp [graft, hr, hp]

theorem graft_parent_root : (c.graft added target).parent added.root = some target := by
  simp [graft]

theorem mem_graft {part : Nat} : part ∈ (c.graft added target).parts ↔
    part ∈ c.parts ∨ part ∈ added.parts := List.mem_append

theorem graft_root : (c.graft added target).root = c.root := rfl

theorem isPathUp_graft (h : added.IsTree) (hd : ∀ q ∈ c.parts, q ∉ added.parts) {up : List Nat}
    (hup : IsPathUp c.parent up) (hin : ∀ q ∈ up, q ∈ c.parts) :
    IsPathUp (c.graft added target).parent up :=
  hup.congr fun q hq => (graft_parent_of_base h hd (hin q hq)).symm

/-- 서로 다른 부품으로 된 두 나무를 이으면 나무이고, 뿌리는 붙임을 받은 쪽의 것이다. -/
theorem IsTree.graft (hc : c.IsTree) (h : added.IsTree) (hd : ∀ q ∈ c.parts, q ∉ added.parts)
    (ht : target ∈ c.parts) : (c.graft added target).IsTree := by
  refine ⟨?_, List.mem_append_left _ hc.root_mem, ?_, ?_⟩
  · exact List.nodup_append.mpr ⟨hc.nodup, h.nodup, fun a ha b hb e => hd a ha (e ▸ hb)⟩
  · intro part hp
    have hp' : part ∉ c.parts ∧ part ∉ added.parts := by
      constructor <;> intro hx <;> exact hp (by simp [Craft.graft, hx])
    have : part ≠ added.root := fun e => hp'.2 (e ▸ h.root_mem)
    simp [Craft.graft, this, hp'.2, hc.outside _ hp'.1]
  · intro part hp
    rcases List.mem_append.mp hp with hp | hp
    · obtain ⟨h1, h2, h3, h4⟩ := hc.path_spec hp
      exact ⟨c.path part, isPathUp_graft h hd h1 h4, h2, h3,
        fun q hq => List.mem_append_left _ (h4 q hq)⟩
    · revert part
      intro part _ hp
      refine h.induction (motive := fun part => ∃ up : List Nat,
        IsPathUp (c.graft added target).parent up ∧ up.head? = some part ∧
          up.getLast? = some (c.graft added target).root ∧
            ∀ q ∈ up, q ∈ (c.graft added target).parts) ?_ ?_ part hp
      · obtain ⟨h1, h2, h3, h4⟩ := hc.path_spec ht
        refine ⟨added.root :: c.path target,
          ⟨graft_parent_root.trans h2.symm, isPathUp_graft h hd h1 h4⟩, rfl, ?_, ?_⟩
        · rw [List.getLast?_cons, h3]; rfl
        · intro q hq
          rcases List.mem_cons.mp hq with rfl | hq
          · exact List.mem_append_right _ h.root_mem
          · exact List.mem_append_left _ (h4 q hq)
      · intro q above hpar ⟨up, h1, h2, h3, h4⟩
        have hq := (h.mem_of_parent hpar).1
        have hr : q ≠ added.root := fun e => by simp [e, h.root_parent] at hpar
        refine ⟨q :: up, ⟨((graft_parent_of_added hq hr).trans hpar).trans h2.symm, h1⟩, rfl, ?_, ?_⟩
        · rw [List.getLast?_cons, h3]; rfl
        · intro r hr'
          rcases List.mem_cons.mp hr' with rfl | hr'
          · exact List.mem_append_right _ hq
          · exact h4 r hr'

theorem graft_isBelow_root (hc : c.IsTree) (h : added.IsTree)
    (hd : ∀ q ∈ c.parts, q ∉ added.parts) (ht : target ∈ c.parts) :
    (∀ part ∈ c.parts, added.root ∉ (c.graft added target).path part) ∧
      ∀ part ∈ added.parts, added.root ∈ (c.graft added target).path part := by
  have hg := hc.graft h hd ht
  constructor
  · intro part hp
    obtain ⟨h1, h2, _, h4⟩ := hc.path_spec hp
    rw [path_eq hg (List.mem_append_left _ hp) (isPathUp_graft h hd h1 h4) h2]
    exact fun hx => hd _ (h4 _ hx) h.root_mem
  · refine h.induction (hg.self_mem_path (List.mem_append_right _ h.root_mem)) ?_
    intro q above hpar ih
    have hq := (h.mem_of_parent hpar).1
    have hr : q ≠ added.root := fun e => by simp [e, h.root_parent] at hpar
    rw [hg.path_cons ((graft_parent_of_added hq hr).trans hpar)]
    exact List.mem_cons_of_mem _ ih

/-- 이은 자리를 다시 끊으면 처음의 두 나무다. -/
theorem graft_cut (hc : c.IsTree) (h : added.IsTree) (hd : ∀ q ∈ c.parts, q ∉ added.parts)
    (ht : target ∈ c.parts) : (c.graft added target).without added.root = c ∧
      (c.graft added target).branch added.root = added := by
  obtain ⟨hout, hin⟩ := graft_isBelow_root hc h hd ht
  have k1 : ∀ q ∈ c.parts, (c.graft added target).isBelow added.root q = false := by
    intro q hq
    rw [Bool.eq_false_iff, ne_eq, isBelow_iff]
    exact hout q hq
  have k2 : ∀ q ∈ added.parts, (c.graft added target).isBelow added.root q = true :=
    fun q hq => isBelow_iff.mpr (hin q hq)
  constructor
  · refine Craft.mk.injEq .. |>.mpr ⟨rfl, ?_, ?_⟩
    · change (c.parts ++ added.parts).filter _ = c.parts
      rw [List.filter_append, List.filter_eq_self.mpr, List.filter_eq_nil_iff.mpr, List.append_nil]
      · intro q hq; simp [k2 q hq]
      · intro q hq; simp [k1 q hq]
    · funext q
      simp only [mem_graft]
      by_cases hq : q ∈ c.parts
      · by_cases e : q = c.root
        · subst e
          simp [graft_root, hc.root_parent]
        · simp [hq, k1 q hq, graft_root, e, graft_parent_of_base h hd hq]
      · by_cases hq' : q ∈ added.parts
        · simp [k2 q hq', hc.outside q hq]
        · simp [hq, hq', hc.outside q hq]
  · refine Craft.mk.injEq .. |>.mpr ⟨rfl, ?_, ?_⟩
    · change (c.parts ++ added.parts).filter _ = added.parts
      rw [List.filter_append, List.filter_eq_nil_iff.mpr, List.filter_eq_self.mpr, List.nil_append]
      · exact k2
      · intro q hq; simp [k1 q hq]
    · funext q
      simp only [mem_graft]
      by_cases hq : q ∈ added.parts
      · by_cases e : q = added.root
        · simp [e, h.root_parent]
        · simp [hq, k2 q hq, e, graft_parent_of_added hq e]
      · by_cases hq' : q ∈ c.parts
        · simp [k1 q hq', h.outside q hq]
        · simp [hq, hq', h.outside q hq]

end Craft

/-- 서로 다른 두 기체가 결합하면 나무이고, 부품은 둘을 합친 것이고, 뿌리는 남는 기체의 것이다. -/
theorem couple_isTree {stays goes : Craft} (hs : stays.IsTree) (hg : goes.IsTree)
    (hd : ∀ q ∈ stays.parts, q ∉ goes.parts) {stayingPart goingPart : Nat}
    (h1 : stayingPart ∈ stays.parts) (h2 : goingPart ∈ goes.parts) :
    (stays.couple goes stayingPart goingPart).IsTree ∧
      (stays.couple goes stayingPart goingPart).parts = stays.parts ++ goes.parts ∧
      (stays.couple goes stayingPart goingPart).root = stays.root := by
  have hn : goingPart ∉ stays.parts := fun hx => hd _ hx h2
  rw [Craft.couple, ite_eq_right hn]
  exact ⟨hs.graft (hg.reroot h2) hd h1, rfl, rfl⟩

/-- 결합한 두 기체를 다시 떼면 처음의 두 나무다. -/
theorem couple_uncouple {stays goes : Craft} (hs : stays.IsTree) (hg : goes.IsTree)
    (hd : ∀ q ∈ stays.parts, q ∉ goes.parts) {stayingPart goingPart : Nat}
    (h1 : stayingPart ∈ stays.parts) (h2 : goingPart ∈ goes.parts) :
    (stays.couple goes stayingPart goingPart).uncouple goingPart stayingPart goes.root =
        (stays, goes) ∧
      (stays.couple goes stayingPart goingPart).uncouple stayingPart goingPart goes.root =
        (stays, goes) := by
  have hn : goingPart ∉ stays.parts := fun hx => hd _ hx h2
  have hr := hg.reroot h2
  have hdr : ∀ q ∈ stays.parts, q ∉ (goes.reroot goingPart).parts := hd
  rw [Craft.couple, ite_eq_right hn]
  have hl : (stays.graft (goes.reroot goingPart) stayingPart).lowerOf goingPart stayingPart =
      goingPart := by
    rw [Craft.lowerOf, ite_eq_left]
    exact Craft.graft_parent_root (added := goes.reroot goingPart)
  have hl' : (stays.graft (goes.reroot goingPart) stayingPart).lowerOf stayingPart goingPart =
      goingPart := by
    rw [Craft.lowerOf, ite_eq_right]
    rw [Craft.graft_parent_of_base hr hdr h1]
    exact fun hx => hn (hs.mem_of_parent hx).2
  obtain ⟨e1, e2⟩ := Craft.graft_cut hs hr hdr h1
  change (stays.graft (goes.reroot goingPart) stayingPart).without goingPart = stays at e1
  change (stays.graft (goes.reroot goingPart) stayingPart).branch goingPart = _ at e2
  have hroot : goes.root ∈ (goes.reroot goingPart).parts := hg.root_mem
  constructor
  · rw [Craft.uncouple, hl, e1, e2]
    simp only [ite_eq_left hroot, hg.reroot_back h2]
  · rw [Craft.uncouple, hl', e1, e2]
    simp only [ite_eq_left hroot, hg.reroot_back h2]

end StagingModel
