module

public import CouplingModel.Real

/-! 합쳐진 기체의 운동량, 에너지, 속도와, 중력이 되돌아오는 동안 달라지는 속도의 정리. -/

@[expose] public section

namespace CouplingModel

open OrbitModel AeroModel PropulsionModel AttitudeModel

theorem merged_momentum {a b : Side ℝ} (h : a.mass + b.mass ≠ 0) :
    (merged a b).momentum = a.momentum + b.momentum := by
  simp only [merged, Side.momentum, v3_add, v3_smul, num_nat, V3.mk.injEq]
  refine ⟨?_, ?_, ?_⟩ <;> field_simp <;> push_cast <;> ring

/-- 합쳐지며 줄어드는 운동 에너지는 환산 질량과 상대 속도로 정해진다. -/
theorem merged_energy {a b : Side ℝ} (h : a.mass + b.mass ≠ 0) :
    a.kineticEnergy + b.kineticEnergy - (merged a b).kineticEnergy =
      a.mass * b.mass / (a.mass + b.mass) *
        (a.velocity - b.velocity).dot (a.velocity - b.velocity) / 2 := by
  simp only [merged, Side.momentum, Side.kineticEnergy, v3_dot, v3_add, v3_sub, v3_smul, num_nat]
  push_cast
  field_simp
  ring

/-- 합쳐진 뒤의 속도는 두 속도를 잇는 선분 위에 있다. -/
theorem merged_between {a b : Side ℝ} (ha : 0 < a.mass) (hb : 0 < b.mass) :
    ∃ t : ℝ, 0 < t ∧ t < 1 ∧
      (merged a b).velocity = a.velocity + t • (b.velocity - a.velocity) := by
  have h : 0 < a.mass + b.mass := by positivity
  refine ⟨b.mass / (a.mass + b.mass), by positivity, (div_lt_one h).2 (by linarith), ?_⟩
  simp only [merged, Side.momentum, v3_add, v3_sub, v3_smul, num_nat, V3.mk.injEq]
  refine ⟨?_, ?_, ?_⟩ <;> push_cast <;> field_simp <;> ring

theorem gravityShare_eq {frame : ℕ} (h : frame ≤ 16) :
    gravityShare (α := ℝ) frame = frame / 16 := by
  have hf : (frame : ℝ) ≤ 16 := by exact_mod_cast h
  unfold gravityShare
  rw [least_eq, num_nat, num_decimal, show (Num.ofNat frame : ℝ) = frame from rfl, min_eq_right] <;>
    norm_num <;> linarith

/-- 달라진 속도는 `fallAcceleration`의 반대쪽으로 그 가속도가 7.5프레임 동안 만드는 속도와 같다. -/
theorem easingDrift_eq (dt : ℝ) (fallAcceleration : V3 ℝ) :
    easingDrift dt fallAcceleration = (-(15 / 2 * dt)) • fallAcceleration := by
  have share (n : ℕ) (h : n < 16) : gravityShare (α := ℝ) (n + 1) = (n + 1) / 16 := by
    rw [gravityShare_eq (by omega)]; push_cast; rfl
  unfold easingDrift
  simp only [List.range, List.range.loop, List.map_cons, List.map_nil, sumVectors_cons,
    sumVectors_nil, v3_zero, v3_add, v3_smul, num_nat, V3.mk.injEq]
  rw [share 0, share 1, share 2, share 3, share 4, share 5, share 6, share 7, share 8, share 9,
    share 10, share 11, share 12, share 13, share 14, share 15] <;> norm_num
  refine ⟨?_, ?_, ?_⟩ <;> ring

end CouplingModel
