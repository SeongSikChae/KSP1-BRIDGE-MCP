module

public import CouplingModel.SeparationTheorems

/-! 페어링 조각의 질량과 속도, 엔진 덮개가 받는 힘의 정리. -/

@[expose] public section

namespace CouplingModel

open OrbitModel AeroModel PropulsionModel AttitudeModel

/-- 한 바퀴를 나눈 조각들의 질량의 합은 나누지 않은 옆면의 질량과 같다. -/
theorem panels_mass (f : Fairing ℝ) {startRadius endRadius height : ℝ}
    (hpanels : ∀ p ∈ f.panels, p.startRadius = startRadius ∧ p.endRadius = endRadius ∧
      p.height = height)
    (hsweep : (f.panels.map (·.sweep)).sum = 360) :
    f.shellMass = ringArea startRadius endRadius height * f.unitAreaMass := by
  have hsum : ∀ panels : List (FairingPanel ℝ),
      (∀ p ∈ panels, p.startRadius = startRadius ∧ p.endRadius = endRadius ∧ p.height = height) →
      (panels.map (·.area)).sum =
        ringArea startRadius endRadius height * ((panels.map (·.sweep)).sum / 360) := by
    intro panels h
    induction panels with
    | nil => simp
    | cons p rest ih =>
      obtain ⟨h1, h2, h3⟩ := h p List.mem_cons_self
      rw [List.map_cons, List.sum_cons, List.map_cons, List.sum_cons,
        ih fun q hq => h q (List.mem_cons_of_mem _ hq), FairingPanel.area, h1, h2, h3, num_nat]
      push_cast
      ring
  rw [Fairing.shellMass, total_eq, hsum f.panels hpanels, hsweep]
  norm_num

private theorem sum_panelMass (f : Fairing ℝ) (panels : List (FairingPanel ℝ)) :
    (panels.map f.panelMass).sum = (panels.map (·.area)).sum * f.unitAreaMass := by
  induction panels with
  | nil => simp
  | cons p rest ih => simp [ih, Fairing.panelMass, add_mul]

private theorem groupMass_eq (f : Fairing ℝ) (g : PanelGroup ℝ) :
    f.groupMass g = f.panelMass g.first + (g.rest.map f.panelMass).sum := by
  rw [Fairing.groupMass, total_eq, List.map_cons, List.sum_cons]

private theorem addPanel_mass (f : Fairing ℝ) (direction : V3 ℝ) (p : FairingPanel ℝ)
    (groups : List (PanelGroup ℝ)) :
    ((addPanel direction p groups).map f.groupMass).sum =
      (groups.map f.groupMass).sum + f.panelMass p := by
  induction groups with
  | nil => simp [addPanel, groupMass_eq]
  | cons g rest ih =>
    unfold addPanel
    split_ifs
    · simp only [List.map_cons, List.sum_cons, groupMass_eq, List.map_append, List.sum_append,
        List.map_nil, List.sum_nil]
      ring
    · rw [List.map_cons, List.sum_cons, ih, List.map_cons, List.sum_cons]
      ring

theorem groups_mass (f : Fairing ℝ) : (f.groups.map f.groupMass).sum = f.shellMass := by
  have hfold : ∀ (panels : List (FairingPanel ℝ)) (groups : List (PanelGroup ℝ)),
      ((panels.foldl (fun groups p => addPanel (f.outward p.place) p groups) groups).map
        f.groupMass).sum = (groups.map f.groupMass).sum + (panels.map f.panelMass).sum := by
    intro panels
    induction panels with
    | nil => simp
    | cons p rest ih =>
      intro groups
      rw [List.foldl_cons, ih, addPanel_mass, List.map_cons, List.sum_cons, add_assoc]
  rw [Fairing.groups, hfold, List.map_reverse, List.sum_reverse, sum_panelMass, Fairing.shellMass,
    total_eq]
  simp

/-- 떨어진 조각들의 질량의 합은 부품이 잃는 질량과 같다. -/
theorem jettison_mass (f : Fairing ℝ) (m : FairingMotion ℝ) :
    ((f.jettison m).map (·.mass)).sum = f.shellMass := by
  unfold Fairing.jettison
  split_ifs
  · rw [List.map_map, ← groups_mass]
    rfl
  · rw [List.map_map, Fairing.shellMass, total_eq, ← sum_panelMass]
    rfl

/-- 조개 모양으로 떨어진 조각의 속도 변화는 크기가 `ejection × dt`로, 조각의 질량과 무관하다. -/
theorem clamshell_velocityChange {f : Fairing ℝ} (hf : f.isClamshell = true) (m : FairingMotion ℝ)
    (dt : ℝ) {fragment : Fragment ℝ} (h : fragment ∈ f.jettison m) (hm : fragment.mass ≠ 0) :
    velocityChange dt fragment.mass fragment.push.force =
      (f.ejection * dt) • f.outward fragment.push.place := by
  unfold Fairing.jettison at h
  rw [ite_eq_left hf] at h
  obtain ⟨g, -, rfl⟩ := List.mem_map.1 h
  simp only [velocityChange, v3_smul, V3.mk.injEq] at hm ⊢
  refine ⟨?_, ?_, ?_⟩ <;> field_simp

/-- 떨어진 엔진 덮개와 부품이 받는 힘의 합은 0이다. -/
theorem shroud_balanced (s : EngineShroud ℝ) (part : PartPlace ℝ) (m : ShroudMotion ℝ) :
    (s.jettison part m).1.push.force + (s.jettison part m).2.force = zeroVector := by
  unfold EngineShroud.jettison
  split_ifs <;> simp [v3_zero, v3_add, v3_smul, num_nat]

end CouplingModel
