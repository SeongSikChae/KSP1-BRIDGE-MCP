module

public import ControlModel.Craft
public import ControlModel.Skill

/-! 다른 증명이 가져다 쓰는 정리. 요구사항 ID 이름의 정리는 `ControlRequirements`에 있다. -/

@[expose] public section

namespace ControlModel

/-! ## 조종 수준 -/

private theorem higher_level (a b : SourceState) :
    (a.higher b).level = a.level.higher b.level := by
  cases a <;> cases b <;> decide

/-- 상태의 숫자가 가장 큰 것을 푼 수준은, 상태마다 푼 수준 가운데 가장 높은 것이다. -/
theorem highest_state_level (states : List SourceState) :
    (highestState states).level = highestLevel (states.map (·.level)) := by
  have folded : ∀ first : SourceState, (states.foldl .higher first).level =
      (states.map (·.level)).foldl .higher first.level := by
    induction states with
    | nil => exact fun _ => rfl
    | cons s rest ih => exact fun first => by simp [ih, higher_level]
  exact folded .none

/-! ## SAS 등급 -/

/-- `a`의 등급이 저마다 `b`의 등급 이하다. 없는 등급은 어느 등급보다도 낮다. -/
def SasSkills.AtMost (a b : SasSkills) : Prop :=
  a.pilot ≤ b.pilot ∧ a.device ≤ b.device ∧ a.engineer ≤ b.engineer ∧ a.scientist ≤ b.scientist

private theorem covered_mono {m : SasMode} {a b : Option Nat} (h : a ≤ b)
    (covered : a.any (m.requiredSkill ≤ ·) = true) : b.any (m.requiredSkill ≤ ·) = true := by
  cases a <;> cases b <;> simp_all
  omega

private theorem present_mono {a b : Option Nat} (h : a ≤ b) (present : a.isSome = true) :
    b.isSome = true := by
  cases a <;> cases b <;> simp_all

/-- 등급이 오르거나 새로 생겨도, 쓸 수 있던 모드는 그대로 쓸 수 있다. -/
theorem allows_mono (r : SkillRules) {a b : SasSkills} (h : a.AtMost b) (m : SasMode)
    (allowed : r.allows a m = true) : r.allows b m = true := by
  obtain ⟨pilot, device, engineer, scientist⟩ := h
  have pilotCovered := covered_mono (m := m) pilot
  have deviceCovered := covered_mono (m := m) device
  have pilotPresent := present_mono pilot
  have engineerPresent := present_mono engineer
  have scientistPresent := present_mono scientist
  cases mode : r.mode <;>
    simp only [SkillRules.allows, SasMode.isCovered, SasSkills.hasCrew, mode, List.any_cons,
      List.any_nil, Bool.or_false, Bool.or_eq_true] at allowed ⊢ <;>
    grind

end ControlModel
