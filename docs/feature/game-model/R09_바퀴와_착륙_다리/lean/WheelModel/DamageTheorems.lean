module

public import WheelModel.Real

/-! 새로 닿거나 부딪친 바퀴와 다리가 망가지지 않는 조건의 정리. -/

@[expose] public section

namespace WheelModel

open OrbitModel AeroModel PropulsionModel

private theorem quiet_frame {h : WheelHealth ℝ} (hc : h.condition = .intact) (h0 : 0 < h.quietTime)
    (h8 : h.quietTime ≤ 8) (l : WheelLimits ℝ) {i : WheelLoad ℝ} (hdt : 0 ≤ i.dt) :
    (h.frame l i).condition = .intact ∧ h.quietTime - i.dt ≤ (h.frame l i).quietTime ∧
      (h.frame l i).quietTime ≤ 8 := by
  have hquiet : OrderedNum.lt (@OfNat.ofNat ℝ 0 (wholeLiteral 0)) h.quietTime = true := by
    rw [lt_eq, num_nat 0, Nat.cast_zero]; exact decide_eq_true h0
  have h8' : (@OfNat.ofNat ℝ 8 (wholeLiteral 8)) = 8 := by rw [num_nat 8, Nat.cast_ofNat]
  cases hw : i.watch
  · have e : h.frame l i = h := by simp only [WheelHealth.frame, hw]
    rw [e]; exact ⟨hc, by linarith, h8⟩
  · have e : h.frame l i = h.forgotten := by simp only [WheelHealth.frame, hw]
    have q : h.forgotten.quietTime = 8 := h8'
    rw [e, q]; exact ⟨hc, by linarith, le_rfl⟩
  · have e : h.frame l i = { h.track l i with quietTime := h.quietTime - i.dt } := by
      simp only [WheelHealth.frame, hw, hc, hquiet, ite_true]
    rw [e]
    refine ⟨?_, le_rfl, by simp only []; linarith⟩
    simp only [WheelHealth.track]
    split_ifs <;> exact hc

private theorem quiet_run (l : WheelLimits ℝ) (frames : List (WheelLoad ℝ)) :
    ∀ h : WheelHealth ℝ, h.condition = .intact → h.quietTime ≤ 8 → (∀ i ∈ frames, 0 ≤ i.dt) →
      (frames.dropLast.map WheelLoad.dt).sum < h.quietTime →
      (h.run l frames).condition = .intact := by
  induction frames with
  | nil => intro h hc _ _ _; exact hc
  | cons i rest ih =>
    intro h hc h8 hdt hsum
    have hi := hdt i List.mem_cons_self
    have hrest : ∀ j ∈ rest, 0 ≤ j.dt := fun j hj => hdt j (List.mem_cons_of_mem _ hj)
    have h0 : 0 < h.quietTime := by
      refine lt_of_le_of_lt (List.sum_nonneg ?_) hsum
      intro x hx
      obtain ⟨j, hj, rfl⟩ := List.mem_map.1 hx
      exact hdt j (List.dropLast_subset _ hj)
    obtain ⟨g1, g2, g3⟩ := quiet_frame hc h0 h8 l hi
    show ((h.frame l i).run l rest).condition = .intact
    rcases rest with _ | ⟨j, tail⟩
    · exact g1
    · refine ih _ g1 g3 hrest ?_
      rw [List.dropLast_cons_of_ne_nil (by simp), List.map_cons, List.sum_cons] at hsum
      linarith

/-- 새로 닿은 뒤 8초가 지나기 전에 시작한 프레임까지는 부담과 하중의 급증으로 망가지지 않는다. -/
theorem intact_after_touch (h : WheelHealth ℝ) (l : WheelLimits ℝ) (frames : List (WheelLoad ℝ))
    (hc : h.condition = .intact) (hdt : ∀ i ∈ frames, 0 ≤ i.dt)
    (hsum : (frames.dropLast.map WheelLoad.dt).sum < 8) :
    (h.quieted.run l frames).condition = .intact := by
  have h8 : h.quieted.quietTime = 8 := by
    show (@OfNat.ofNat ℝ 8 (wholeLiteral 8)) = 8
    rw [num_nat 8, Nat.cast_ofNat]
  exact quiet_run l frames _ hc h8.le hdt (by rw [h8]; exact hsum)

theorem breaksOnTouch_iff (l : WheelLimits ℝ) (t : Touch ℝ) : l.breaksOnTouch t = true ↔
    t.isJudged = true ∧ 0 < l.impactSpeed ∧ l.impactSpeed ≤ t.normalSpeed := by
  unfold WheelLimits.breaksOnTouch
  rw [lt_eq, lt_eq, num_nat 0, Nat.cast_zero]
  simp [and_assoc]

/-- 망가지지 않은 부품은, 접지 속력을 보는 부품이고 지면에 수직인 속력이 한계 이상일 때, 그리고 그때만 접지로
망가진다. -/
theorem touch_damages_iff (h : WheelHealth ℝ) (l : WheelLimits ℝ) (t : Touch ℝ)
    (hc : h.condition = .intact) : (h.touch l t).condition ≠ .intact ↔
      t.isJudged = true ∧ 0 < l.impactSpeed ∧ l.impactSpeed ≤ t.normalSpeed := by
  rw [← breaksOnTouch_iff]
  unfold WheelHealth.touch
  by_cases hb : l.breaksOnTouch t = true
  · simp [hb, hc]
  · simp [hb, WheelHealth.quieted, hc]

/-- 지면에 수직인 속력이 한계보다 느리면 접지로 상태가 바뀌지 않는다. -/
theorem slow_touch_keeps (h : WheelHealth ℝ) (l : WheelLimits ℝ) (t : Touch ℝ)
    (hs : t.normalSpeed < l.impactSpeed) : (h.touch l t).condition = h.condition := by
  have hb : ¬l.breaksOnTouch t = true := by
    rw [breaksOnTouch_iff]; exact fun hn => absurd hn.2.2 (not_le.2 hs)
  unfold WheelHealth.touch
  simp [hb, WheelHealth.quieted]

/-- 망가지지 않은 바퀴는, 부딪친 속력을 보는 부품이고 닿은 면에 수직인 속력이 한계 이상일 때, 그리고 그때만 감싼 충돌체가
부딪쳐 망가진다. -/
theorem strike_damages_iff (h : WheelHealth ℝ) (l : WheelLimits ℝ) (t : Touch ℝ)
    (hc : h.condition = .intact) : (h.strike l t).condition ≠ .intact ↔
      t.isJudged = true ∧ 0 < l.impactSpeed ∧ l.impactSpeed ≤ t.normalSpeed := by
  rw [← breaksOnTouch_iff]
  unfold WheelHealth.strike
  by_cases hb : l.breaksOnTouch t = true
  · simp [hb, hc]
  · simp [hb, hc]

/-- 닿은 면에 수직인 속력이 한계보다 느리면 감싼 충돌체가 부딪쳐도 상태가 바뀌지 않는다. -/
theorem slow_strike_keeps (h : WheelHealth ℝ) (l : WheelLimits ℝ) (t : Touch ℝ)
    (hs : t.normalSpeed < l.impactSpeed) : (h.strike l t).condition = h.condition := by
  have hb : ¬l.breaksOnTouch t = true := by
    rw [breaksOnTouch_iff]; exact fun hn => absurd hn.2.2 (not_le.2 hs)
  unfold WheelHealth.strike
  simp [hb]

end WheelModel
