module

public import CouplingModel.Shell
public import CouplingModel.Merge
public import AttitudeModel.Real

/-! 실수에서 쓰는 벡터와 수의 식. -/

@[expose] public section

namespace CouplingModel

open OrbitModel AeroModel PropulsionModel AttitudeModel

theorem num_nat (n : ℕ) : @OfNat.ofNat ℝ n (wholeLiteral n) = (n : ℝ) := rfl

theorem num_decimal (digits places : ℕ) :
    @OfScientific.ofScientific ℝ decimalLiteral digits true places =
      (digits : ℝ) / ((10 ^ places : ℕ) : ℝ) := rfl

theorem lt_iff (a b : ℝ) : OrderedNum.lt a b = true ↔ a < b := by simp [OrderedNum.lt]

theorem greatest_eq (a b : ℝ) : greatest a b = max a b := by
  unfold greatest
  simp only [lt_iff]
  split_ifs with h
  · exact (max_eq_right h.le).symm
  · exact (max_eq_left (not_lt.1 h)).symm

theorem least_eq (a b : ℝ) : least a b = min a b := by
  unfold least
  simp only [lt_iff]
  split_ifs with h
  · exact (min_eq_right h.le).symm
  · exact (min_eq_left (not_lt.1 h)).symm

theorem v3_add (a b : V3 ℝ) : a + b = ⟨a.x + b.x, a.y + b.y, a.z + b.z⟩ := rfl
theorem v3_sub (a b : V3 ℝ) : a - b = ⟨a.x - b.x, a.y - b.y, a.z - b.z⟩ := rfl
theorem v3_smul (c : ℝ) (a : V3 ℝ) : c • a = ⟨c * a.x, c * a.y, c * a.z⟩ := rfl
theorem v3_dot (a b : V3 ℝ) : a.dot b = a.x * b.x + a.y * b.y + a.z * b.z := rfl
theorem v3_cross (a b : V3 ℝ) :
    a.cross b = ⟨a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x⟩ := rfl
theorem v3_norm (a : V3 ℝ) : a.norm = √(a.dot a) := rfl

theorem v3_zero : (zeroVector : V3 ℝ) = ⟨0, 0, 0⟩ := by simp [zeroVector, num_nat]

theorem total_eq (values : List ℝ) : total values = values.sum := by
  induction values with
  | nil => simp [total, num_nat]
  | cons a rest ih => simpa [total] using ih

theorem sumVectors_nil : sumVectors ([] : List (V3 ℝ)) = zeroVector := rfl
theorem sumVectors_cons (a : V3 ℝ) (rest : List (V3 ℝ)) :
    sumVectors (a :: rest) = a + sumVectors rest := rfl

theorem sumVectors_append (a b : List (V3 ℝ)) :
    sumVectors (a ++ b) = sumVectors a + sumVectors b := by
  induction a with
  | nil => simp [sumVectors_nil, v3_zero, v3_add]
  | cons v rest ih =>
    rw [List.cons_append, sumVectors_cons, sumVectors_cons, ih]
    simp [v3_add, add_assoc]

theorem dot_self_nonneg (a : V3 ℝ) : 0 ≤ a.dot a := by
  rw [v3_dot]; nlinarith [mul_self_nonneg a.x, mul_self_nonneg a.y, mul_self_nonneg a.z]

theorem dot_smul_smul (c d : ℝ) (a b : V3 ℝ) : (c • a).dot (d • b) = c * d * a.dot b := by
  simp only [v3_dot, v3_smul]; ring

end CouplingModel
