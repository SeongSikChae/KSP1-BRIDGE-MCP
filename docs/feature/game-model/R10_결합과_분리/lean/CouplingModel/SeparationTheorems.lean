module

public import CouplingModel.Real

/-! 떼는 힘의 합, 총운동량, 벌어지는 속도의 정리. -/

@[expose] public section

namespace CouplingModel

open OrbitModel AeroModel PropulsionModel AttitudeModel

/-- 주는 힘의 합이 0이다. -/
def Separation.IsBalanced (s : Separation ℝ) : Prop := s.ownForce + s.otherForce = zeroVector

theorem oppositePushes_balanced (own other : PartPlace ℝ) (force : V3 ℝ) :
    (oppositePushes own other force).IsBalanced := by
  simp [Separation.IsBalanced, Separation.ownForce, Separation.otherForce, oppositePushes,
    sumVectors_cons, sumVectors_nil, v3_zero, v3_add, v3_smul, num_nat]

theorem portRelease_balanced (ejection : ℝ) (forward : V3 ℝ) (own other : PartPlace ℝ) :
    (portRelease ejection forward own other).IsBalanced :=
  oppositePushes_balanced _ _ _

theorem release_balanced (d : Decoupler ℝ) (own : PartPlace ℝ) (other : Option (PartPlace ℝ)) :
    (d.release own other).IsBalanced := by
  cases other with
  | none =>
    simp [Decoupler.release, Separation.IsBalanced, Separation.ownForce, Separation.otherForce,
      sumVectors_nil, v3_zero, v3_add]
  | some other => exact oppositePushes_balanced _ _ _

theorem radialRelease_balanced (d : Decoupler ℝ) (own : PartPlace ℝ) :
    (d.radialRelease own true).IsBalanced := by
  simp [Decoupler.radialRelease, Separation.IsBalanced, Separation.ownForce, Separation.otherForce,
    sumVectors_cons, sumVectors_nil, v3_zero, v3_add, v3_smul, num_nat]

private theorem flatMap_balanced (pairs : List (Separation ℝ)) (h : ∀ s ∈ pairs, s.IsBalanced) :
    Separation.IsBalanced ⟨pairs.flatMap (·.own), pairs.flatMap (·.others)⟩ := by
  induction pairs with
  | nil =>
    simp [Separation.IsBalanced, Separation.ownForce, Separation.otherForce, sumVectors_nil,
      v3_zero, v3_add]
  | cons s rest ih =>
    have hs := h s List.mem_cons_self
    have hr := ih fun t ht => h t (List.mem_cons_of_mem _ ht)
    simp only [Separation.IsBalanced, Separation.ownForce, Separation.otherForce,
      List.flatMap_cons, List.map_append, sumVectors_append] at hs hr ⊢
    simp only [v3_zero, v3_add, V3.mk.injEq] at hs hr ⊢
    refine ⟨?_, ?_, ?_⟩ <;> linarith [hs.1, hs.2.1, hs.2.2, hr.1, hr.2.1, hr.2.2]

theorem omniRelease_balanced (d : Decoupler ℝ) (own : PartPlace ℝ)
    (children : List (PartPlace ℝ)) (parent : Option (PartPlace ℝ)) :
    (d.omniRelease own children parent).IsBalanced := by
  refine flatMap_balanced _ fun s hs => ?_
  rcases List.mem_append.1 hs with h | h
  · obtain ⟨child, -, rfl⟩ := List.mem_map.1 h
    exact oppositePushes_balanced _ _ _
  · rw [List.mem_singleton.1 h]
    exact release_balanced _ _ _

theorem kicked_momentum {s : Side ℝ} (hm : s.mass ≠ 0) (dt : ℝ) (force : V3 ℝ) :
    (s.kicked dt force).momentum = s.momentum + dt • force := by
  simp only [Side.momentum, Side.kicked, velocityChange, v3_add, v3_smul, V3.mk.injEq]
  refine ⟨?_, ?_, ?_⟩ <;> field_simp

private theorem kicked_others (dt : ℝ) : ∀ (others : List (Side ℝ)) (pushes : List (Push ℝ)),
    (∀ side ∈ others, side.mass ≠ 0) → others.length = pushes.length →
    sumVectors ((List.zipWith (fun side push => side.kicked dt push.force) others pushes).map
      (·.momentum)) =
      sumVectors (others.map (·.momentum)) + dt • sumVectors (pushes.map (·.force))
  | [], [], _, _ => by simp [sumVectors_nil, v3_zero, v3_add, v3_smul]
  | [], _ :: _, _, h => by simp at h
  | _ :: _, [], _, h => by simp at h
  | side :: others, push :: pushes, hm, h => by
    have ih := kicked_others dt others pushes (fun s hs => hm s (List.mem_cons_of_mem _ hs))
      (by simpa using h)
    simp only [List.zipWith_cons_cons, List.map_cons, sumVectors_cons]
    rw [ih, kicked_momentum (hm side List.mem_cons_self)]
    simp only [v3_add, v3_smul, V3.mk.injEq]
    refine ⟨?_, ?_, ?_⟩ <;> ring

/-- 힘의 합이 0이면 떼기 앞뒤의 총운동량이 같다. -/
theorem momentum_apply {s : Separation ℝ} (hs : s.IsBalanced) (dt : ℝ) {own : Side ℝ}
    {others : List (Side ℝ)} (hown : own.mass ≠ 0) (hothers : ∀ side ∈ others, side.mass ≠ 0)
    (hlength : others.length = s.others.length) :
    totalMomentum (s.apply dt own others) = totalMomentum (own, others) := by
  unfold totalMomentum Separation.apply
  rw [kicked_momentum hown, kicked_others dt others s.others hothers hlength]
  simp only [Separation.IsBalanced, Separation.otherForce, v3_zero, v3_add, V3.mk.injEq] at hs
  simp only [v3_add, v3_smul, V3.mk.injEq]
  refine ⟨?_, ?_, ?_⟩
  · linear_combination dt * hs.1
  · linear_combination dt * hs.2.1
  · linear_combination dt * hs.2.2

private theorem ownForce_opposite (own other : PartPlace ℝ) (force : V3 ℝ) :
    (oppositePushes own other force).ownForce = force := by
  simp [Separation.ownForce, oppositePushes, sumVectors_cons, sumVectors_nil, v3_zero, v3_add]

/-- 도킹 포트를 뗀 두 기체의 상대 속도는 떼는 포트가 보는 반대 방향으로 늘어난다. -/
theorem portRelease_relative (ejection dt : ℝ) (forward : V3 ℝ) (own other : PartPlace ℝ)
    (a b : Side ℝ) : ∃ a' b', (portRelease ejection forward own other).apply dt a [b] = (a', [b']) ∧
      a'.velocity - b'.velocity = a.velocity - b.velocity +
        separationSpeed (ejection / 2) dt a.mass b.mass • ((-1 : ℝ) • forward) := by
  refine ⟨_, _, rfl, ?_⟩
  rw [portRelease, ownForce_opposite]
  simp only [Side.kicked, velocityChange, separationSpeed, v3_add, v3_sub, v3_smul,
    num_nat, num_decimal, V3.mk.injEq]
  refine ⟨?_, ?_, ?_⟩ <;> push_cast <;> ring

theorem release_relative (d : Decoupler ℝ) (dt : ℝ) (own other : PartPlace ℝ) (a b : Side ℝ) :
    ∃ a' b', (d.release own (some other)).apply dt a [b] = (a', [b']) ∧
      a'.velocity - b'.velocity = a.velocity - b.velocity +
        separationSpeed (d.strength / 2) dt a.mass b.mass • d.away own other := by
  refine ⟨_, _, rfl, ?_⟩
  rw [Decoupler.release, ownForce_opposite]
  simp only [Side.kicked, velocityChange, separationSpeed, v3_add, v3_sub, v3_smul,
    num_nat, num_decimal, V3.mk.injEq]
  refine ⟨?_, ?_, ?_⟩ <;> push_cast <;> ring

theorem radialRelease_relative (d : Decoupler ℝ) (dt : ℝ) (own : PartPlace ℝ) (a b : Side ℝ) :
    ∃ a' b', (d.radialRelease own true).apply dt a [b] = (a', [b']) ∧
      a'.velocity - b'.velocity = a.velocity - b.velocity +
        separationSpeed (d.strength / 2) dt a.mass b.mass • ((-1 : ℝ) • d.direction) := by
  refine ⟨_, _, rfl, ?_⟩
  simp only [Decoupler.radialRelease, Separation.ownForce, List.map_cons, List.map_nil,
    sumVectors_cons, sumVectors_nil, v3_zero, Side.kicked, velocityChange, separationSpeed, v3_add,
    v3_sub, v3_smul, num_nat, num_decimal, V3.mk.injEq]
  refine ⟨?_, ?_, ?_⟩ <;> push_cast <;> ring

/-- 벌어지는 속도는 질량의 합만 알아도 이만큼은 된다. -/
theorem separationSpeed_ge {force dt a b : ℝ} (hf : 0 ≤ force) (ht : 0 ≤ dt) (ha : 0 < a)
    (hb : 0 < b) : 4 * force * dt / (a + b) ≤ separationSpeed force dt a b := by
  have h : 4 / (a + b) ≤ 1 / a + 1 / b := by
    rw [div_add_div _ _ ha.ne' hb.ne', div_le_div_iff₀ (by positivity) (by positivity)]
    nlinarith [sq_nonneg (a - b)]
  unfold separationSpeed
  rw [num_nat 1, Nat.cast_one]
  calc 4 * force * dt / (a + b) = force * dt * (4 / (a + b)) := by ring
    _ ≤ _ := mul_le_mul_of_nonneg_left h (mul_nonneg hf ht)

theorem separationSpeed_antitone {force dt a b a' b' : ℝ} (hf : 0 ≤ force) (ht : 0 ≤ dt)
    (ha : 0 < a) (hb : 0 < b) (haa : a ≤ a') (hbb : b ≤ b') :
    separationSpeed force dt a' b' ≤ separationSpeed force dt a b := by
  unfold separationSpeed
  rw [num_nat 1, Nat.cast_one]
  exact mul_le_mul_of_nonneg_left (add_le_add (one_div_le_one_div_of_le ha haa)
    (one_div_le_one_div_of_le hb hbb)) (mul_nonneg hf ht)

/-- 발사 고정대를 놓아도 두 쪽의 속도가 그대로이고 질량의 합이 그대로다. -/
theorem releaseClamp_same (clampMass : ℝ) (whole : Side ℝ) :
    (releaseClamp clampMass whole).1.velocity = whole.velocity ∧
      (releaseClamp clampMass whole).2.velocity = whole.velocity ∧
      (releaseClamp clampMass whole).1.mass + (releaseClamp clampMass whole).2.mass =
        whole.mass := by
  simp [releaseClamp]

end CouplingModel
