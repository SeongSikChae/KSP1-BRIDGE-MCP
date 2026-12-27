module

public import CouplingModel.Real
public import Mathlib.Analysis.SpecialFunctions.Trigonometric.Basic

/-! 끄는 힘과 회전력, 붙는 조건, 뗀 뒤 다시 끌기까지의 정리. -/

@[expose] public section

namespace CouplingModel

open OrbitModel AeroModel PropulsionModel AttitudeModel

theorem closeness_eq (gap : V3 ℝ) : closeness gap = 1 / max (gap.dot gap) (1 / 20) := by
  unfold closeness
  rw [greatest_eq, num_nat, num_decimal]
  norm_num

theorem closeness_pos (gap : V3 ℝ) : 0 < closeness gap := by
  rw [closeness_eq]; positivity

theorem share_eq (s : PullSetting ℝ) : s.share = s.percent / 200 := by
  unfold PullSetting.share
  rw [num_decimal, num_decimal]
  norm_num
  ring

/-- 끄는 힘은 두 노드의 거리가 √0.05일 때의 힘을 넘지 않는다. -/
theorem pull_force_le {s : PullSetting ℝ} (hf : 0 ≤ s.force) (hp : 0 ≤ s.percent)
    (own other : NodeFrame ℝ) :
    (pullToward s own other).push.force.norm ≤ s.force * s.share / √(1 / 20) := by
  have hs : 0 ≤ s.share := by rw [share_eq]; positivity
  set gap := other.place - own.place with hgap
  have hd := dot_self_nonneg gap
  have hroot : (0 : ℝ) < √(1 / 20) := by positivity
  have hsq : √(1 / 20) * √(1 / 20) = (1 / 20 : ℝ) := Real.mul_self_sqrt (by norm_num)
  have hdsq : √(gap.dot gap) * √(gap.dot gap) = gap.dot gap := Real.mul_self_sqrt hd
  have hkey : closeness gap * √(gap.dot gap) ≤ 1 / √(1 / 20) := by
    rw [closeness_eq, one_div_mul_eq_div, div_le_div_iff₀ (by positivity) hroot, one_mul]
    rcases le_total (gap.dot gap) (1 / 20) with h | h
    · calc √(gap.dot gap) * √(1 / 20) ≤ √(1 / 20) * √(1 / 20) :=
          mul_le_mul_of_nonneg_right (Real.sqrt_le_sqrt h) hroot.le
        _ = 1 / 20 := hsq
        _ ≤ _ := le_max_right _ _
    · calc √(gap.dot gap) * √(1 / 20) ≤ √(gap.dot gap) * √(gap.dot gap) :=
          mul_le_mul_of_nonneg_left (Real.sqrt_le_sqrt h) (Real.sqrt_nonneg _)
        _ = gap.dot gap := hdsq
        _ ≤ _ := le_max_left _ _
  have hc := (closeness_pos gap).le
  have hforce : (pullToward s own other).push.force.norm =
      s.force * s.share * (closeness gap * √(gap.dot gap)) := by
    change ((closeness gap * s.share * s.force) • gap).norm = _
    rw [v3_norm, dot_smul_smul, Real.sqrt_mul (mul_self_nonneg _),
      Real.sqrt_mul_self (by positivity)]
    ring
  rw [hforce, div_eq_mul_one_div]
  exact mul_le_mul_of_nonneg_left hkey (mul_nonneg hf hs)

/-- 두 포트의 세기가 같으면 끄는 힘의 합과 어느 점 둘레의 회전력의 합이 0이다. -/
theorem pull_balanced (s : PullSetting ℝ) (own other : NodeFrame ℝ) (center : V3 ℝ) :
    (pullToward s own other).push.force + (pullToward s other own).push.force = zeroVector ∧
      (pullToward s own other).torque center + (pullToward s other own).torque center =
        zeroVector := by
  have hc : closeness (own.place - other.place) = closeness (other.place - own.place) := by
    rw [closeness_eq, closeness_eq]
    simp only [v3_dot, v3_sub]
    ring_nf
  simp only [pullToward, Pull.torque, hc]
  generalize closeness (other.place - own.place) = c
  simp only [torqueAbout, List.map_cons, List.map_nil, sumVectors_cons, sumVectors_nil, v3_zero,
    v3_add, v3_sub, v3_smul, v3_cross, num_nat, V3.mk.injEq]
  refine ⟨⟨?_, ?_, ?_⟩, ?_, ?_, ?_⟩ <;> push_cast <;> ring

/-- 힘 × 세기가 다르고 노드가 떨어져 있으면 끄는 힘의 합이 0이 아니다. -/
theorem pull_unbalanced {s t : PullSetting ℝ} {own other : NodeFrame ℝ}
    (hs : s.force * s.percent ≠ t.force * t.percent)
    (hgap : other.place - own.place ≠ zeroVector) :
    (pullToward s own other).push.force + (pullToward t other own).push.force ≠ zeroVector := by
  intro h
  refine hgap ?_
  have hc : closeness (own.place - other.place) = closeness (other.place - own.place) := by
    rw [closeness_eq, closeness_eq]
    simp only [v3_dot, v3_sub]
    ring_nf
  have hk : closeness (other.place - own.place) *
      (s.force * s.percent - t.force * t.percent) / 200 ≠ 0 :=
    div_ne_zero (mul_ne_zero (closeness_pos _).ne' (sub_ne_zero.2 hs)) (by norm_num)
  simp only [pullToward, hc, share_eq] at h
  generalize closeness (other.place - own.place) = c at h hk
  simp only [v3_zero, v3_add, v3_sub, v3_smul, V3.mk.injEq] at h ⊢
  refine ⟨?_, ?_, ?_⟩
  · exact (mul_eq_zero.1 (by linear_combination h.1)).resolve_left hk
  · exact (mul_eq_zero.1 (by linear_combination h.2.1)).resolve_left hk
  · exact (mul_eq_zero.1 (by linear_combination h.2.2)).resolve_left hk

/-- 위쪽 방향의 길이가 1이면 회전의 한계와 견주는 값은 −1 이상이다. -/
theorem neg_one_le_rollMatch (snapStep : Option ℝ) {own other : NodeFrame ℝ}
    (hown : own.up.dot own.up = 1) (hother : other.up.dot other.up = 1) :
    -1 ≤ rollMatch snapStep own other := by
  cases snapStep with
  | none =>
    change -1 ≤ own.up.dot other.up
    rw [v3_dot] at *
    nlinarith [sq_nonneg (own.up.x + other.up.x), sq_nonneg (own.up.y + other.up.y),
      sq_nonneg (own.up.z + other.up.z)]
  | some degrees => exact Real.neg_one_le_cos _

/-- 회전의 한계가 −1보다 작으면 붙는 조건은 거리와 앞쪽 방향만 본다. -/
theorem isContact_of_rollDot_lt {limit : ContactLimit ℝ} (h : limit.rollDot < -1)
    (snapStep : Option ℝ) {own other : NodeFrame ℝ} (hown : own.up.dot own.up = 1)
    (hother : other.up.dot other.up = 1) :
    isContact limit snapStep own other = true ↔
      (own.place - other.place).dot (own.place - other.place) < limit.range * limit.range ∧
        limit.forwardDot < own.forward.dot ((-1 : ℝ) • other.forward) := by
  have hroll := h.trans_le (neg_one_le_rollMatch snapStep hown hother)
  unfold isContact
  simp only [Bool.and_eq_true, lt_iff, hroll, and_true]
  rw [show ((-@OfNat.ofNat ℝ 1 (wholeLiteral 1) : ℝ)) = -1 by rw [num_nat]; norm_num]

theorem isBeyond_iff (limit : ℝ) (gap : V3 ℝ) :
    isBeyond limit gap = true ↔ limit * limit < gap.dot gap := by
  unfold isBeyond; rw [lt_iff]

private theorem gap_dot_comm (a b : V3 ℝ) : (a - b).dot (a - b) = (b - a).dot (b - a) := by
  simp only [v3_dot, v3_sub]; ring

/-- 막 뗀 두 포트의 상태는, `own`의 다시 붙을 수 있는 거리를 아직 넘지 않은 동안 이 둘 가운데 하나다. -/
theorem phases_before_reengage {own other : ℕ → DockingPort ℝ} {ownStays otherStays : ℕ → Bool}
    (hown : (own 0).phase = .disengaged) (hother : (other 0).phase = .disengaged)
    (ownNext : ∀ n, (own (n + 1)).phase = (own n).nextPhase (other n) (ownStays n))
    (otherNext : ∀ n, (other (n + 1)).phase = (other n).nextPhase (own n) (otherStays n)) :
    ∀ n, (∀ k < n, ((other k).node.place - (own k).node.place).dot
        ((other k).node.place - (own k).node.place) ≤
          (own k).reengageDistance * (own k).reengageDistance) →
      (own n).phase = .disengaged ∧ ((other n).phase = .disengaged ∨ (other n).phase = .ready)
  | 0, _ => ⟨hown, Or.inl hother⟩
  | n + 1, h => by
    obtain ⟨ho, ht⟩ := phases_before_reengage hown hother ownNext otherNext n
      fun k hk => h k (Nat.lt_succ_of_lt hk)
    have hnear : isBeyond (own n).reengageDistance
        ((other n).node.place - (own n).node.place) = false := by
      rw [Bool.eq_false_iff, ne_eq, isBeyond_iff, not_lt]
      exact h n (Nat.lt_succ_self n)
    refine ⟨?_, ?_⟩
    · rw [ownNext, DockingPort.nextPhase]
      rcases ht with ht | ht <;>
        simp [ho, ht, hnear, DockingPort.startsPull, DockingPort.captures]
    · rw [otherNext, DockingPort.nextPhase]
      rcases ht with ht | ht
      · by_cases hb : isBeyond (other n).reengageDistance
            ((own n).node.place - (other n).node.place) = true <;>
          simp [ho, ht, hb, DockingPort.startsPull, DockingPort.captures]
      · simp [ho, ht, DockingPort.startsPull, DockingPort.captures]

/-- 뗀 두 포트는 노드 거리가 한쪽의 다시 붙을 수 있는 거리라도 아직 넘지 않았으면 서로 끌지도 붙지도 않는다. -/
theorem no_pull_before_reengage {own other : ℕ → DockingPort ℝ} {ownStays otherStays : ℕ → Bool}
    (hown : (own 0).phase = .disengaged) (hother : (other 0).phase = .disengaged)
    (ownNext : ∀ n, (own (n + 1)).phase = (own n).nextPhase (other n) (ownStays n))
    (otherNext : ∀ n, (other (n + 1)).phase = (other n).nextPhase (own n) (otherStays n)) {n : ℕ}
    (h : ∀ k < n, ((other k).node.place - (own k).node.place).dot
      ((other k).node.place - (own k).node.place) ≤
        (own k).reengageDistance * (own k).reengageDistance) :
    ((own n).startsPull (other n) = false ∧ (other n).startsPull (own n) = false) ∧
      ∀ same, (own n).captures (other n) same = false ∧
        (other n).captures (own n) same = false := by
  obtain ⟨ho, ht⟩ := phases_before_reengage hown hother ownNext otherNext n h
  rcases ht with ht | ht <;> simp [ho, ht, DockingPort.startsPull, DockingPort.captures]

/-- 곧게 일정하게 벌어지는 두 노드는 `reengageTime`이 지난 뒤에, 그리고 그때만 다시 붙을 수 있는 거리를 넘는다. -/
theorem isBeyond_iff_reengageTime {limit gap speed time : ℝ} {direction : V3 ℝ}
    (hl : 0 ≤ limit) (hg : 0 ≤ gap) (hs : 0 < speed) (ht : 0 ≤ time)
    (hd : direction.dot direction = 1) :
    isBeyond limit ((gap + speed * time) • direction) = true ↔
      reengageTime limit gap speed < time := by
  rw [isBeyond_iff, dot_smul_smul, hd, mul_one, reengageTime, div_lt_iff₀ hs,
    ← mul_self_lt_mul_self_iff hl (by positivity)]
  constructor <;> intro h <;> linarith

end CouplingModel
