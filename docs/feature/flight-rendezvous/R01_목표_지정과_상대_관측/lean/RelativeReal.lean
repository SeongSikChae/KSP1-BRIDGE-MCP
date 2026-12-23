/-
`R01-R14`·`R01-R15`의 관계(`Relative.lean`, 유리수 판정)가 요구 문장이 말하는 실수 값에 대해 무엇을 말하는지의 증명과,
요구사항 ID 이름의 정리. Mathlib을 쓴다(오라클 실행 파일은 이 모듈을 import하지 않는다).

실수 뜻(`R01` 용어를 그대로 옮김):
* 거리 = ‖목표 위치 − 자기 기준점‖, 상대 속력 = ‖상대 속도‖, 다가가는 속도 = 상대 속도 · (상대 위치 / ‖상대 위치‖).
* 축 방향 거리 = (자기 기준점 − 목표 위치) · â, 옆 오차 = ‖(자기 기준점 − 목표 위치) − ((자기 기준점 − 목표 위치)·â) â‖.
  â는 목표 축 방향의 단위 벡터(목표 축 / ‖목표 축‖).
* 축 사이 각 = arccos((s · (−a)) / (‖s‖‖a‖)) · 180/π (s 자기 기준 축, a 목표 축).

뜻의 정리: `valsOk_iff`·`axLatOk_iff`(판정이 허용 안과 같다, ↔), `angle_sound`(통과하면 허용 안),
`angle_complete`(허용 − `slackAngle` 안이면 통과). 판정 띠를 받아들인 것은 `D01_05`다.
모델은 실수 정의값에 1e-7 안으로 가까운 유리수다(`near`).
-/
module

public import Mathlib.Analysis.SpecialFunctions.Trigonometric.SeriesBounds
public import Mathlib.Analysis.SpecialFunctions.Trigonometric.Inverse
public import Mathlib.Analysis.Real.Pi.Bounds
public import Mathlib.Tactic
public import Relative

@[expose] public section

namespace Relative

/-! ## 실수 벡터와 실수 뜻 -/

structure R3 where
  x : ℝ
  y : ℝ
  z : ℝ

def R3.dot (a b : R3) : ℝ := a.x * b.x + a.y * b.y + a.z * b.z
def R3.sub (a b : R3) : R3 := ⟨a.x - b.x, a.y - b.y, a.z - b.z⟩
def R3.smul (c : ℝ) (a : R3) : R3 := ⟨c * a.x, c * a.y, c * a.z⟩
def R3.neg (a : R3) : R3 := ⟨-a.x, -a.y, -a.z⟩
noncomputable def R3.norm (a : R3) : ℝ := Real.sqrt (a.dot a)

def V3.toR (v : V3) : R3 := ⟨v.x, v.y, v.z⟩

noncomputable def distR (x : Obs) : ℝ := x.rpos.toR.norm
noncomputable def speedR (x : Obs) : ℝ := x.rvel.toR.norm
noncomputable def closingR (x : Obs) : ℝ := x.rvel.toR.dot (x.rpos.toR.smul (1 / x.rpos.toR.norm))

noncomputable def unitR (a : R3) : R3 := a.smul (1 / a.norm)
noncomputable def axialR (x : In15) : ℝ := x.dpos.toR.dot (unitR x.targetAxis.toR)
noncomputable def lateralR (x : In15) : ℝ :=
  (x.dpos.toR.sub ((unitR x.targetAxis.toR).smul (axialR x))).norm
noncomputable def angleOf (s a : V3) : ℝ :=
  Real.arccos ((s.toR.dot a.toR.neg) / (s.toR.norm * a.toR.norm)) * 180 / Real.pi
noncomputable def angleR (x : In15) : ℝ := angleOf x.self.axis x.targetAxis

/-! ## 유리수 → 실수 -/

@[simp] theorem dot_toR (a b : V3) : a.toR.dot b.toR = ((a.dot b : ℚ) : ℝ) := by
  simp [R3.dot, V3.toR, V3.dot]

theorem dot_self_nonneg (a : V3) : 0 ≤ a.dot a := by
  unfold V3.dot; nlinarith [mul_self_nonneg a.x, mul_self_nonneg a.y, mul_self_nonneg a.z]

/-- 코시–슈바르츠(유리수). -/
theorem cauchy (a b : V3) : a.dot b * a.dot b ≤ a.dot a * b.dot b := by
  have h : a.dot a * b.dot b - a.dot b * a.dot b =
      (a.x * b.y - a.y * b.x) ^ 2 + (a.y * b.z - a.z * b.y) ^ 2 + (a.z * b.x - a.x * b.z) ^ 2 := by
    unfold V3.dot; ring
  nlinarith [sq_nonneg (a.x * b.y - a.y * b.x), sq_nonneg (a.y * b.z - a.z * b.y),
    sq_nonneg (a.z * b.x - a.x * b.z)]

theorem norm_toR (a : V3) : a.toR.norm = Real.sqrt ((a.dot a : ℚ) : ℝ) := by
  simp [R3.norm]

/-! ## 제곱근 비교 -/

theorem key (a b t : ℝ) (ht : 0 ≤ t) :
    ((b ≤ 0 ∧ a ≤ 0 ∧ b * b * (t * t) ≤ a * a) ∨ (0 < b ∧ (a ≤ 0 ∨ a * a ≤ b * b * (t * t)))) ↔
      a ≤ b * t := by
  constructor
  · rintro (⟨hb, ha, h⟩ | ⟨hb, ha | h⟩)
    · have hbt : b * t ≤ 0 := mul_nonpos_of_nonpos_of_nonneg hb ht
      nlinarith
    · nlinarith [mul_nonneg hb.le ht]
    · have hbt : 0 ≤ b * t := mul_nonneg hb.le ht
      nlinarith
  · intro h
    by_cases hb : 0 < b
    · right
      refine ⟨hb, ?_⟩
      by_cases ha : a ≤ 0
      · exact Or.inl ha
      · right; push Not at ha; nlinarith
    · left
      push Not at hb
      have hbt : b * t ≤ 0 := mul_nonpos_of_nonpos_of_nonneg hb ht
      refine ⟨hb, by linarith, ?_⟩
      nlinarith

theorem leMulSqrt_iff (a b n : ℚ) (hn : 0 ≤ n) :
    LeMulSqrt a b n ↔ (a : ℝ) ≤ b * Real.sqrt n := by
  have ht := Real.sqrt_nonneg (n : ℝ)
  have htt : Real.sqrt (n : ℝ) * Real.sqrt n = n := Real.mul_self_sqrt (by exact_mod_cast hn)
  rw [← key _ _ _ ht, htt]
  unfold LeMulSqrt
  constructor <;>
  · rintro (⟨h1, h2, h3⟩ | ⟨h1, h2 | h2⟩)
    · left; exact ⟨by exact_mod_cast h1, by exact_mod_cast h2, by exact_mod_cast h3⟩
    · right; exact ⟨by exact_mod_cast h1, Or.inl (by exact_mod_cast h2)⟩
    · right; exact ⟨by exact_mod_cast h1, Or.inr (by exact_mod_cast h2)⟩

theorem mulSqrtLe_iff (b n a : ℚ) (hn : 0 ≤ n) :
    MulSqrtLe b n a ↔ (b : ℝ) * Real.sqrt n ≤ a := by
  unfold MulSqrtLe
  rw [leMulSqrt_iff _ _ _ hn]
  push_cast
  constructor <;> intro h <;> linarith

theorem sqrtOk_iff (o n : ℚ) (hn : 0 ≤ n) :
    SqrtOk o n ↔ |(o : ℝ) - Real.sqrt n| ≤ tol o := by
  unfold SqrtOk
  rw [leMulSqrt_iff _ _ _ hn, mulSqrtLe_iff _ _ _ hn, abs_le]
  push_cast
  constructor
  · rintro ⟨h1, h2⟩; constructor <;> linarith
  · rintro ⟨h1, h2⟩; constructor <;> linarith

theorem ratioOk_iff (o k n : ℚ) (hn : 0 < n) :
    RatioOk o k n ↔ |(o : ℝ) - k / Real.sqrt n| ≤ tol o := by
  have hs : 0 < Real.sqrt (n : ℝ) := Real.sqrt_pos.mpr (by exact_mod_cast hn)
  unfold RatioOk
  rw [mulSqrtLe_iff _ _ _ hn.le, leMulSqrt_iff _ _ _ hn.le, abs_le]
  have hne : n ≠ 0 := ne_of_gt hn
  simp only [hne, false_or]
  push_cast
  constructor
  · rintro ⟨h1, h2⟩
    have e1 : (k : ℝ) / Real.sqrt n ≤ o + tol o := by rw [div_le_iff₀ hs]; linarith
    have e2 : (o : ℝ) - tol o ≤ k / Real.sqrt n := by rw [le_div_iff₀ hs]; linarith
    constructor <;> linarith
  · rintro ⟨h1, h2⟩
    have e1 : (k : ℝ) / Real.sqrt n ≤ o + tol o := by linarith
    have e2 : (o : ℝ) - tol o ≤ k / Real.sqrt n := by linarith
    rw [div_le_iff₀ hs] at e1
    rw [le_div_iff₀ hs] at e2
    exact ⟨by linarith, by linarith⟩

/-! ## R01-R14의 뜻 -/

theorem distR_eq (x : Obs) : distR x = Real.sqrt ((x.rpos.dot x.rpos : ℚ) : ℝ) := norm_toR _
theorem speedR_eq (x : Obs) : speedR x = Real.sqrt ((x.rvel.dot x.rvel : ℚ) : ℝ) := norm_toR _

theorem closingR_eq (x : Obs) :
    closingR x = ((x.rvel.dot x.rpos : ℚ) : ℝ) / Real.sqrt ((x.rpos.dot x.rpos : ℚ) : ℝ) := by
  unfold closingR
  rw [norm_toR]
  simp only [R3.dot, R3.smul, V3.toR, V3.dot]
  push_cast
  ring

/-- `R01-R14` 관계의 뜻: 목표가 있으면 세 값이 실수 정의값과 허용 안에서 같다(거리가 0이면 다가가는 속도는
판정하지 않는다. `R01` 범위 밖 "거리가 0일 때의 다가가는 속도 값"). 판정은 정확하다(↔). -/
theorem valsOk_iff (x : Obs) (v : Vals) :
    ValsOk x v ↔
      |(v.dist : ℝ) - distR x| ≤ tol v.dist ∧ |(v.speed : ℝ) - speedR x| ≤ tol v.speed ∧
        (x.rpos.dot x.rpos = 0 ∨ |(v.closing : ℝ) - closingR x| ≤ tol v.closing) := by
  unfold ValsOk
  rw [sqrtOk_iff _ _ (dot_self_nonneg _), sqrtOk_iff _ _ (dot_self_nonneg _), distR_eq, speedR_eq,
    closingR_eq]
  apply and_congr Iff.rfl
  apply and_congr Iff.rfl
  by_cases h0 : x.rpos.dot x.rpos = 0
  · simp [RatioOk, h0]
  · have hp : 0 < x.rpos.dot x.rpos := lt_of_le_of_ne (dot_self_nonneg _) (Ne.symm h0)
    rw [ratioOk_iff _ _ _ hp]
    simp [h0]

/-! ## R01-R15(축 방향 거리·옆 오차)의 뜻 -/

theorem axialR_eq (x : In15) (_h : 0 < x.targetAxis.dot x.targetAxis) :
    axialR x = ((x.dpos.dot x.targetAxis : ℚ) : ℝ) /
      Real.sqrt ((x.targetAxis.dot x.targetAxis : ℚ) : ℝ) := by
  unfold axialR unitR
  rw [norm_toR]
  simp only [R3.dot, R3.smul, V3.toR, V3.dot]
  push_cast
  ring

theorem lat_core (d1 d2 d3 a1 a2 a3 s : ℝ) (hs : 0 < s) (hss : s * s = a1 * a1 + a2 * a2 + a3 * a3) :
    (d1 - 1 / s * a1 * ((d1 * a1 + d2 * a2 + d3 * a3) / s)) * (d1 - 1 / s * a1 * ((d1 * a1 + d2 * a2 + d3 * a3) / s)) +
    (d2 - 1 / s * a2 * ((d1 * a1 + d2 * a2 + d3 * a3) / s)) * (d2 - 1 / s * a2 * ((d1 * a1 + d2 * a2 + d3 * a3) / s)) +
    (d3 - 1 / s * a3 * ((d1 * a1 + d2 * a2 + d3 * a3) / s)) * (d3 - 1 / s * a3 * ((d1 * a1 + d2 * a2 + d3 * a3) / s))
      = (d1 * d1 + d2 * d2 + d3 * d3) - (d1 * a1 + d2 * a2 + d3 * a3) * (d1 * a1 + d2 * a2 + d3 * a3) /
          (a1 * a1 + a2 * a2 + a3 * a3) := by
  have hs0 : s ≠ 0 := ne_of_gt hs
  have e : (d1 - 1 / s * a1 * ((d1 * a1 + d2 * a2 + d3 * a3) / s)) * (d1 - 1 / s * a1 * ((d1 * a1 + d2 * a2 + d3 * a3) / s)) +
    (d2 - 1 / s * a2 * ((d1 * a1 + d2 * a2 + d3 * a3) / s)) * (d2 - 1 / s * a2 * ((d1 * a1 + d2 * a2 + d3 * a3) / s)) +
    (d3 - 1 / s * a3 * ((d1 * a1 + d2 * a2 + d3 * a3) / s)) * (d3 - 1 / s * a3 * ((d1 * a1 + d2 * a2 + d3 * a3) / s))
      = (d1 * d1 + d2 * d2 + d3 * d3) - 2 * (d1 * a1 + d2 * a2 + d3 * a3) ^ 2 / (s * s) +
        (d1 * a1 + d2 * a2 + d3 * a3) ^ 2 * (a1 * a1 + a2 * a2 + a3 * a3) / ((s * s) * (s * s)) := by
    field_simp
    ring
  rw [e, hss]
  have hA : a1 * a1 + a2 * a2 + a3 * a3 ≠ 0 := by rw [← hss]; positivity
  field_simp
  ring

theorem lateralR_eq (x : In15) (h : 0 < x.targetAxis.dot x.targetAxis) :
    lateralR x = Real.sqrt ((x.latSq : ℚ) : ℝ) := by
  unfold lateralR
  rw [axialR_eq x h]
  unfold R3.norm
  congr 1
  have hA : (0 : ℝ) < ((x.targetAxis.dot x.targetAxis : ℚ) : ℝ) := by exact_mod_cast h
  have hs := Real.sqrt_pos.mpr hA
  have hss := Real.mul_self_sqrt hA.le
  simp only [unitR, R3.norm, dot_toR]
  generalize Real.sqrt ((x.targetAxis.dot x.targetAxis : ℚ) : ℝ) = s at hs hss ⊢
  simp only [In15.latSq, R3.sub, R3.smul, R3.dot, V3.toR, V3.dot] at hss ⊢
  push_cast at hss ⊢
  have key := lat_core (x.dpos.x : ℝ) x.dpos.y x.dpos.z x.targetAxis.x x.targetAxis.y x.targetAxis.z s hs hss
  linear_combination key

theorem latSq_nonneg (x : In15) (h : 0 < x.targetAxis.dot x.targetAxis) : 0 ≤ x.latSq := by
  unfold In15.latSq
  have := cauchy x.dpos x.targetAxis
  rw [sub_nonneg, div_le_iff₀ h]
  linarith

/-- `R01-R15`의 축 방향 거리·옆 오차 판정의 뜻(정확한 ↔). 목표 축이 영벡터이면 판정하지 않는다. -/
theorem axLatOk_iff (x : In15) (v : PortVals) :
    AxLatOk x v ↔
      x.targetAxis.dot x.targetAxis = 0 ∨
        (|(v.axial : ℝ) - axialR x| ≤ tol v.axial ∧ |(v.lateral : ℝ) - lateralR x| ≤ tol v.lateral) := by
  unfold AxLatOk
  by_cases h0 : x.targetAxis.dot x.targetAxis = 0
  · simp [h0]
  · have hp : 0 < x.targetAxis.dot x.targetAxis := lt_of_le_of_ne (dot_self_nonneg _) (Ne.symm h0)
    rw [ratioOk_iff _ _ _ hp, sqrtOk_iff _ _ (latSq_nonneg x hp), axialR_eq x hp, lateralR_eq x hp]

/-! ## 모델: 실수 정의값에 1e-7 안으로 가까운 유리수 -/

theorem exists_near (r : ℝ) : ∃ q : ℚ, |(q : ℝ) - r| < 1 / 10 ^ 7 := by
  have he : (0 : ℝ) < 1 / 10 ^ 7 := by positivity
  obtain ⟨q, h1, h2⟩ := exists_rat_btwn (show r - 1 / 10 ^ 7 < r + 1 / 10 ^ 7 by linarith)
  exact ⟨q, abs_sub_lt_iff.mpr ⟨by linarith, by linarith⟩⟩

noncomputable def near (r : ℝ) : ℚ := Classical.choose (exists_near r)

theorem near_spec (r : ℝ) : |(near r : ℝ) - r| < 1 / 10 ^ 7 := Classical.choose_spec (exists_near r)

theorem epsAbs_le_tol (o : ℚ) : ((epsAbs : ℚ) : ℝ) ≤ tol o := by
  have : epsAbs ≤ tol o := by
    unfold tol absQ epsRel
    split <;> nlinarith
  exact_mod_cast this

theorem near_ok (r : ℝ) : |(near r : ℝ) - r| ≤ tol (near r) := by
  have h1 := near_spec r
  have h2 := epsAbs_le_tol (near r)
  have h3 : (1 : ℝ) / 10 ^ 7 ≤ ((epsAbs : ℚ) : ℝ) := by unfold epsAbs; norm_num
  linarith

noncomputable def model14 : In14 → Out14
  | none => none
  | some x => some { dist := near (distR x), speed := near (speedR x), closing := near (closingR x) }

/-! ## 축 사이 각 -/

theorem fact_eq (n : ℕ) : fact n = n.factorial := by
  induction n with
  | zero => rfl
  | succ n ih => simp [fact, Nat.factorial_succ, ih]

theorem cosSum_cast (x : ℚ) (n : ℕ) :
    ((cosSum x n : ℚ) : ℝ) =
      ∑ i ∈ Finset.range n, (-1 : ℝ) ^ i * (x : ℝ) ^ (2 * i) / ((2 * i).factorial : ℝ) := by
  induction n with
  | zero => simp [cosSum]
  | succ n ih =>
    rw [Finset.sum_range_succ, ← ih]
    simp [cosSum, fact_eq]

theorem cosSum30_le (y : ℚ) : ((cosSum y 30 : ℚ) : ℝ) ≤ Real.cos y := by
  by_cases hy : y = 0
  · subst hy
    have : cosSum 0 30 = 1 := by decide +kernel
    rw [this]; simp
  · rw [cosSum_cast]
    exact (Real.sum_lt_cos (by exact_mod_cast hy) (by decide) (by norm_num)).le

theorem le_cosSum31 (y : ℚ) : Real.cos y ≤ ((cosSum y 31 : ℚ) : ℝ) := by
  rw [cosSum_cast]
  exact Real.cos_le_sum _ (by decide)

theorem cosSum_gap (y : ℚ) : cosSum y 31 - cosSum y 30 = y ^ 60 / (fact 60 : ℚ) := by
  show cosSum y 30 + (-1) ^ 30 * y ^ (2 * 30) / (fact (2 * 30) : ℚ) - cosSum y 30 = _
  norm_num

/-- 테일러 꼬리의 상한(0 ≤ y ≤ 4). -/
def E0 : ℚ := 4 ^ 60 / (fact 60 : ℚ)

theorem gap_le (y : ℚ) (h0 : 0 ≤ y) (h4 : y ≤ 4) : cosSum y 31 - cosSum y 30 ≤ E0 := by
  rw [cosSum_gap, E0]
  have hf : (0 : ℚ) < (fact 60 : ℚ) := by rw [fact_eq]; exact_mod_cast Nat.factorial_pos 60
  exact div_le_div_of_nonneg_right (pow_le_pow_left₀ h0 h4 60) hf.le

theorem piLo_lt : ((piLo : ℚ) : ℝ) < Real.pi := by
  have h := Real.pi_gt_d20
  unfold piLo; push_cast; norm_num at h ⊢; linarith

theorem piLo_pos : (0 : ℝ) < ((piLo : ℚ) : ℝ) := by unfold piLo; push_cast; norm_num

theorem pi_lt_piHi : Real.pi < ((piHi : ℚ) : ℝ) := by
  have h := Real.pi_lt_d20
  unfold piHi; push_cast; norm_num at h ⊢; linarith

theorem cos_gap {a b : ℝ} (ha : 0 ≤ a) (hab : a ≤ b) (hb : b ≤ Real.pi) :
    2 * ((b - a) / Real.pi) ^ 2 ≤ Real.cos a - Real.cos b := by
  have hpi := Real.pi_pos
  rw [Real.cos_sub_cos]
  have e : (a - b) / 2 = -((b - a) / 2) := by ring
  rw [e, Real.sin_neg]
  have hh0 : 0 ≤ (b - a) / 2 := by linarith
  have hh1 : (b - a) / 2 ≤ Real.pi / 2 := by linarith
  have e2 : (b - a) / Real.pi = 2 / Real.pi * ((b - a) / 2) := by field_simp
  have sh : (b - a) / Real.pi ≤ Real.sin ((b - a) / 2) := by
    rw [e2]; exact Real.mul_le_sin hh0 hh1
  have sw : (b - a) / Real.pi ≤ Real.sin ((a + b) / 2) := by
    by_cases hw : (a + b) / 2 ≤ Real.pi / 2
    · have s1 := Real.mul_le_sin (by linarith) hw
      have s2 : 2 / Real.pi * ((b - a) / 2) ≤ 2 / Real.pi * ((a + b) / 2) :=
        mul_le_mul_of_nonneg_left (by linarith) (by positivity)
      rw [e2]; linarith
    · push Not at hw
      rw [← Real.sin_pi_sub]
      have s1 := Real.mul_le_sin (x := Real.pi - (a + b) / 2) (by linarith) (by linarith)
      have s2 : 2 / Real.pi * ((b - a) / 2) ≤ 2 / Real.pi * (Real.pi - (a + b) / 2) :=
        mul_le_mul_of_nonneg_left (by linarith) (by positivity)
      rw [e2]; linarith
  have q0 : 0 ≤ (b - a) / Real.pi := div_nonneg (by linarith) hpi.le
  nlinarith [mul_le_mul sh sw q0 (le_trans q0 sh)]

theorem cosLo_le (q : ℚ) (h0 : 0 < q) (_h1 : q ≤ 1) : ((cosLo q : ℚ) : ℝ) ≤ Real.cos (q * Real.pi) := by
  have hpi := Real.pi_pos
  have hlo := piLo_lt
  have hhi := pi_lt_piHi
  have hq0 : (0 : ℝ) < q := by exact_mod_cast h0
  unfold cosLo
  split_ifs with hy
  · have hy' : ((q * piHi : ℚ) : ℝ) ≤ piLo := by exact_mod_cast hy
    push_cast at hy'
    calc ((cosSum (q * piHi) 30 : ℚ) : ℝ) ≤ Real.cos ((q * piHi : ℚ) : ℝ) := cosSum30_le _
      _ ≤ Real.cos (q * Real.pi) := by
        apply Real.cos_le_cos_of_nonneg_of_le_pi (by positivity)
        · push_cast; linarith
        · push_cast; exact mul_le_mul_of_nonneg_left hhi.le hq0.le
  · push_cast; exact Real.neg_one_le_cos _

theorem cos_le_cosHi (q : ℚ) (h0 : 0 ≤ q) (h1 : q ≤ 1) : Real.cos (q * Real.pi) ≤ ((cosHi q : ℚ) : ℝ) := by
  have hpi := Real.pi_pos
  have hlo := piLo_lt
  have hq0 : (0 : ℝ) ≤ q := by exact_mod_cast h0
  have hq1 : (q : ℝ) ≤ 1 := by exact_mod_cast h1
  have hp0 := piLo_pos
  unfold cosHi
  dsimp only
  split_ifs with ht
  · push_cast; exact Real.cos_le_one _
  · calc Real.cos (q * Real.pi) ≤ Real.cos ((q * piLo : ℚ) : ℝ) := by
          apply Real.cos_le_cos_of_nonneg_of_le_pi
          · push_cast; exact mul_nonneg hq0 (by linarith)
          · nlinarith
          · push_cast; exact mul_le_mul_of_nonneg_left hlo.le hq0
      _ ≤ _ := le_cosSum31 _

/-- 각을 도로 바꾼 값과 θ의 차가 t 안이면 라디안 구간 안이다. -/
theorem deg_iff (T θ t : ℝ) : |T * 180 / Real.pi - θ| ≤ t ↔
    (θ - t) / 180 * Real.pi ≤ T ∧ T ≤ (θ + t) / 180 * Real.pi := by
  have hpi := Real.pi_pos
  rw [abs_le]
  constructor
  · rintro ⟨h1, h2⟩
    have e1 : θ - t ≤ T * 180 / Real.pi := by linarith
    have e2 : T * 180 / Real.pi ≤ θ + t := by linarith
    rw [le_div_iff₀ hpi] at e1
    rw [div_le_iff₀ hpi] at e2
    constructor <;> nlinarith
  · rintro ⟨h1, h2⟩
    have e1 : θ - t ≤ T * 180 / Real.pi := by rw [le_div_iff₀ hpi]; nlinarith
    have e2 : T * 180 / Real.pi ≤ θ + t := by rw [div_le_iff₀ hpi]; nlinarith
    constructor <;> linarith

theorem angleOf_eq (s a : V3) :
    angleOf s a = Real.arccos (((-(s.dot a) : ℚ) : ℝ) / Real.sqrt ((s.dot s * a.dot a : ℚ) : ℝ)) * 180 / Real.pi := by
  unfold angleOf
  congr 3
  rw [norm_toR, norm_toR]
  push_cast
  rw [Real.sqrt_mul (by exact_mod_cast dot_self_nonneg s)]
  congr 1
  simp [R3.dot, R3.neg, V3.toR, V3.dot]
  ring

theorem c_bounds (s a : V3) (hn : 0 < s.dot s * a.dot a) :
    -1 ≤ ((-(s.dot a) : ℚ) : ℝ) / Real.sqrt ((s.dot s * a.dot a : ℚ) : ℝ) ∧
      ((-(s.dot a) : ℚ) : ℝ) / Real.sqrt ((s.dot s * a.dot a : ℚ) : ℝ) ≤ 1 := by
  have hs : 0 < Real.sqrt ((s.dot s * a.dot a : ℚ) : ℝ) := Real.sqrt_pos.mpr (by exact_mod_cast hn)
  have hk : |((-(s.dot a) : ℚ) : ℝ)| ≤ Real.sqrt ((s.dot s * a.dot a : ℚ) : ℝ) := by
    apply Real.abs_le_sqrt
    have := cauchy s a
    have : ((-(s.dot a)) ^ 2 : ℚ) ≤ s.dot s * a.dot a := by nlinarith
    exact_mod_cast this
  rw [abs_le] at hk
  constructor
  · rw [le_div_iff₀ hs]; linarith
  · rw [div_le_iff₀ hs]; linarith

/-- 판정 띠(`D01_05`): 완전성 정리에서 허용보다 이만큼(°) 안쪽이면 반드시 통과한다. -/
def slackAngle : ℚ := 1 / 1000000

/-- `G`: 띠를 라디안으로 바꾼 값에서 π 구간 폭을 뺀 아래 한계. -/
def gapG : ℚ := slackAngle / 180 * piLo - (piHi - piLo)

theorem gapG_pos : 0 < gapG := by unfold gapG slackAngle piLo piHi; norm_num

theorem E0_lt : E0 < gapG ^ 2 / 8 := by
  unfold E0 gapG slackAngle piLo piHi
  rw [fact_eq]
  decide +kernel

theorem rel_le_iff (k b n : ℚ) (hn : 0 < n) :
    LeMulSqrt k b n ↔ ((k : ℚ) : ℝ) / Real.sqrt (n : ℝ) ≤ b := by
  have hs : 0 < Real.sqrt (n : ℝ) := Real.sqrt_pos.mpr (by exact_mod_cast hn)
  rw [leMulSqrt_iff _ _ _ hn.le, div_le_iff₀ hs]

theorem rel_ge_iff (k b n : ℚ) (hn : 0 < n) :
    MulSqrtLe b n k ↔ (b : ℝ) ≤ ((k : ℚ) : ℝ) / Real.sqrt (n : ℝ) := by
  have hs : 0 < Real.sqrt (n : ℝ) := Real.sqrt_pos.mpr (by exact_mod_cast hn)
  rw [mulSqrtLe_iff _ _ _ hn.le, le_div_iff₀ hs]

/-- 건전성: 판정이 통과하면 축 사이 각이 실수 정의값과 `tolAngle` 안에서 같다. -/
theorem angle_sound (s a : V3) (θ : ℚ) (hn : s.dot s * a.dot a ≠ 0) (h : AngleOk s a θ) :
    |angleOf s a - θ| ≤ tolAngle := by
  have hpos : 0 < s.dot s * a.dot a :=
    lt_of_le_of_ne (mul_nonneg (dot_self_nonneg s) (dot_self_nonneg a)) (Ne.symm hn)
  have hpi := Real.pi_pos
  have h' : (s.dot s * a.dot a = 0) ∨
      ((((θ - tolAngle) / 180) ≤ 0 ∨ (((θ - tolAngle) / 180) ≤ 1 ∧
          LeMulSqrt (-(s.dot a)) (cosLo ((θ - tolAngle) / 180)) (s.dot s * a.dot a))) ∧
       (1 ≤ (θ + tolAngle) / 180 ∨ (0 ≤ (θ + tolAngle) / 180 ∧ (θ + tolAngle) / 180 ≤ 1 ∧
          MulSqrtLe (cosHi ((θ + tolAngle) / 180)) (s.dot s * a.dot a) (-(s.dot a))))) := h
  rcases h' with h0 | ⟨hl, hu⟩
  · exact absurd h0 hn
  rw [angleOf_eq, deg_iff]
  obtain ⟨cl, cu⟩ := c_bounds s a hpos
  set c := ((-(s.dot a) : ℚ) : ℝ) / Real.sqrt ((s.dot s * a.dot a : ℚ) : ℝ) with hc
  have hT0 := Real.arccos_nonneg c
  have hTpi := Real.arccos_le_pi c
  constructor
  · -- 아래쪽
    by_cases hq : (θ - tolAngle) / 180 ≤ 0
    · have : ((θ : ℝ) - tolAngle) / 180 ≤ 0 := by exact_mod_cast hq
      nlinarith
    · push Not at hq
      rcases hl with hl | ⟨hq1, hk⟩
      · exact absurd hl (not_le.mpr hq)
      rw [rel_le_iff _ _ _ hpos] at hk
      have hcos := cosLo_le _ hq hq1
      have hq' : (0 : ℝ) ≤ (((θ - tolAngle) / 180 : ℚ) : ℝ) := by exact_mod_cast hq.le
      have hq1' : (((θ - tolAngle) / 180 : ℚ) : ℝ) ≤ 1 := by exact_mod_cast hq1
      have := Real.arccos_le_arccos (le_trans hk hcos)
      rw [Real.arccos_cos (by positivity) (by nlinarith)] at this
      have e : (((θ - tolAngle) / 180 : ℚ) : ℝ) = ((θ : ℝ) - tolAngle) / 180 := by push_cast; ring
      rw [e] at this
      exact this
  · -- 위쪽
    rcases hu with hu | ⟨hq0, hq1, hk⟩
    · have : (1 : ℝ) ≤ ((θ : ℝ) + tolAngle) / 180 := by exact_mod_cast hu
      nlinarith
    · rw [rel_ge_iff _ _ _ hpos] at hk
      have hcos := cos_le_cosHi _ hq0 hq1
      have hq' : (0 : ℝ) ≤ (((θ + tolAngle) / 180 : ℚ) : ℝ) := by exact_mod_cast hq0
      have hq1' : (((θ + tolAngle) / 180 : ℚ) : ℝ) ≤ 1 := by exact_mod_cast hq1
      have := Real.arccos_le_arccos (le_trans hcos hk)
      rw [Real.arccos_cos (by positivity) (by nlinarith)] at this
      have e : (((θ + tolAngle) / 180 : ℚ) : ℝ) = ((θ : ℝ) + tolAngle) / 180 := by push_cast; ring
      rw [e] at this
      exact this

/-- 완전성: 축 사이 각이 실수 정의값과 `tolAngle − slackAngle` 안에서 같으면 판정이 통과한다. -/
theorem angle_complete (s a : V3) (θ : ℚ) (hn : s.dot s * a.dot a ≠ 0)
    (h : |angleOf s a - θ| ≤ ((tolAngle - slackAngle : ℚ) : ℝ)) : AngleOk s a θ := by
  have hpos : 0 < s.dot s * a.dot a :=
    lt_of_le_of_ne (mul_nonneg (dot_self_nonneg s) (dot_self_nonneg a)) (Ne.symm hn)
  have hpi := Real.pi_pos
  have hlo := piLo_lt
  have hhi := pi_lt_piHi
  have hG := gapG_pos
  have hE : ((E0 : ℚ) : ℝ) < ((gapG ^ 2 / 8 : ℚ) : ℝ) := by exact_mod_cast E0_lt
  rw [angleOf_eq, deg_iff] at h
  obtain ⟨cl, cu⟩ := c_bounds s a hpos
  set c := ((-(s.dot a) : ℚ) : ℝ) / Real.sqrt ((s.dot s * a.dot a : ℚ) : ℝ) with hc
  set T := Real.arccos c with hTdef
  have hT0 : 0 ≤ T := Real.arccos_nonneg c
  have hTpi : T ≤ Real.pi := Real.arccos_le_pi c
  have hcT : Real.cos T = c := Real.cos_arccos cl cu
  obtain ⟨hL, hU⟩ := h
  push_cast at hL hU
  show (s.dot s * a.dot a = 0) ∨
      ((((θ - tolAngle) / 180) ≤ 0 ∨ (((θ - tolAngle) / 180) ≤ 1 ∧
          LeMulSqrt (-(s.dot a)) (cosLo ((θ - tolAngle) / 180)) (s.dot s * a.dot a))) ∧
       (1 ≤ (θ + tolAngle) / 180 ∨ (0 ≤ (θ + tolAngle) / 180 ∧ (θ + tolAngle) / 180 ≤ 1 ∧
          MulSqrtLe (cosHi ((θ + tolAngle) / 180)) (s.dot s * a.dot a) (-(s.dot a)))))
  right
  set ql := (θ - tolAngle) / 180 with hql
  set qh := (θ + tolAngle) / 180 with hqh
  have hql' : ((ql : ℚ) : ℝ) = ((θ : ℝ) - tolAngle) / 180 := by rw [hql]; push_cast; ring
  have hqh' : ((qh : ℚ) : ℝ) = ((θ : ℝ) + tolAngle) / 180 := by rw [hqh]; push_cast; ring
  -- T ≥ (ql + δ/180)π, T ≤ (qh − δ/180)π
  have hTL : (((ql + slackAngle / 180 : ℚ)) : ℝ) * Real.pi ≤ T := by
    push_cast; rw [hql']; nlinarith
  have hTU : T ≤ (((qh - slackAngle / 180 : ℚ)) : ℝ) * Real.pi := by
    push_cast; rw [hqh']; nlinarith
  have hsl : (0 : ℚ) < slackAngle := by unfold slackAngle; norm_num
  constructor
  · by_cases hq : ql ≤ 0
    · exact Or.inl hq
    right
    push Not at hq
    -- ql + δ/180 ≤ 1
    have hq1 : ql + slackAngle / 180 ≤ 1 := by
      have : (((ql + slackAngle / 180 : ℚ)) : ℝ) ≤ 1 := by
        by_contra hc1; push Not at hc1; nlinarith
      exact_mod_cast this
    refine ⟨by linarith, ?_⟩
    rw [rel_le_iff _ _ _ hpos, ← hc]
    unfold cosLo
    split_ifs with hy
    · -- y = ql·piHi
      have hy0 : (0 : ℚ) ≤ ql * piHi := by unfold piHi at *; positivity
      have hy4 : ql * piHi ≤ 4 := by
        have : ql * piHi ≤ piLo := hy
        unfold piLo at this; linarith
      have hyr : ((ql * piHi : ℚ) : ℝ) ≤ Real.pi := by
        have : ((ql * piHi : ℚ) : ℝ) ≤ piLo := by exact_mod_cast hy
        linarith
      -- T − y ≥ G
      have hgap : ((gapG : ℚ) : ℝ) ≤ T - ((ql * piHi : ℚ) : ℝ) := by
        have hq1r : ((ql : ℚ) : ℝ) ≤ 1 := by
          have : ql ≤ 1 := by linarith
          exact_mod_cast this
        have hqr : (0 : ℝ) ≤ ql := by exact_mod_cast hq.le
        unfold gapG
        push_cast at hTL ⊢
        have h1 : ((ql : ℚ) : ℝ) * (piHi - Real.pi) ≤ (piHi : ℝ) - piLo := by
          have : ((ql : ℚ) : ℝ) * (piHi - Real.pi) ≤ 1 * (piHi - Real.pi) :=
            mul_le_mul_of_nonneg_right hq1r (by linarith)
          linarith
        have h2 : (slackAngle : ℝ) / 180 * piLo ≤ (slackAngle : ℝ) / 180 * Real.pi := by
          have : (0 : ℝ) ≤ (slackAngle : ℝ) / 180 := by
            have : (0 : ℝ) < slackAngle := by exact_mod_cast hsl
            positivity
          exact mul_le_mul_of_nonneg_left hlo.le this
        nlinarith
      have hG0 : (0 : ℝ) < gapG := by exact_mod_cast hG
      have hcg := cos_gap (a := ((ql * piHi : ℚ) : ℝ)) (b := T) (by exact_mod_cast hy0) (by linarith) hTpi
      have hsq : ((gapG : ℚ) : ℝ) ^ 2 / 8 ≤ 2 * ((T - ((ql * piHi : ℚ) : ℝ)) / Real.pi) ^ 2 := by
        have hG' : (0 : ℝ) < gapG := by exact_mod_cast hG
        have hd : ((gapG : ℚ) : ℝ) / 4 ≤ (T - ((ql * piHi : ℚ) : ℝ)) / Real.pi := by
          rw [le_div_iff₀ hpi]
          have : Real.pi ≤ 4 := by unfold piHi at hhi; push_cast at hhi; linarith
          nlinarith
        have hd0 : (0 : ℝ) ≤ (gapG : ℝ) / 4 := by positivity
        nlinarith [mul_le_mul hd hd hd0 (le_trans hd0 hd)]
      have hgl := gap_le _ hy0 hy4
      have hgl' : ((cosSum (ql * piHi) 31 : ℚ) : ℝ) - ((cosSum (ql * piHi) 30 : ℚ) : ℝ) ≤ E0 := by
        exact_mod_cast hgl
      have hup := le_cosSum31 (ql * piHi)
      push_cast at hE
      rw [← hcT]
      linarith
    · -- y > piLo: 생길 수 없다
      exfalso
      push Not at hy
      have h1 : (((ql + slackAngle / 180 : ℚ)) : ℝ) * Real.pi ≤ 1 * Real.pi := by linarith
      have h2 : ql + slackAngle / 180 ≤ 1 := by
        have : (((ql + slackAngle / 180 : ℚ)) : ℝ) ≤ 1 := le_of_mul_le_mul_right h1 hpi
        exact_mod_cast this
      have h3 : ql * piHi ≤ (1 - slackAngle / 180) * piHi :=
        mul_le_mul_of_nonneg_right (by linarith) (by unfold piHi; norm_num)
      have h4 : (1 - slackAngle / 180) * piHi < piLo := by unfold slackAngle piHi piLo; norm_num
      linarith
  · by_cases hq : 1 ≤ qh
    · exact Or.inl hq
    right
    push Not at hq
    have hq0 : 0 ≤ qh := by
      have : (0 : ℝ) ≤ (((qh - slackAngle / 180 : ℚ)) : ℝ) := by
        by_contra hc1; push Not at hc1; nlinarith
      have : (0 : ℚ) ≤ qh - slackAngle / 180 := by exact_mod_cast this
      linarith
    refine ⟨hq0, hq.le, ?_⟩
    rw [rel_ge_iff _ _ _ hpos, ← hc]
    have hy0 : (0 : ℚ) ≤ qh * piLo := by unfold piLo; positivity
    have hy4 : qh * piLo ≤ 4 := by
      have : qh * piLo ≤ 1 * piLo := mul_le_mul_of_nonneg_right hq.le (by unfold piLo; norm_num)
      unfold piLo at this ⊢; linarith
    have hqr1 : ((qh : ℚ) : ℝ) ≤ 1 := by exact_mod_cast hq.le
    have hqr0 : (0 : ℝ) ≤ qh := by exact_mod_cast hq0
    have hyr : ((qh * piLo : ℚ) : ℝ) ≤ Real.pi := by
      push_cast
      have : ((qh : ℚ) : ℝ) * piLo ≤ 1 * piLo := mul_le_mul_of_nonneg_right hqr1 piLo_pos.le
      linarith
    have hgap : ((gapG : ℚ) : ℝ) ≤ ((qh * piLo : ℚ) : ℝ) - T := by
      unfold gapG
      push_cast at hTU ⊢
      have h1 : ((qh : ℚ) : ℝ) * (Real.pi - piLo) ≤ (piHi : ℝ) - piLo := by
        have : ((qh : ℚ) : ℝ) * (Real.pi - piLo) ≤ 1 * (Real.pi - piLo) :=
          mul_le_mul_of_nonneg_right hqr1 (by linarith)
        linarith
      have h2 : (slackAngle : ℝ) / 180 * piLo ≤ (slackAngle : ℝ) / 180 * Real.pi := by
        have : (0 : ℝ) ≤ (slackAngle : ℝ) / 180 := by
          have : (0 : ℝ) < slackAngle := by exact_mod_cast hsl
          positivity
        exact mul_le_mul_of_nonneg_left hlo.le this
      nlinarith
    have hcg := cos_gap (a := T) (b := ((qh * piLo : ℚ) : ℝ)) hT0
      (by have : (0 : ℝ) < gapG := by exact_mod_cast hG
          linarith) hyr
    have hsq : ((gapG : ℚ) : ℝ) ^ 2 / 8 ≤ 2 * ((((qh * piLo : ℚ) : ℝ) - T) / Real.pi) ^ 2 := by
      have hG' : (0 : ℝ) < gapG := by exact_mod_cast hG
      have hd : ((gapG : ℚ) : ℝ) / 4 ≤ (((qh * piLo : ℚ) : ℝ) - T) / Real.pi := by
        rw [le_div_iff₀ hpi]
        have : Real.pi ≤ 4 := by unfold piHi at hhi; push_cast at hhi; linarith
        nlinarith
      have hd0 : (0 : ℝ) ≤ (gapG : ℝ) / 4 := by positivity
      nlinarith [mul_le_mul hd hd hd0 (le_trans hd0 hd)]
    have hgl := gap_le _ hy0 hy4
    have hgl' : ((cosSum (qh * piLo) 31 : ℚ) : ℝ) - ((cosSum (qh * piLo) 30 : ℚ) : ℝ) ≤ E0 := by
      exact_mod_cast hgl
    have hlow := cosSum30_le (qh * piLo)
    push_cast at hE
    have hHi : ((cosHi qh : ℚ) : ℝ) ≤ ((cosSum (qh * piLo) 31 : ℚ) : ℝ) := by
      unfold cosHi; dsimp only
      split_ifs with ht
      · exact_mod_cast ht
      · exact le_refl _
    rw [← hcT]
    linarith

/-- `R01-R15`의 `port` 판정의 뜻: 통과하면 세 값이 모두 실수 정의값과 허용 안이고(각은 `tolAngle`),
세 값이 허용 안(각은 `tolAngle − slackAngle`)이면 통과한다. 축이 영벡터인 입력은 판정하지 않는다. -/
theorem portOk_sound (x : In15) (v : PortVals) (ha : x.targetAxis.dot x.targetAxis ≠ 0)
    (hs : x.self.axis.dot x.self.axis ≠ 0) (h : PortOk x v) :
    |(v.axial : ℝ) - axialR x| ≤ tol v.axial ∧ |(v.lateral : ℝ) - lateralR x| ≤ tol v.lateral ∧
      |angleR x - v.angle| ≤ tolAngle := by
  obtain ⟨h1, h2⟩ := h
  rw [axLatOk_iff] at h1
  rcases h1 with h1 | h1
  · exact absurd h1 ha
  exact ⟨h1.1, h1.2, angle_sound _ _ _ (mul_ne_zero hs ha) h2⟩

theorem portOk_complete (x : In15) (v : PortVals)
    (h1 : |(v.axial : ℝ) - axialR x| ≤ tol v.axial) (h2 : |(v.lateral : ℝ) - lateralR x| ≤ tol v.lateral)
    (h3 : |angleR x - v.angle| ≤ ((tolAngle - slackAngle : ℚ) : ℝ)) : PortOk x v := by
  refine ⟨(axLatOk_iff x v).mpr (Or.inr ⟨h1, h2⟩), ?_⟩
  by_cases hn : x.self.axis.dot x.self.axis * x.targetAxis.dot x.targetAxis = 0
  · exact Or.inl hn
  · exact angle_complete _ _ _ hn h3

noncomputable def model15 (x : In15) : Out15 :=
  match x.kind with
  | .port => some { axial := near (axialR x), lateral := near (lateralR x), angle := near (angleR x) }
  | .vessel => none
  | .body => none

theorem near_angle (r : ℝ) : |r - (near r : ℝ)| ≤ ((tolAngle - slackAngle : ℚ) : ℝ) := by
  have h1 := near_spec r
  rw [abs_sub_comm] at h1
  have h3 : (1 : ℝ) / 10 ^ 7 ≤ ((tolAngle - slackAngle : ℚ) : ℝ) := by
    unfold tolAngle slackAngle; norm_num
  linarith

end Relative

open Relative

/-- `R01-R14`: 상대 관측 값 규칙은 어떤 입력에서든 `R01-R14`의 관계를 채운다. -/
theorem «R01-R14» : ∀ i : In14, rel14 i (model14 i) := by
  intro i
  cases i with
  | none => trivial
  | some x =>
    show ValsOk x _
    rw [valsOk_iff]
    exact ⟨near_ok _, near_ok _, Or.inr (near_ok _)⟩

/-- `R01-R15`: 포트 축 기준 값 규칙은 어떤 입력에서든 `R01-R15`의 관계를 채운다. -/
theorem «R01-R15» : ∀ x : In15, rel15 x (model15 x) := by
  intro x
  rcases x with ⟨k, s, tp, ax⟩
  cases k with
  | vessel => trivial
  | body => trivial
  | port =>
    show PortOk _ _
    exact portOk_complete _ _ (near_ok _) (near_ok _) (near_angle _)
