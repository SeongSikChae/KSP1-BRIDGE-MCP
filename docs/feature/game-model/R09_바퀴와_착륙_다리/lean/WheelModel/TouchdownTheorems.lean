module

public import WheelModel.SuspensionTheorems

/-! 접지한 뒤의 움직임과 제동의 정리. -/

@[expose] public section

namespace WheelModel

open OrbitModel AeroModel PropulsionModel Set

/-! ## 뒤쪽 미분으로 본 부등식 -/

/-- 뒤쪽 미분이 0 이하인 함수는 커지지 않는다. -/
theorem le_of_right_deriv_nonpos {f f' : ℝ → ℝ} {a b : ℝ} (hab : a ≤ b)
    (hc : ContinuousOn f (Icc a b)) (hd : ∀ t ∈ Ico a b, HasDerivWithinAt f (f' t) (Ici t) t)
    (h : ∀ t ∈ Ico a b, f' t ≤ 0) : f b ≤ f a :=
  image_le_of_deriv_right_le_deriv_boundary (B := fun _ => f a) (B' := fun _ => 0) hc hd le_rfl
    continuousOn_const (fun t _ => hasDerivWithinAt_const t _ _) h ⟨hab, le_rfl⟩

/-- 음수일 때마다 뒤쪽 미분이 `rate` 배 이상이면, 0 이상에서 시작한 값은 0 아래로 내려가지 않는다. -/
theorem nonneg_of_right_deriv {f f' : ℝ → ℝ} {a b : ℝ} (hab : a ≤ b) (rate : ℝ)
    (hc : ContinuousOn f (Icc a b)) (hd : ∀ t ∈ Ico a b, HasDerivWithinAt f (f' t) (Ici t) t)
    (h : ∀ t ∈ Ico a b, f t < 0 → rate * f t ≤ f' t) (h0 : 0 ≤ f a) : 0 ≤ f b := by
  by_contra hneg
  rw [not_le] at hneg
  set S := {t ∈ Icc a b | 0 ≤ f t} with hS
  have hne : S.Nonempty := ⟨a, ⟨le_rfl, hab⟩, h0⟩
  have hbd : BddAbove S := ⟨b, fun t ht => ht.1.2⟩
  have hclosed : IsClosed S := hc.preimage_isClosed_of_isClosed isClosed_Icc isClosed_Ici
  have hm : sSup S ∈ S := hclosed.csSup_mem hne hbd
  set m := sSup S
  have hmb : m < b := by
    rcases hm.1.2.lt_or_eq with h1 | h1
    · exact h1
    · have := hm.2; rw [h1] at this; linarith
  have hlow : ∀ t ∈ Ioc m b, f t < 0 := by
    intro t ht
    by_contra hn
    exact absurd (le_csSup hbd ⟨⟨hm.1.1.trans ht.1.le, ht.2⟩, not_lt.1 hn⟩) (not_le.2 ht.1)
  have hexp : ∀ t, HasDerivAt (fun u : ℝ => Real.exp (-rate * u)) (Real.exp (-rate * t) * -rate) t := by
    intro t
    simpa using ((hasDerivAt_id t).const_mul (-rate)).exp
  set g := fun u => f u * Real.exp (-rate * u) with hg
  have hcont : ContinuousOn g (Icc m b) :=
    (hc.mono (Icc_subset_Icc_left hm.1.1)).mul (by fun_prop)
  have hstep : ∀ c ∈ Ioc m b, g c ≤ g b := by
    intro c hcm
    have := le_of_right_deriv_nonpos (f := fun u => -g u)
      (f' := fun t => -(f' t * Real.exp (-rate * t) + f t * (Real.exp (-rate * t) * -rate)))
      hcm.2 (hcont.mono (Icc_subset_Icc_left hcm.1.le)).neg
      (fun t ht => ((hd t ⟨(hm.1.1.trans hcm.1.le).trans ht.1, ht.2⟩).mul
        (hexp t).hasDerivWithinAt).neg)
      (by
        intro t ht
        have hpos := Real.exp_pos (-rate * t)
        have := h t ⟨(hm.1.1.trans hcm.1.le).trans ht.1, ht.2⟩ (hlow t ⟨hcm.1.trans_le ht.1, ht.2.le⟩)
        nlinarith)
    linarith
  have hcl : m ∈ closure (Ioc m b) := by
    rw [closure_Ioc hmb.ne]; exact ⟨le_rfl, hmb.le⟩
  have hgm : g m ≤ g b := closure_minimal (s := g '' Ioc m b) (t := Iic (g b))
    (by rintro _ ⟨t, ht, rfl⟩; exact hstep t ht) isClosed_Iic
    (((hcont m ⟨le_rfl, hmb.le⟩).mono Ioc_subset_Icc_self).mem_closure_image hcl)
  have h1 : 0 ≤ g m := mul_nonneg hm.2 (Real.exp_pos _).le
  have h2 : g b < 0 := mul_neg_of_neg_of_pos hneg (Real.exp_pos _)
  linarith

private theorem hasDerivAt_push_sq (y : ℝ) : HasDerivAt (fun u : ℝ => max 0 u ^ 2) (2 * max 0 y) y := by
  rcases lt_trichotomy y 0 with h | h | h
  · rw [max_eq_left h.le, mul_zero]
    refine (hasDerivAt_const y (0 : ℝ)).congr_of_eventuallyEq ?_
    filter_upwards [Iio_mem_nhds h] with u hu
    rw [max_eq_left (le_of_lt hu)]; norm_num
  · subst h
    rw [max_self, mul_zero, hasDerivAt_iff_tendsto_slope_zero]
    refine squeeze_zero_norm (a := fun t : ℝ => |t|) (fun t => ?_) ?_
    · simp only [zero_add, max_self, smul_eq_mul, norm_mul, norm_inv, Real.norm_eq_abs]
      rcases eq_or_ne t 0 with h0 | h0
      · simp [h0]
      · have ht : 0 < |t| := abs_pos.2 h0
        rw [inv_mul_le_iff₀ ht, ← abs_mul_abs_self]
        have h1 : |max 0 t| ≤ |t| := by
          rw [abs_of_nonneg (le_max_left _ _)]; exact max_le (abs_nonneg _) (le_abs_self _)
        have h2 : |max 0 t ^ 2 - 0 ^ 2| = |max 0 t| * |max 0 t| := by
          rw [← abs_mul]; ring_nf
        have h3 := mul_le_mul h1 h1 (abs_nonneg _) (abs_nonneg t)
        rw [h2, abs_abs]; exact h3
    · have : Filter.Tendsto (fun t : ℝ => |t|) (nhds 0) (nhds |0|) := continuous_abs.tendsto 0
      rw [abs_zero] at this
      exact this.mono_left nhdsWithin_le_nhds
  · rw [max_eq_right h.le]
    have : HasDerivAt (fun u : ℝ => u ^ 2) (2 * y) y := by simpa using hasDerivAt_pow 2 y
    refine this.congr_of_eventuallyEq ?_
    filter_upwards [Ioi_mem_nhds h] with u hu
    rw [max_eq_right (le_of_lt hu)]

/-! ## 움직임의 에너지 -/

section Energy

variable {mass gravity duration : ℝ} {strut : ℝ → Strut ℝ} {depth speed : ℝ → ℝ}

/-- `reference`보다 눌린 만큼 `spring`으로 미는 용수철과, `load`로 당기는 무게를 함께 본 에너지. -/
private noncomputable def energy (mass load spring reference : ℝ) (depth speed : ℝ → ℝ) (t : ℝ) : ℝ :=
  mass / 2 * speed t ^ 2 + spring / 2 * max 0 (depth t - reference) ^ 2 - load * depth t

private theorem energy_continuous (h : IsTouchdown mass gravity strut duration depth speed)
    (load spring reference : ℝ) {a b : ℝ} (ha : 0 ≤ a) (hb : b ≤ duration) :
    ContinuousOn (energy mass load spring reference depth speed) (Icc a b) := by
  have hs : Icc a b ⊆ Icc 0 duration := Icc_subset_Icc ha hb
  have h1 := h.depth_continuous.mono hs
  have h2 := h.speed_continuous.mono hs
  unfold energy
  fun_prop

private theorem energy_deriv (h : IsTouchdown mass gravity strut duration depth speed)
    (hm : 0 < mass) (load spring reference : ℝ) {t : ℝ} (ht : t ∈ Ico 0 duration) :
    HasDerivWithinAt (energy mass load spring reference depth speed)
      (speed t * (mass * gravity - (strut t).force (depth t) (speed t) +
        spring * max 0 (depth t - reference) - load)) (Ici t) t := by
  have h1 := h.depth_deriv t ht
  have h2 := h.speed_deriv t ht
  have h3 := (hasDerivAt_push_sq (depth t - reference)).comp_hasDerivWithinAt t
    (h1.sub_const reference)
  have h4 := (((h2.pow 2).const_mul (mass / 2)).add (h3.const_mul (spring / 2))).sub
    (h1.const_mul load)
  refine h4.congr_deriv ?_
  field_simp
  ring

private theorem depth_mono (h : IsTouchdown mass gravity strut duration depth speed) {a b : ℝ}
    (ha : 0 ≤ a) (hab : a ≤ b) (hb : b ≤ duration) (hv : ∀ t ∈ Ico a b, 0 ≤ speed t) :
    depth a ≤ depth b := by
  have := le_of_right_deriv_nonpos (f := fun t => -depth t) hab
    (h.depth_continuous.mono (Icc_subset_Icc ha hb)).neg
    (fun t ht => (h.depth_deriv t ⟨ha.trans ht.1, ht.2.trans_le hb⟩).neg)
    (fun t ht => neg_nonpos.2 (hv t ht))
  linarith

/-! ## 끝까지 눌리지 않는 접지 속력 -/

theorem touchLimit_eq (s : Strut ℝ) (mass gravity : ℝ) : s.touchLimit mass gravity =
    max (s.spring / mass) ((s.damper / mass) ^ 2) *
      (s.travel - s.restingDepth (mass * gravity)) ^ 2 -
      s.spring / mass * s.restingDepth (mass * gravity) ^ 2 := by
  unfold Strut.touchLimit
  simp only []
  rw [greatest_eq]
  ring_nf

/-- 처음 내려앉는 동안 완충 힘이 눌린 길이마다 `push` 이상이면, 접지할 때의 운동 에너지가 이동 거리 끝까지 `push`가 하는
일에서 무게가 하는 일을 뺀 것보다 작은 기체는 이동 거리 끝까지 눌리지 않는다. `work`는 `push`가 한 일이다. -/
theorem touchdown_spares_travel_by_work (h : IsTouchdown mass gravity strut duration depth speed)
    (hm : 0 < mass) {travel : ℝ} (ht : 0 < travel) {push work : ℝ → ℝ} (h0 : work 0 = 0)
    (hwork : ∀ x ∈ Icc 0 travel, HasDerivAt work (push x) x)
    (hpush : ∀ t ∈ Ico 0 duration, depth t ∈ Icc 0 travel →
      push (depth t) ≤ (strut t).force (depth t) (speed t))
    (hdown : ∀ t ∈ Ico 0 duration, 0 ≤ speed t)
    (hv : mass / 2 * speed 0 ^ 2 < work travel - mass * gravity * travel) :
    ∀ t ∈ Icc 0 duration, depth t < travel := by
  intro t htd
  by_contra hfull
  rw [not_lt] at hfull
  obtain ⟨u, hu, hud⟩ := intermediate_value_Icc htd.1
    (h.depth_continuous.mono (Icc_subset_Icc_right htd.2))
    (show travel ∈ Icc (depth 0) (depth t) from ⟨h.depth_start.trans_le ht.le, hfull⟩)
  have hut : u ≤ duration := hu.2.trans htd.2
  have hin : ∀ s ∈ Icc 0 u, depth s ∈ Icc 0 travel := by
    intro s hs
    constructor
    · have := depth_mono h le_rfl hs.1 (hs.2.trans hut)
        fun w hw => hdown w ⟨hw.1, hw.2.trans_le (hs.2.trans hut)⟩
      rwa [h.depth_start] at this
    · have := depth_mono h hs.1 hs.2 hut
        fun w hw => hdown w ⟨hs.1.trans hw.1, hw.2.trans_le hut⟩
      rwa [hud] at this
  have hsub : Icc 0 u ⊆ Icc 0 duration := Icc_subset_Icc_right hut
  have hE := le_of_right_deriv_nonpos
    (f := fun s => mass / 2 * speed s ^ 2 - mass * gravity * depth s + work (depth s)) hu.1
    ((((h.speed_continuous.mono hsub).pow 2).const_smul (mass / 2)).sub
      ((h.depth_continuous.mono hsub).const_smul (mass * gravity)) |>.add
      (fun s hs => (hwork _ (hin s hs)).continuousAt.comp_continuousWithinAt
        ((h.depth_continuous.mono hsub) s hs)))
    (fun s hs => by
      have hs' : s ∈ Ico 0 duration := ⟨hs.1, hs.2.trans_le hut⟩
      exact ((((h.speed_deriv s hs').pow 2).const_mul (mass / 2)).sub
        ((h.depth_deriv s hs').const_mul (mass * gravity))).add
        ((hwork _ (hin s ⟨hs.1, hs.2.le⟩)).comp_hasDerivWithinAt s (h.depth_deriv s hs')))
    (fun s hs => by
      have hs' : s ∈ Ico 0 duration := ⟨hs.1, hs.2.trans_le hut⟩
      have h1 := mul_nonneg (hdown s hs')
        (sub_nonneg.2 (hpush s hs' (hin s ⟨hs.1, hs.2.le⟩)))
      norm_num
      field_simp
      linarith)
  simp only [hud, h.depth_start, h0] at hE
  have h2 : 0 ≤ mass / 2 * speed u ^ 2 := by positivity
  linarith

/-- 처음 내려앉는 동안 용수철과 감쇠가 늘 `weak`의 것 이상이고 덜 눌린 완충이 기체를 당기는 힘이 `weak`의 것 이하이며 `weak`의
정지 눌림이 0 이상이고 이동 거리보다 짧으면, 접지 속력이 `weak`로 구한 한계보다 느린 기체는 이동 거리 끝까지 눌리지 않는다. -/
theorem touchdown_spares_travel (h : IsTouchdown mass gravity strut duration depth speed)
    (hm : 0 < mass) {weak : Strut ℝ} (hk : 0 < weak.spring) (hd : 0 ≤ weak.damper)
    (hs : ∀ t ∈ Ico 0 duration, weak.spring ≤ (strut t).spring ∧ weak.damper ≤ (strut t).damper ∧
      (strut t).spring * (strut t).reference - (strut t).ownWeight ≤
        weak.spring * weak.reference - weak.ownWeight)
    (hdown : ∀ t ∈ Ico 0 duration, 0 ≤ speed t)
    (hrest : 0 ≤ weak.restingDepth (mass * gravity))
    (hspare : weak.restingDepth (mass * gravity) < weak.travel)
    (hv : speed 0 ^ 2 < weak.touchLimit mass gravity) :
    ∀ t ∈ Icc 0 duration, depth t < weak.travel := by
  intro t ht
  by_contra hfull
  rw [not_lt] at hfull
  rw [touchLimit_eq] at hv
  have hKR : weak.spring * weak.restingDepth (mass * gravity) =
      mass * gravity + weak.spring * weak.reference - weak.ownWeight := by
    unfold Strut.restingDepth; field_simp; ring
  set K := weak.spring
  set D := weak.damper
  set R := weak.restingDepth (mass * gravity)
  have hdepth : ∀ u ∈ Icc 0 duration, 0 ≤ depth u := by
    intro u hu
    have := depth_mono h le_rfl hu.1 hu.2 fun w hw => hdown w ⟨hw.1, hw.2.trans_le hu.2⟩
    rwa [h.depth_start] at this
  have hforce : ∀ u ∈ Ico 0 duration, mass * gravity - (strut u).force (depth u) (speed u) ≤
      K * (R - depth u) - D * speed u := by
    intro u hu
    obtain ⟨h1, h2, h3⟩ := hs u hu
    have h4 := mul_le_mul_of_nonneg_right h1 (hdepth u ⟨hu.1, hu.2.le⟩)
    have h5 := mul_le_mul_of_nonneg_right h2 (hdown u hu)
    rw [force_eq]
    linarith
  have hE : ∀ u ∈ Icc 0 duration, mass / 2 * speed u ^ 2 + K / 2 * (depth u - R) ^ 2 ≤
      mass / 2 * speed 0 ^ 2 + K / 2 * R ^ 2 := by
    intro u hu
    have h1 := le_of_right_deriv_nonpos hu.1 (energy_continuous h (K * R) K 0 le_rfl hu.2)
      (fun s hs' => energy_deriv h hm (K * R) K 0 ⟨hs'.1, hs'.2.trans_le hu.2⟩) (fun s hs' => by
        have hs'' : s ∈ Ico 0 duration := ⟨hs'.1, hs'.2.trans_le hu.2⟩
        refine mul_nonpos_of_nonneg_of_nonpos (hdown s hs'') ?_
        rw [sub_zero, max_eq_right (hdepth s ⟨hs''.1, hs''.2.le⟩)]
        have h2 := hforce s hs''
        have h3 := mul_nonneg hd (hdown s hs'')
        linarith)
    unfold energy at h1
    rw [h.depth_start, sub_zero, sub_zero, max_self, max_eq_right (hdepth u hu)] at h1
    linarith
  rcases max_choice (K / mass) ((D / mass) ^ 2) with hmax | hmax
  · rw [hmax] at hv
    have h1 := hE t ht
    have h2 : 0 ≤ mass / 2 * speed t ^ 2 := by positivity
    have h3 : (weak.travel - R) ^ 2 ≤ (depth t - R) ^ 2 :=
      pow_le_pow_left₀ (by linarith) (by linarith) 2
    have h4 : K / 2 * (weak.travel - R) ^ 2 ≤ mass / 2 * speed 0 ^ 2 + K / 2 * R ^ 2 := by
      have := mul_le_mul_of_nonneg_left h3 (by positivity : 0 ≤ K / 2)
      linarith
    have h5 := mul_le_mul_of_nonneg_left h4 (by positivity : 0 ≤ 2 / mass)
    have h6 : 2 / mass * (K / 2 * (weak.travel - R) ^ 2) = K / mass * (weak.travel - R) ^ 2 := by
      field_simp
    have h7 : 2 / mass * (mass / 2 * speed 0 ^ 2 + K / 2 * R ^ 2) =
        speed 0 ^ 2 + K / mass * R ^ 2 := by field_simp
    linarith
  · rw [hmax] at hv
    obtain ⟨s, hs1, hs2⟩ := intermediate_value_Icc ht.1
      (h.depth_continuous.mono (Icc_subset_Icc_right ht.2))
      (show R ∈ Icc (depth 0) (depth t) from ⟨h.depth_start.trans_le hrest, hspare.le.trans hfull⟩)
    have hsT : s ∈ Icc 0 duration := ⟨hs1.1, hs1.2.trans ht.2⟩
    have hmom := le_of_right_deriv_nonpos (f := fun u => mass * speed u + D * depth u) hs1.2
      (((h.speed_continuous.mono (Icc_subset_Icc hs1.1 ht.2)).const_smul mass).add
        ((h.depth_continuous.mono (Icc_subset_Icc hs1.1 ht.2)).const_smul D))
      (fun u hu => ((h.speed_deriv u ⟨hs1.1.trans hu.1, hu.2.trans_le ht.2⟩).const_mul mass).add
        ((h.depth_deriv u ⟨hs1.1.trans hu.1, hu.2.trans_le ht.2⟩).const_mul D))
      (by
        intro u hu
        have hu' : u ∈ Ico 0 duration := ⟨hs1.1.trans hu.1, hu.2.trans_le ht.2⟩
        have h1 := depth_mono h hs1.1 hu.1 hu'.2.le
          (fun w hw => hdown w ⟨hs1.1.trans hw.1, hw.2.trans hu'.2⟩)
        have h2 := hforce u hu'
        have h3 : mass * (gravity - (strut u).force (depth u) (speed u) / mass) =
            mass * gravity - (strut u).force (depth u) (speed u) := by field_simp
        rw [h3]
        have h4 := mul_nonpos_of_nonneg_of_nonpos hk.le (by linarith : R - depth u ≤ 0)
        linarith)
    have hvt : 0 ≤ speed t := by
      rcases ht.2.lt_or_eq with h1 | h1
      · exact hdown t ⟨ht.1, h1⟩
      · rcases ht.1.lt_or_eq with h2 | h2
        · have hcl : t ∈ closure (Ico 0 t) := by rw [closure_Ico h2.ne]; exact ⟨h2.le, le_rfl⟩
          exact closure_minimal (s := speed '' Ico 0 t) (t := Ici 0)
            (by rintro _ ⟨w, hw, rfl⟩; exact hdown w ⟨hw.1, hw.2.trans_eq h1⟩) isClosed_Ici
            (((h.speed_continuous t ht).mono
              (Ico_subset_Icc_self.trans (Icc_subset_Icc_right ht.2))).mem_closure_image hcl)
        · rw [← h2]; exact h.speed_start
    have h1 : D * (weak.travel - R) ≤ mass * speed s := by
      have h2 : D * weak.travel ≤ D * depth t := mul_le_mul_of_nonneg_left hfull hd
      have h3 := mul_nonneg hm.le hvt
      simp only [hs2] at hmom
      linarith
    have h2 := hE s hsT
    rw [hs2, sub_self] at h2
    have h3 := mul_le_mul_of_nonneg_left h2 (by positivity : 0 ≤ 2 / mass)
    have h4 : 2 / mass * (mass / 2 * speed s ^ 2 + K / 2 * 0 ^ 2) = speed s ^ 2 := by field_simp; ring
    have h5 : 2 / mass * (mass / 2 * speed 0 ^ 2 + K / 2 * R ^ 2) =
        speed 0 ^ 2 + K / mass * R ^ 2 := by field_simp
    have h6 : (D / mass) ^ 2 * (weak.travel - R) ^ 2 ≤ speed s ^ 2 := by
      rw [← mul_pow]
      refine pow_le_pow_left₀ (mul_nonneg (div_nonneg hd hm.le) (by linarith)) ?_ 2
      rw [div_mul_eq_mul_div, div_le_iff₀ hm]; linarith
    linarith

/-! ## 지면에서 떨어지지 않는 조건 -/

/-- 가장 깊은 눌림 `deepest`까지 용수철이 모은 일이 다리 강체의 무게를 뺀 무게의 일보다 작으면, 되돌아 올라오는 기체는 지면에서
떨어지지 않는다. -/
theorem touchdown_stays_down (h : IsTouchdown mass gravity strut duration depth speed)
    (hm : 0 < mass) (hv : 0 < speed 0) {spring reference ownWeight deepest : ℝ}
    (hr : 0 ≤ reference)
    (hs : ∀ t ∈ Ico 0 duration, 0 ≤ (strut t).spring ∧ (strut t).spring ≤ spring ∧
      0 ≤ (strut t).damper ∧ reference ≤ (strut t).reference ∧
      0 ≤ (strut t).ownWeight ∧ (strut t).ownWeight ≤ ownWeight)
    (hdeep : ∀ t ∈ Icc 0 duration, depth t ≤ deepest)
    (hwork : spring * max 0 (deepest - reference) ^ 2 / 2 < (mass * gravity - ownWeight) * deepest) :
    ∀ t ∈ Ioc 0 duration, 0 < depth t := by
  intro T hT
  by_contra hTd
  rw [not_lt] at hTd
  have hdur : 0 < duration := hT.1.trans_le hT.2
  have hspring : 0 ≤ spring := by
    obtain ⟨h1, h2, -⟩ := hs 0 ⟨le_rfl, hdur⟩; exact h1.trans h2
  have hdeep0 : 0 ≤ deepest := h.depth_start ▸ hdeep 0 ⟨le_rfl, hdur.le⟩
  set A := mass * gravity - ownWeight with hA
  have hprod : 0 < A * deepest := lt_of_le_of_lt (by positivity) hwork
  have hdeep1 : 0 < deepest := by
    rcases hdeep0.lt_or_eq with h1 | h1
    · exact h1
    · rw [← h1, mul_zero] at hprod; exact absurd hprod (lt_irrefl 0)
  have hA0 : 0 < A := pos_of_mul_pos_left hprod hdeep0
  have hwell : ∀ x, 0 < x → x ≤ deepest → spring / 2 * max 0 (x - reference) ^ 2 < A * x := by
    intro x hx0 hx1
    have hratio : max 0 (x - reference) ≤ x / deepest * max 0 (deepest - reference) := by
      have h1 : 0 ≤ x / deepest := by positivity
      refine max_le (mul_nonneg h1 (le_max_left _ _)) ?_
      refine le_trans ?_ (mul_le_mul_of_nonneg_left (le_max_right 0 (deepest - reference)) h1)
      have h2 : x / deepest * (deepest - reference) = x - x / deepest * reference := by field_simp
      have h3 : x / deepest ≤ 1 := (div_le_one hdeep1).2 hx1
      nlinarith
    have h2 := pow_le_pow_left₀ (le_max_left 0 (x - reference)) hratio 2
    have h3 : 0 < x / deepest := by positivity
    have h4 : x / deepest ≤ 1 := (div_le_one hdeep1).2 hx1
    calc spring / 2 * max 0 (x - reference) ^ 2
        ≤ spring / 2 * (x / deepest * max 0 (deepest - reference)) ^ 2 :=
          mul_le_mul_of_nonneg_left h2 (by positivity)
      _ = (x / deepest) ^ 2 * (spring * max 0 (deepest - reference) ^ 2 / 2) := by ring
      _ < (x / deepest) ^ 2 * (A * deepest) := mul_lt_mul_of_pos_left hwork (by positivity)
      _ = x / deepest * (A * x) := by field_simp
      _ ≤ 1 * (A * x) := mul_le_mul_of_nonneg_right h4 (by positivity)
      _ = A * x := one_mul _
  obtain ⟨e, he0, he⟩ : ∃ e > 0, ∀ t ∈ Ioo 0 e, 0 < depth t := by
    have h1 := (hasDerivWithinAt_iff_tendsto_slope' (s := Ioi 0) (by simp)).1
      ((h.depth_deriv 0 ⟨le_rfl, hdur⟩).mono Ioi_subset_Ici_self)
    have h2 := h1.eventually (lt_mem_nhds hv)
    rw [eventually_nhdsWithin_iff, Metric.eventually_nhds_iff] at h2
    obtain ⟨e, he0, he⟩ := h2
    refine ⟨e, he0, fun t ht => ?_⟩
    have h3 := he (y := t) (by rw [Real.dist_eq, sub_zero, abs_of_pos ht.1]; exact ht.2) ht.1
    rw [slope_def_field, h.depth_start, sub_zero, sub_zero] at h3
    exact (div_pos_iff_of_pos_right ht.1).1 h3
  have heT : e ≤ T := by
    by_contra h1; exact absurd (he T ⟨hT.1, not_le.1 h1⟩) (not_lt.2 hTd)
  have hsubT : Icc (e / 2) T ⊆ Icc 0 duration := Icc_subset_Icc (by linarith) hT.2
  set B := {t ∈ Icc (e / 2) T | depth t ≤ 0} with hB
  have hBne : B.Nonempty := ⟨T, ⟨by linarith, le_rfl⟩, hTd⟩
  have hBbd : BddBelow B := ⟨e / 2, fun t ht => ht.1.1⟩
  have hBm : sInf B ∈ B := ((h.depth_continuous.mono hsubT).preimage_isClosed_of_isClosed
    isClosed_Icc isClosed_Iic).csInf_mem hBne hBbd
  set b := sInf B
  have hb0 : 0 < b := lt_of_lt_of_le (by linarith) hBm.1.1
  have hbd : b ≤ duration := hBm.1.2.trans hT.2
  have hbefore : ∀ t ∈ Ioo 0 b, 0 < depth t := by
    intro t ht
    rcases lt_or_ge t e with h1 | h1
    · exact he t ⟨ht.1, h1⟩
    · by_contra h2
      exact absurd (csInf_le hBbd ⟨⟨by linarith, ht.2.le.trans hBm.1.2⟩, not_lt.1 h2⟩)
        (not_le.2 ht.2)
  obtain ⟨c, hc0, hcb, hcd⟩ : ∃ c, 0 < c ∧ c < b ∧ ∀ t ∈ Ico c b, spring * depth t < A := by
    have h1 : ContinuousWithinAt (fun t => spring * depth t) (Icc 0 duration) b :=
      (h.depth_continuous b ⟨hb0.le, hbd⟩).const_smul spring
    have h2 : spring * depth b < A :=
      lt_of_le_of_lt (mul_nonpos_of_nonneg_of_nonpos hspring hBm.2) hA0
    have h3 := h1.eventually (gt_mem_nhds h2)
    rw [eventually_nhdsWithin_iff, Metric.eventually_nhds_iff] at h3
    obtain ⟨r, hr0, hr⟩ := h3
    refine ⟨max (b / 2) (b - r / 2), lt_max_of_lt_left (by linarith), max_lt (by linarith)
      (by linarith), fun t ht => ?_⟩
    have h4 := (le_max_left _ _).trans ht.1
    have h5 := (le_max_right _ _).trans ht.1
    refine hr (y := t) ?_ ⟨by linarith, ht.2.le.trans hbd⟩
    rw [Real.dist_eq, abs_of_nonpos (by linarith [ht.2])]; linarith
  have hforce : ∀ t ∈ Ico 0 duration, speed t ≤ 0 → (strut t).force (depth t) (speed t) ≤
      ownWeight + spring * max 0 (depth t - reference) := by
    intro t ht hvt
    obtain ⟨h1, h2, h3, h4, h0, h5⟩ := hs t ht
    rw [force_eq]
    have h6 : (strut t).spring * (depth t - (strut t).reference) ≤
        spring * max 0 (depth t - reference) :=
      (mul_le_mul_of_nonneg_left ((by linarith : _ ≤ depth t - reference).trans (le_max_right _ _))
        h1).trans (mul_le_mul_of_nonneg_right h2 (le_max_left _ _))
    have h7 := mul_nonpos_of_nonneg_of_nonpos h3 hvt
    linarith
  have hrise : ∀ t ∈ Ico c b, speed t < 0 := by
    intro t ht
    by_contra h1
    rw [not_lt] at h1
    have ht0 : 0 < t := hc0.trans_le ht.1
    have hstay : ∀ u ∈ Icc t b, 0 ≤ speed u := by
      intro u hu
      refine nonneg_of_right_deriv hu.1 0
        (h.speed_continuous.mono (Icc_subset_Icc ht0.le (hu.2.trans hbd)))
        (fun w hw => h.speed_deriv w ⟨ht0.le.trans hw.1, hw.2.trans_le (hu.2.trans hbd)⟩)
        (fun w hw hneg => ?_) h1
      have hwd : w ∈ Ico 0 duration := ⟨ht0.le.trans hw.1, hw.2.trans_le (hu.2.trans hbd)⟩
      have h2 := hforce w hwd hneg.le
      have hwb : w ∈ Ioo 0 b := ⟨ht0.trans_le hw.1, hw.2.trans_le hu.2⟩
      have h3 := hcd w ⟨ht.1.trans hw.1, hwb.2⟩
      have h4 := hbefore w hwb
      have h5 : spring * max 0 (depth w - reference) ≤ spring * depth w :=
        mul_le_mul_of_nonneg_left (max_le h4.le (by linarith)) hspring
      rw [zero_mul, sub_nonneg, div_le_iff₀ hm]; linarith
    have h2 := depth_mono h ht0.le ht.2.le hbd (fun u hu => hstay u ⟨hu.1, hu.2.le⟩)
    have h3 := hbefore t ⟨ht0, ht.2⟩
    linarith [hBm.2]
  have hcdur : c ≤ duration := hcb.le.trans hbd
  set S := {t ∈ Icc 0 c | 0 ≤ speed t} with hS
  have hSbd : BddAbove S := ⟨c, fun t ht => ht.1.2⟩
  have hSm : sSup S ∈ S := ((h.speed_continuous.mono
    (Icc_subset_Icc_right hcdur)).preimage_isClosed_of_isClosed isClosed_Icc isClosed_Ici).csSup_mem
    ⟨0, ⟨le_rfl, hc0.le⟩, hv.le⟩ hSbd
  set m := sSup S
  have hmc : m < c := by
    rcases hSm.1.2.lt_or_eq with h1 | h1
    · exact h1
    · have := hrise c ⟨le_rfl, hcb⟩; have h2 := hSm.2; rw [h1] at h2; linarith
  have hup : ∀ t ∈ Ioo m b, speed t < 0 := by
    intro t ht
    rcases le_total c t with h1 | h1
    · exact hrise t ⟨h1, ht.2⟩
    · by_contra h2
      exact absurd (le_csSup hSbd ⟨⟨hSm.1.1.trans ht.1.le, h1⟩, not_lt.1 h2⟩) (not_le.2 ht.1)
  have hmb : m < b := hmc.trans hcb
  have hturn : speed m = 0 := by
    refine le_antisymm ?_ hSm.2
    have hcl : m ∈ closure (Ioo m b) := by
      rw [closure_Ioo hmb.ne]; exact ⟨le_rfl, hmb.le⟩
    exact closure_minimal (s := speed '' Ioo m b) (t := Iic 0)
      (by rintro _ ⟨t, ht, rfl⟩; exact (hup t ht).le) isClosed_Iic
      (((h.speed_continuous m ⟨hSm.1.1, hSm.1.2.trans hcdur⟩).mono
        (Ioo_subset_Icc_self.trans (Icc_subset_Icc hSm.1.1 hbd))).mem_closure_image hcl)
  have hm0 : 0 < m := by
    rcases hSm.1.1.lt_or_eq with h1 | h1
    · exact h1
    · rw [← h1] at hturn; exact absurd hturn hv.ne'
  have hloss : energy mass A spring reference depth speed b ≤
      energy mass A spring reference depth speed m := by
    refine le_of_right_deriv_nonpos hmb.le
      (energy_continuous h A spring reference hSm.1.1 hbd)
      (fun t ht => energy_deriv h hm A spring reference
        ⟨hSm.1.1.trans ht.1, ht.2.trans_le hbd⟩) (fun t ht => ?_)
    have hvt : speed t ≤ 0 := by
      rcases ht.1.lt_or_eq with h1 | h1
      · exact (hup t ⟨h1, ht.2⟩).le
      · rw [← h1, hturn]
    refine mul_nonpos_of_nonpos_of_nonneg hvt ?_
    have := hforce t ⟨hSm.1.1.trans ht.1, ht.2.trans_le hbd⟩ hvt
    linarith
  have hstart : energy mass A spring reference depth speed m < 0 := by
    have := hwell (depth m) (hbefore m ⟨hm0, hmb⟩) (hdeep m ⟨hm0.le, hmb.le.trans hbd⟩)
    unfold energy; rw [hturn]; linarith
  have hend : 0 ≤ energy mass A spring reference depth speed b := by
    unfold energy
    have h1 := mul_nonpos_of_nonneg_of_nonpos hA0.le hBm.2
    have h2 : 0 ≤ mass / 2 * speed b ^ 2 := by positivity
    have h3 : 0 ≤ spring / 2 * max 0 (depth b - reference) ^ 2 := by positivity
    linarith
  linarith

/-! ## 되튀지 않는 조건 -/

/-- 세기가 바뀌지 않고 감쇠의 제곱이 4 × 질량 × 용수철 이상이면, 정지 눌림까지 눌린 기체는 그 위로 되돌아오지 않는다. -/
theorem touchdown_does_not_rebound {strut : Strut ℝ}
    (h : IsTouchdown mass gravity (fun _ => strut) duration depth speed) (hm : 0 < mass)
    (hk : 0 < strut.spring) (hd : 0 ≤ strut.damper)
    (hdamp : 4 * mass * strut.spring ≤ strut.damper ^ 2) {rest : ℝ}
    (hrest : strut.IsResting (mass * gravity) rest) :
    ∀ s ∈ Icc 0 duration, ∀ t ∈ Icc s duration, rest ≤ depth s → rest ≤ depth t := by
  intro s hs t ht hds
  set k := strut.spring
  set d := strut.damper
  set L := mass * gravity with hL
  rw [isResting_iff] at hrest
  have hforce : ∀ u, strut.force (depth u) (speed u) =
      L + k * (depth u - rest) + d * speed u := by
    intro u; rw [force_eq]; linarith
  set S := {u ∈ Icc 0 s | rest ≤ depth u} with hS
  have hSbd : BddBelow S := ⟨0, fun u hu => hu.1.1⟩
  have hSm : sInf S ∈ S := ((h.depth_continuous.mono
    (Icc_subset_Icc_right hs.2)).preimage_isClosed_of_isClosed isClosed_Icc isClosed_Ici).csInf_mem
    ⟨s, ⟨hs.1, le_rfl⟩, hds⟩ hSbd
  set a := sInf S
  have hat : a ≤ t := hSm.1.2.trans ht.1
  have hva : 0 ≤ speed a := by
    refine nonneg_of_right_deriv hSm.1.1 0
      (h.speed_continuous.mono (Icc_subset_Icc_right (hat.trans ht.2)))
      (fun u hu => h.speed_deriv u ⟨hu.1, hu.2.trans_le (hat.trans ht.2)⟩)
      (fun u hu hneg => ?_) h.speed_start
    have h1 : depth u < rest := by
      by_contra h2
      exact absurd (csInf_le hSbd ⟨⟨hu.1, hu.2.le.trans hSm.1.2⟩, not_lt.1 h2⟩) (not_le.2 hu.2)
    have h2 : strut.force (depth u) (speed u) ≤ L := by
      rw [hforce]
      have h3 := mul_neg_of_pos_of_neg hk (sub_neg.2 h1)
      have h4 := mul_nonpos_of_nonneg_of_nonpos hd hneg.le
      linarith
    rw [zero_mul, sub_nonneg, div_le_iff₀ hm]; linarith
  set root := √(d ^ 2 - 4 * mass * k) with hroot
  have hrsq : root ^ 2 = d ^ 2 - 4 * mass * k := Real.sq_sqrt (by linarith)
  have hr0 : 0 ≤ root := Real.sqrt_nonneg _
  have hrd : root ≤ d := by
    rw [hroot]; exact (Real.sqrt_le_sqrt (by nlinarith)).trans_eq (Real.sqrt_sq hd)
  set r := (d - root) / (2 * mass) with hr
  have hr1 : 0 ≤ r := div_nonneg (by linarith) (by linarith)
  have hquad : mass * r ^ 2 - d * r + k = 0 := by
    rw [hr]; field_simp; nlinarith
  have hlead : ∀ u ∈ Icc a t, 0 ≤ speed u + r * (depth u - rest) := by
    intro u hu
    have hud : u ≤ duration := hu.2.trans ht.2
    refine nonneg_of_right_deriv (f := fun w => speed w + r * (depth w - rest)) hu.1 r
      ((h.speed_continuous.mono (Icc_subset_Icc hSm.1.1 hud)).add
        (((h.depth_continuous.mono (Icc_subset_Icc hSm.1.1 hud)).sub continuousOn_const).const_smul r))
      (fun w hw => (h.speed_deriv w ⟨hSm.1.1.trans hw.1, hw.2.trans_le hud⟩).add
        (((h.depth_deriv w ⟨hSm.1.1.trans hw.1, hw.2.trans_le hud⟩).sub_const rest).const_mul r))
      (fun w hw hneg => ?_) (add_nonneg hva (mul_nonneg hr1 (sub_nonneg.2 hSm.2)))
    simp only [hforce]
    set y := depth w - rest with hy
    set v := speed w
    have h3 : d * (v + r * y) ≤ 0 := mul_nonpos_of_nonneg_of_nonpos hd hneg.le
    have h4 : (mass * r ^ 2 - d * r + k) * y = 0 := by rw [hquad, zero_mul]
    have h5 : (L + k * y + d * v) / mass ≤ gravity - r ^ 2 * y := by
      rw [div_le_iff₀ hm]; linarith
    linarith
  have := nonneg_of_right_deriv (f := fun w => depth w - rest) hat (-r)
    ((h.depth_continuous.mono (Icc_subset_Icc hSm.1.1 ht.2)).sub continuousOn_const)
    (fun w hw => (h.depth_deriv w ⟨hSm.1.1.trans hw.1, hw.2.trans_le ht.2⟩).sub_const rest)
    (fun w hw _ => by have := hlead w ⟨hw.1, hw.2.le⟩; linarith) (sub_nonneg.2 hSm.2)
  linarith

end Energy

/-! ## 제동 거리 -/

/-- 늦추는 가속도가 `limit`을 넘지 않는 기체가 멈출 때까지 간 거리는 처음 속력의 제곱 / (2 × `limit`) 이상이다. -/
theorem braking_distance {limit duration : ℝ} {distance speed : ℝ → ℝ}
    (h : IsBraking limit duration distance speed) (hT : 0 ≤ duration) (hl : 0 < limit)
    (hstop : speed duration = 0) : speed 0 ^ 2 / (2 * limit) ≤ distance duration := by
  choose! change hc hd using h.speed_deriv
  have := le_of_right_deriv_nonpos (f := fun t => -(speed t ^ 2 + 2 * limit * distance t)) hT
    ((h.speed_continuous.pow 2).add (h.distance_continuous.const_smul (2 * limit))).neg
    (fun t ht => (((hd t ht).pow 2).add ((h.distance_deriv t ht).const_mul (2 * limit))).neg)
    (fun t ht => by
      have h1 := h.speed_nonneg t ⟨ht.1, ht.2.le⟩
      have h2 := hc t ht
      have h3 := mul_nonneg h1 (by linarith : 0 ≤ change t + limit)
      norm_num
      nlinarith)
  rw [hstop, h.distance_start] at this
  rw [div_le_iff₀ (by linarith)]
  linarith

/-- 늘 가속도 `rate`로 늦춘 기체가 멈출 때까지 간 거리는 처음 속력의 제곱 / (2 × `rate`)이다. -/
theorem steady_braking_distance {rate duration : ℝ} {distance speed : ℝ → ℝ}
    (h : IsSteadyBraking rate duration distance speed) (hT : 0 ≤ duration) (hr : 0 < rate)
    (hstop : speed duration = 0) : distance duration = speed 0 ^ 2 / (2 * rate) := by
  refine le_antisymm ?_ (braking_distance h.toIsBraking hT hr hstop)
  have := le_of_right_deriv_nonpos (f := fun t => speed t ^ 2 + 2 * rate * distance t) hT
    ((h.speed_continuous.pow 2).add (h.distance_continuous.const_smul (2 * rate)))
    (fun t ht => ((h.speed_falls t ht).pow 2).add ((h.distance_deriv t ht).const_mul (2 * rate)))
    (fun t ht => by norm_num; linarith)
  rw [hstop, h.distance_start] at this
  rw [le_div_iff₀ (by linarith)]
  linarith

end WheelModel
