import WarpModel.Frame
import WarpModel.Alarm

/-! 배율이 바뀌는 시간과 자동 가속·알람의 정리. -/

namespace WarpModel

section
variable {α : Type} [NatCast α] [Add α] [Mul α] [Div α] [LT α]

/-- 단을 허용 단으로 낮추는 것은 시각이 지난 것과 상관없다. -/
theorem AutoWarp.cap_step (s : AutoWarp α) (f : AutoWarpFrame α) (a : α) :
    (({ s with clock := s.clock.tick a } : AutoWarp α).cap f).step = (s.cap f).step := by
  by_cases h : f.flying = true ∧ ((1 : Nat) : α) < s.clock.rate ∧
      grantedStep f.allowedBefore s.step ≠ s.step
  · have ticked : ({ s with clock := s.clock.tick a } : AutoWarp α).cap f = _ := ite_eq_left h
    have plain : s.cap f = _ := ite_eq_left h
    rw [ticked, plain]; rfl
  · have ticked : ({ s with clock := s.clock.tick a } : AutoWarp α).cap f = _ := ite_eq_right h
    have plain : s.cap f = _ := ite_eq_right h
    rw [ticked, plain]

variable [Sub α]

omit [Add α] [Mul α] [Div α] [Sub α] in
theorem AutoWarp.cap_phase (s : AutoWarp α) (f : AutoWarpFrame α) : (s.cap f).phase = s.phase := by
  unfold AutoWarp.cap; split <;> rfl

omit [Div α] in
theorem RateClock.settle_goal (s : RateClock α) : s.settle.goal = s.goal := by
  unfold RateClock.settle; split <;> rfl

/-- 물리 프레임에서 단을 올리면, 배율을 맞춘 시계에서 즉시가 아니게 바꾸기 시작한다. -/
theorem AutoWarp.driven_raised (s : AutoWarp α) (chosen : Nat) (f : AutoWarpFrame α) :
    let capped := ({ s with clock := s.clock.tick f.advance } : AutoWarp α).cap f
    capped.step < chosen → capped.step < f.allowedAfter chosen →
    s.driven chosen f = ⟨capped.clock.settle.change (railsRate (f.allowedAfter chosen)) false,
      f.allowedAfter chosen, s.phase⟩ := by
  intro capped low high
  have phase : capped.phase = s.phase := AutoWarp.cap_phase _ f
  rw [← phase]; unfold AutoWarp.driven AutoWarp.raise; exact ite_eq_left ⟨low, high⟩

/-- 물리 프레임에서 단을 올리지 않으면 낮추고 배율을 맞춘 그대로다. -/
theorem AutoWarp.driven_kept (s : AutoWarp α) (chosen : Nat) (f : AutoWarpFrame α) :
    let capped := ({ s with clock := s.clock.tick f.advance } : AutoWarp α).cap f
    ¬ (capped.step < chosen ∧ capped.step < f.allowedAfter chosen) →
    s.driven chosen f = ⟨capped.clock.settle, capped.step, s.phase⟩ := by
  intro capped stay
  have phase : capped.phase = s.phase := AutoWarp.cap_phase _ f
  rw [← phase]; unfold AutoWarp.driven AutoWarp.raise; exact ite_eq_right stay

theorem AutoWarp.frame_warping [DecidableEq α] (target : α) (chosen : Nat) (s : AutoWarp α)
    (f : AutoWarpFrame α) (h : s.phase = .warping) :
    s.frame target chosen f = (s.driven chosen f).check target := by
  unfold AutoWarp.frame; rw [h]

end

attribute [local instance] Lean.Grind.Semiring.natCast

section
variable {α : Type} [Lean.Grind.Field α]

/-- 단마다의 배율은 배율 표의 값이다. -/
theorem railsRate_eq (i : Nat) (h : i < 8) :
    railsRate i = ((railsRates.getD i 0 : Nat) : α) := by
  match i, h with
  | 0, _ | 1, _ | 2, _ | 3, _ | 4, _ | 5, _ | 6, _ | 7, _ => rfl

theorem railsRate_zero : railsRate 0 = (1 : α) := by
  simp [railsRate, railsRates]; grind

theorem estimatedChangeTime_self [DecidableEq α] (v : α) : estimatedChangeTime v v = 0 := by
  unfold estimatedChangeTime; grind

end

section
variable {α : Type} [Lean.Grind.Field α] [LT α]

theorem RateClock.frames_concat (s : RateClock α) (advances : List α) (a : α) :
    s.frames (advances ++ [a]) = (s.frames advances).frame a := by
  simp [RateClock.frames]

/-- 이미 목표 배율이면 그대로다. -/
theorem RateClock.frames_rate_of_goal (s : RateClock α) (advances : List α) (h : s.rate = s.goal) :
    (s.frames advances).rate = s.goal ∧ (s.frames advances).goal = s.goal := by
  induction advances generalizing s with
  | nil => exact ⟨h, rfl⟩
  | cons a rest ih =>
    have step : (s.frame a).rate = s.goal ∧ (s.frame a).goal = s.goal := by
      simp [RateClock.frame, RateClock.tick, RateClock.settle, h]
    have := ih (s.frame a) (step.1.trans step.2.symm)
    simpa [RateClock.frames, step.2] using this

open Classical in
theorem lowestShortStep_spec (remaining shortest : α) :
    lowestShortStep remaining shortest ≤ 7 ∧
      (lowestShortStep remaining shortest = 7 ∨
        ¬ shortest < remaining / railsRate (lowestShortStep remaining shortest)) ∧
      ∀ j, j < lowestShortStep remaining shortest → shortest < remaining / railsRate j := by
  cases found : (List.range 8).find? fun i => decide ¬ shortest < remaining / railsRate i with
  | none =>
    have eq : lowestShortStep remaining shortest = 7 := by unfold lowestShortStep; rw [found]; rfl
    rw [eq]
    refine ⟨by omega, .inl rfl, fun j below => ?_⟩
    have := List.find?_eq_none.mp found j (List.mem_range.mpr (by omega))
    simpa using this
  | some i =>
    have eq : lowestShortStep remaining shortest = i := by unfold lowestShortStep; rw [found]; rfl
    rw [eq]
    have here := List.find?_some found
    have low := List.mem_range.mp (List.mem_of_find?_eq_some found)
    refine ⟨by omega, .inr (by simpa using here), fun j below => ?_⟩
    have := (List.find?_range_eq_some.mp found).2.2 j below
    simpa using this

end

section
variable {α : Type} [Lean.Grind.Field α] [LE α] [LT α] [Std.LawfulOrderLT α] [Std.IsLinearOrder α]
  [Lean.Grind.OrderedRing α]

theorem one_lt_railsRate (i : Nat) (h : i ≠ 0) : (1 : α) < railsRate i := by
  match i, h with
  | 1, _ | 2, _ | 3, _ | 4, _ | 5, _ | 6, _ | 7, _ => simp [railsRate, railsRates]; grind
  | n + 8, _ => simp [railsRate, railsRates]; grind

theorem changeProgress_of_unit (p : α) (low : 0 ≤ p) (high : p ≤ 1) : changeProgress p = p := by
  unfold changeProgress; grind

theorem changeProgress_nonneg (p : α) : 0 ≤ changeProgress p := by
  unfold changeProgress; grind

theorem changeProgress_le_one (p : α) : changeProgress p ≤ 1 := by
  unfold changeProgress; grind

theorem estimatedChangeTime_eq [DecidableEq α] (v0 v : α) (h : v0 ≠ v) :
    estimatedChangeTime v0 v = (v0 + v) / 2 := by
  unfold estimatedChangeTime; grind

theorem brakeTime_eq [DecidableEq α] (target rate : α) (h : 1 < rate) :
    brakeTime target rate = target - (rate + 1) / 2 := by
  unfold brakeTime; rw [estimatedChangeTime_eq rate _ (by grind)]; grind

/-! ### 배율의 변화 -/

/-- 배율이 지난 시간에 맞춰져 있다. -/
def RateClock.Settled (s : RateClock α) : Prop :=
  s.rate = s.start + (s.goal - s.start) * changeProgress s.elapsed

theorem RateClock.frame_settled (s : RateClock α) (a : α) (forward : 0 ≤ a)
    (h : s.Settled ∨ s.rate ≠ s.goal) :
    (s.frame a).Settled ∧ (s.frame a).start = s.start ∧ (s.frame a).goal = s.goal ∧
      (s.frame a).elapsed = s.elapsed + a := by
  unfold RateClock.Settled at *
  by_cases reached : s.rate = s.goal
  · have settled := h.resolve_right (fun no => no reached)
    simp only [RateClock.frame, RateClock.tick, RateClock.settle, reached, ite_true]
    refine ⟨?_, trivial, trivial, trivial⟩
    by_cases same : s.start = s.goal
    · grind
    · have full : changeProgress s.elapsed = 1 := by
        have : (s.goal - s.start) * (changeProgress s.elapsed - 1) = 0 := by grind
        grind
      have : changeProgress (s.elapsed + a) = 1 := by
        unfold changeProgress at *; grind
      grind
  · simp [RateClock.frame, RateClock.tick, RateClock.settle, reached]

theorem RateClock.frames_settled (s : RateClock α) (advances : List α)
    (forward : ∀ x ∈ advances, 0 ≤ x) (h : s.Settled) :
    (s.frames advances).Settled ∧ (s.frames advances).start = s.start ∧
      (s.frames advances).goal = s.goal ∧
      (s.frames advances).elapsed = s.elapsed + advances.sum := by
  induction advances generalizing s with
  | nil => refine ⟨h, rfl, rfl, ?_⟩; simp [RateClock.frames]; grind
  | cons a rest ih =>
    have first := s.frame_settled a (forward a (by simp)) (.inl h)
    have := ih (s.frame a) (fun x hx => forward x (by simp [hx])) first.1
    simp only [RateClock.frames, List.foldl_cons, List.sum_cons] at *
    grind

/-- 지난 시간이 0이고 배율이 목표 배율과 다른 시계가 물리 프레임을 하나 이상 지나면, 배율은 변화를 시작한 배율에서
목표 배율까지 늘어난 지난 시간의 합(1초까지)에 비례한 값이다. -/
theorem RateClock.frames_rate (s : RateClock α) (a : α) (advances : List α)
    (forward : ∀ x ∈ a :: advances, 0 ≤ x) (fresh : s.elapsed = 0) (moving : s.rate ≠ s.goal) :
    (s.frames (a :: advances)).rate =
      s.start + (s.goal - s.start) * changeProgress (a :: advances).sum := by
  have first := s.frame_settled a (forward a (by simp)) (.inr moving)
  have rest := (s.frame a).frames_settled advances (fun x hx => forward x (by simp [hx])) first.1
  have settled := rest.1
  unfold RateClock.Settled at settled
  rw [rest.2.1, rest.2.2.1, rest.2.2.2, first.2.1, first.2.2.1, first.2.2.2, fresh] at settled
  simp only [RateClock.frames, List.foldl_cons, List.sum_cons] at *
  grind

/-- 배율이 목표 배율에 이른 시계에서 즉시가 아니게 다른 배율로 바꾸기 시작하고 물리 프레임 `k`번을 지난 시계를 식으로
쓴 것. 지난 시간이 물리 프레임마다 `railsFrameStep`씩 늘고 `k`가 50 이하일 때만 맞는다. -/
def RateClock.along (time start goal : α) (k : Nat) : RateClock α :=
  ⟨time + (start * k + (goal - start) * (k * (k - 1)) / 100) / 50, start + (goal - start) * k / 50,
    start, goal, k / 50⟩

theorem RateClock.along_frame (time start goal : α) (k : Nat) (h : k < 50) (moving : start ≠ goal) :
    (RateClock.along time start goal k).frame railsFrameStep =
      RateClock.along time start goal (k + 1) := by
  have low : (0 : α) ≤ k := Lean.Grind.OrderedRing.natCast_nonneg
  have high : (k : α) + 1 ≤ 50 := by
    have : ((k + 1 : Nat) : α) ≤ ((50 : Nat) : α) :=
      Lean.Grind.OrderedRing.natCast_le_natCast_of_le _ _ (by omega)
    grind
  have progress : changeProgress ((k : α) / 50 + railsFrameStep) = (k + 1) / 50 := by
    rw [changeProgress_of_unit _ (by unfold railsFrameStep; grind) (by unfold railsFrameStep; grind)]
    unfold railsFrameStep; grind
  have unfinished : start + (goal - start) * k / 50 ≠ goal := by
    intro eq
    have : (goal - start) * (50 - k) = 0 := by grind
    grind
  simp only [RateClock.frame, RateClock.tick, RateClock.settle, RateClock.along, unfinished,
    ite_false, progress]
  unfold railsFrameStep
  congr 1 <;> grind

/-- 배율이 목표 배율에 이른 시계에서 즉시가 아니게 다른 배율로 바꾸고 지난 시간이 물리 프레임마다 `railsFrameStep`씩
늘면 물리 프레임 50번에 배율이 다 바뀌고, 그동안 지나는 게임 시간은 처음 배율의 0.51배와 목표 배율의 0.49배를 더한
것이다. -/
theorem RateClock.frames_full (time start goal : α) (moving : start ≠ goal) :
    ∀ k ≤ 50, (⟨time, start, start, goal, ((0 : Nat) : α)⟩ : RateClock α).frames
      (List.replicate k railsFrameStep) = RateClock.along time start goal k := by
  intro k
  induction k with
  | zero =>
    intro _
    simp only [RateClock.frames, List.replicate_zero, List.foldl_nil, RateClock.along]
    congr 1 <;> grind
  | succ k ih =>
    intro h
    rw [List.replicate_succ', RateClock.frames_concat, ih (by omega),
      RateClock.along_frame _ _ _ k (by omega) moving]

/-! ### 자동 가속 -/

/-- 요청하고 배율이 아직 1인 자동 가속 가운데 아래 조건을 모두 채우는 것. -/
def AutoWarp.Fresh (s : AutoWarp α) : Prop :=
  s.phase = .warping ∧ s.clock.rate = 1 ∧ s.clock.start = 1 ∧ s.clock.goal = railsRate s.step ∧
    s.clock.elapsed = 0

/-- 배율이 1을 넘은 자동 가속 가운데 아래 조건을 모두 채우는 것. -/
def AutoWarp.Fast (s : AutoWarp α) : Prop :=
  s.phase = .warping ∧ s.step ≠ 0 ∧ 1 < s.clock.rate ∧ 1 ≤ s.clock.start ∧ 1 < s.clock.goal ∧
    0 ≤ s.clock.elapsed ∧ (1 < s.clock.start ∨ 0 < s.clock.elapsed)

/-- 시작 배율이 1 이상이고 목표 배율이 1을 넘으며, 시작 배율이 1을 넘거나 지난 시간이 0보다 크면, 맞춘 배율은 1을
넘는다. -/
theorem RateClock.settle_fast (s : RateClock α) (start : 1 ≤ s.start) (goal : 1 < s.goal)
    (moved : 1 < s.start ∨ 0 < s.elapsed) : 1 < s.settle.rate := by
  unfold RateClock.settle
  split
  · grind
  · have low := changeProgress_nonneg s.elapsed
    have high := changeProgress_le_one s.elapsed
    have positive : 0 < s.elapsed → 0 < changeProgress s.elapsed := by
      unfold changeProgress; grind
    have a := Lean.Grind.OrderedRing.mul_nonneg (show 0 ≤ s.start - 1 by grind)
      (show 0 ≤ 1 - changeProgress s.elapsed by grind)
    have b := Lean.Grind.OrderedRing.mul_nonneg (show 0 ≤ s.goal - 1 by grind) low
    have rewritten : s.start + (s.goal - s.start) * changeProgress s.elapsed =
        1 + (s.start - 1) * (1 - changeProgress s.elapsed) +
          (s.goal - 1) * changeProgress s.elapsed := by grind
    show 1 < s.start + (s.goal - s.start) * changeProgress s.elapsed
    rw [rewritten]
    by_cases done : 0 < changeProgress s.elapsed
    · have := Lean.Grind.OrderedRing.mul_pos (show 0 < s.goal - 1 by grind) done
      grind
    · have zero : changeProgress s.elapsed = 0 := by grind
      rw [zero]; grind

theorem AutoWarp.raise_fast (s : AutoWarp α) (chosen : Nat) (f : AutoWarpFrame α) (h : s.Fast) :
    (s.raise chosen f).Fast ∧ (s.raise chosen f).clock.time = s.clock.time := by
  unfold AutoWarp.raise
  split
  · next up =>
    have goal := one_lt_railsRate (α := α) (f.allowedAfter chosen) (by omega)
    obtain ⟨phase, -, rate, -, old, -, -⟩ := h
    refine ⟨⟨phase, by simp [AutoWarp.setStep]; omega, ?_, ?_, ?_, ?_, ?_⟩, rfl⟩ <;>
      simp [AutoWarp.setStep, RateClock.change] <;> grind
  · exact ⟨h, rfl⟩

theorem AutoWarp.settle_fast (s : AutoWarp α) (phase : s.phase = .warping) (step : s.step ≠ 0)
    (start : 1 ≤ s.clock.start) (goal : 1 < s.clock.goal) (elapsed : 0 ≤ s.clock.elapsed)
    (moved : 1 < s.clock.start ∨ 0 < s.clock.elapsed) :
    ({ s with clock := s.clock.settle } : AutoWarp α).Fast ∧ s.clock.settle.time = s.clock.time := by
  have rate := s.clock.settle_fast start goal moved
  have same : s.clock.settle.start = s.clock.start ∧ s.clock.settle.goal = s.clock.goal ∧
      s.clock.settle.elapsed = s.clock.elapsed ∧ s.clock.settle.time = s.clock.time := by
    unfold RateClock.settle; split <;> exact ⟨rfl, rfl, rfl, rfl⟩
  obtain ⟨a, b, c, d⟩ := same
  exact ⟨⟨phase, step, rate, by simpa only [a], by simpa only [b], by simpa only [c],
    by simpa only [a, c]⟩, d⟩

theorem AutoWarp.driven_fast (s : AutoWarp α) (chosen : Nat) (f : AutoWarpFrame α)
    (phase : s.phase = .warping) (step : s.step ≠ 0) (start : 1 ≤ s.clock.start)
    (goal : 1 < s.clock.goal) (elapsed : 0 ≤ s.clock.elapsed) (forward : 0 < f.advance)
    (kept : (s.cap f).step ≠ 0) :
    (s.driven chosen f).Fast ∧
      (s.driven chosen f).clock.time = s.clock.time + s.clock.rate / 50 := by
  have ticked : (s.clock.tick f.advance).time = s.clock.time + s.clock.rate / 50 := by
    simp only [RateClock.tick, railsFrameStep]; grind
  suffices settled : ∀ c, c = { s with clock := s.clock.tick f.advance }.cap f →
      ({ c with clock := c.clock.settle } : AutoWarp α).Fast ∧
        c.clock.settle.time = s.clock.time + s.clock.rate / 50 by
    have := AutoWarp.raise_fast _ chosen f (settled _ rfl).1
    exact ⟨this.1, this.2.trans (settled _ rfl).2⟩
  intro c hc
  by_cases lowered : f.flying = true ∧ ((1 : Nat) : α) < s.clock.rate ∧
      grantedStep f.allowedBefore s.step ≠ s.step
  · have eq : c = ({ s with clock := s.clock.tick f.advance } : AutoWarp α).setStep
        (grantedStep f.allowedBefore s.step) f.lowersAtOnce := by
      rw [hc]; unfold AutoWarp.cap; exact ite_eq_left lowered
    have next : grantedStep f.allowedBefore s.step ≠ 0 := by
      unfold AutoWarp.cap at kept; rw [ite_eq_left lowered] at kept; exact kept
    subst eq
    have := AutoWarp.settle_fast (({ s with clock := s.clock.tick f.advance } : AutoWarp α).setStep
      (grantedStep f.allowedBefore s.step) f.lowersAtOnce) phase next (Std.le_of_lt goal)
      (one_lt_railsRate _ next)
      (by simp only [AutoWarp.setStep, RateClock.change]; grind) (.inl goal)
    exact ⟨this.1, this.2.trans ticked⟩
  · have eq : c = { s with clock := s.clock.tick f.advance } := by
      rw [hc]; unfold AutoWarp.cap; exact ite_eq_right lowered
    subst eq
    have := AutoWarp.settle_fast { s with clock := s.clock.tick f.advance } phase step start goal
      (by simp only [RateClock.tick]; grind) (.inr (by simp only [RateClock.tick]; grind))
    exact ⟨this.1, this.2.trans ticked⟩

/-- 단이 0이고 배율과 목표 배율이 1이면 물리 프레임 하나를 지나도 배율이 그대로다. -/
theorem AutoWarp.driven_fresh (s : AutoWarp α) (chosen : Nat) (f : AutoWarpFrame α) (h : s.Fresh)
    (step : s.step = 0) : s.driven chosen f =
      ({ s with clock := s.clock.tick f.advance } : AutoWarp α).raise chosen f := by
  obtain ⟨-, rate, -, goal, -⟩ := h
  rw [step, railsRate_zero] at goal
  have capped : ({ s with clock := s.clock.tick f.advance } : AutoWarp α).cap f =
      { s with clock := s.clock.tick f.advance } := by
    unfold AutoWarp.cap
    refine ite_eq_right (fun no => ?_)
    have : ((1 : Nat) : α) < s.clock.rate := no.2.1
    grind
  have settled : (s.clock.tick f.advance).settle = s.clock.tick f.advance := by
    unfold RateClock.settle
    exact ite_eq_left (show s.clock.rate = s.clock.goal by rw [rate, goal])
  simp only [AutoWarp.driven, capped, settled]

section
variable [DecidableEq α]

/-- 지난 시간이 물리 프레임마다 `railsFrameStep`씩 늘면 1배가 되기까지 물리 프레임이 `m`번 남는 자동 가속 가운데 아래
조건을 모두 채우는 것. -/
def AutoWarp.Slowing (target : α) (m : Nat) (s : AutoWarp α) : Prop :=
  ∃ r : α, 0 < r ∧ s.phase = .braking ∧ s.step = 0 ∧ s.clock.start = 1 + r ∧ s.clock.goal = 1 ∧
    s.clock.rate = 1 + r * m / 50 ∧ s.clock.elapsed = 1 - (m : α) / 50 ∧
    s.clock.time = target - 1 / 100 - (m : α) / 50 - r * (m * (m + 1)) / 5000

omit [DecidableEq α] in
theorem AutoWarp.slowing_time_le (target : α) (m : Nat) (s : AutoWarp α) (h : s.Slowing target m) :
    s.clock.time ≤ target := by
  obtain ⟨r, pos, -, -, -, -, -, -, time⟩ := h
  have low : (0 : α) ≤ m := Lean.Grind.OrderedRing.natCast_nonneg
  have := Lean.Grind.OrderedRing.mul_nonneg (Std.le_of_lt pos)
    (Lean.Grind.OrderedRing.mul_nonneg low (show (0 : α) ≤ m + 1 by grind))
  grind

theorem AutoWarp.slowing_frame (target : α) (chosen m : Nat) (s : AutoWarp α) (f : AutoWarpFrame α)
    (small : m < 50) (h : s.Slowing target (m + 1)) (exact : f.advance = railsFrameStep) :
    (m ≠ 0 ∧ (s.frame target chosen f).Slowing target m) ∨
    (m = 0 ∧ (s.frame target chosen f).phase = .finished ∧
      (s.frame target chosen f).clock.rate = 1 ∧
      (s.frame target chosen f).clock.time = target - 1 / 100) := by
  obtain ⟨r, pos, phase, step, start, goal, rate, elapsed, time⟩ := h
  have low : (0 : α) ≤ m := Lean.Grind.OrderedRing.natCast_nonneg
  have high : (m : α) + 1 ≤ 50 := by
    have : ((m + 1 : Nat) : α) ≤ ((50 : Nat) : α) :=
      Lean.Grind.OrderedRing.natCast_le_natCast_of_le _ _ (by omega)
    grind
  have cast : ((m + 1 : Nat) : α) = m + 1 := by grind
  rw [cast] at rate elapsed time
  have progress : changeProgress (s.clock.elapsed + f.advance) = 1 - (m : α) / 50 := by
    rw [exact, elapsed]
    rw [changeProgress_of_unit _ (by unfold railsFrameStep; grind) (by unfold railsFrameStep; grind)]
    unfold railsFrameStep; grind
  have unfinished : ¬ s.clock.rate = s.clock.goal := by
    have := Lean.Grind.OrderedRing.mul_pos pos (show (0 : α) < m + 1 by grind)
    grind
  have clock : s.clock.frame f.advance = ⟨target - 1 / 100 - (m : α) / 50 - r * (m * (m + 1)) / 5000,
      1 + r * m / 50, 1 + r, 1, 1 - (m : α) / 50⟩ := by
    simp only [RateClock.frame, RateClock.tick, RateClock.settle, unfinished, ite_false, progress]
    rw [exact, start, goal, rate, elapsed, time]
    unfold railsFrameStep
    congr 1 <;> grind
  simp only [AutoWarp.frame, phase, clock]
  by_cases last : m = 0
  · right; subst last; refine ⟨rfl, ?_, ?_, ?_⟩ <;> grind
  · left
    have : (0 : α) < m := by
      have : ((0 : Nat) : α) < (m : α) :=
        Lean.Grind.OrderedRing.natCast_lt_natCast_of_lt _ _ (by omega)
      grind
    have := Lean.Grind.OrderedRing.mul_pos pos this
    refine ⟨last, r, pos, ?_, step, rfl, rfl, rfl, rfl, rfl⟩
    rw [ite_eq_right (by grind)]

/-- 단을 올리거나 목표 시각을 기다리는 물리 프레임이 단이 0이 아니고 배율이 1을 넘은 채 끝나면, 아직 목표 시각을 넘지
않았거나 내리기 시작한다. -/
theorem AutoWarp.check_fast (target : α) (s : AutoWarp α) (h : s.Fast) :
    ((s.check target).Fast ∧ (s.check target).clock.time <
        brakeTime target (s.check target).clock.rate) ∨
      (s.check target).Slowing target 50 := by
  obtain ⟨phase, step, rate, rest⟩ := h
  unfold AutoWarp.check
  rw [ite_eq_right step]
  by_cases early : s.clock.time < brakeTime target s.clock.rate
  · rw [ite_eq_left early]; exact .inl ⟨⟨phase, step, rate, rest⟩, early⟩
  · rw [ite_eq_right early]
    refine .inr ⟨s.clock.rate - 1, by grind, ?_, rfl, ?_, ?_, ?_, ?_, ?_⟩
    · exact ite_eq_right (by grind)
    all_goals simp only [RateClock.brake]
    · grind
    · grind
    · grind
    · grind
    · rw [brakeTime_eq _ _ rate]; unfold railsFrameStep; grind

/-- 마쳤거나, 아래에 든 모양으로 목표 시각을 넘기 전인 자동 가속. 마친 자동 가속의 시각은 보지 않는다. -/
def AutoWarp.OnTime (target : α) (s : AutoWarp α) : Prop :=
  (s.Fresh ∧ s.step = 0 ∧ s.clock.time + 8 ≤ target) ∨
  (s.Fresh ∧ s.step ≠ 0 ∧ s.clock.time + 7 ≤ target) ∨
  (s.Fast ∧ s.clock.time < brakeTime target s.clock.rate) ∨
  (∃ m, m < 50 ∧ s.Slowing target (m + 1)) ∨ s.phase = .finished

theorem AutoWarp.onTime_time_le (target : α) (s : AutoWarp α) (h : s.OnTime target)
    (running : s.phase ≠ .finished) : s.clock.time ≤ target := by
  rcases h with ⟨-, -, h⟩ | ⟨-, -, h⟩ | ⟨fast, h⟩ | ⟨m, -, h⟩ | h
  · grind
  · grind
  · rw [brakeTime_eq _ _ fast.2.2.1] at h; have := fast.2.2.1; grind
  · exact s.slowing_time_le target _ h
  · exact absurd h running

/-- `OnTime`인 자동 가속은, 지난 시간이 늘고(내리는 동안에는 `railsFrameStep`만큼) 도중에 단 0으로 떨어지지 않으며
단이 0이 되어 끝나지 않는 물리 프레임 하나를 지나도 `OnTime`이다. 그 프레임에 마치면 1배이고 목표보다 0.01초
앞이다. -/
theorem AutoWarp.onTime_frame (target : α) (chosen : Nat) (s : AutoWarp α) (f : AutoWarpFrame α)
    (h : s.OnTime target)
    (warping : s.phase = .warping → 0 < f.advance ∧ (s.step ≠ 0 → (s.cap f).step ≠ 0))
    (braking : s.phase = .braking → f.advance = railsFrameStep)
    (going : (s.frame target chosen f).phase ≠ .stopped) :
    (s.frame target chosen f).OnTime target ∧
      (s.phase ≠ .finished → (s.frame target chosen f).phase = .finished →
        (s.frame target chosen f).clock.rate = 1 ∧
        (s.frame target chosen f).clock.time = target - 1 / 100) := by
  have fast : s.phase = .warping → (s.driven chosen f).Fast →
      (s.frame target chosen f).OnTime target ∧
      (s.phase ≠ .finished → (s.frame target chosen f).phase = .finished →
        (s.frame target chosen f).clock.rate = 1 ∧
        (s.frame target chosen f).clock.time = target - 1 / 100) := by
    intro phase driven
    rw [s.frame_warping target chosen f phase]
    rcases (s.driven chosen f).check_fast target driven with done | done
    · exact ⟨.inr (.inr (.inl done)), fun _ no => by have := done.1.1; rw [this] at no; cases no⟩
    · refine ⟨.inr (.inr (.inr (.inl ⟨49, by omega, done⟩))), fun _ no => ?_⟩
      obtain ⟨_, _, phase, _⟩ := done; rw [phase] at no; cases no
  rcases h with ⟨fresh, step, early⟩ | ⟨fresh, step, early⟩ | ⟨run, early⟩ | ⟨m, small, slow⟩ | done
  · obtain ⟨phase, rate, start, goal, elapsed⟩ := fresh
    rw [step, railsRate_zero] at goal
    have driven := s.driven_fresh chosen f
      ⟨phase, rate, start, by rw [step, railsRate_zero, goal], elapsed⟩ step
    have ticked : (s.clock.tick f.advance).time = s.clock.time + 1 / 50 := by
      simp only [RateClock.tick, railsFrameStep, rate]; grind
    rw [s.frame_warping target chosen f phase, driven] at going ⊢
    by_cases up : s.step < chosen ∧ s.step < f.allowedAfter chosen
    · have raised : ({ s with clock := s.clock.tick f.advance } : AutoWarp α).raise chosen f =
          ({ s with clock := s.clock.tick f.advance } : AutoWarp α).setStep
            (f.allowedAfter chosen) false := by
        unfold AutoWarp.raise; exact ite_eq_left up
      rw [raised]
      have waiting : (({ s with clock := s.clock.tick f.advance } : AutoWarp α).setStep
          (f.allowedAfter chosen) false).check target =
          ({ s with clock := s.clock.tick f.advance } : AutoWarp α).setStep
            (f.allowedAfter chosen) false := by
        unfold AutoWarp.check
        refine (ite_eq_right (show f.allowedAfter chosen ≠ 0 by omega)).trans (ite_eq_left ?_)
        show (s.clock.tick f.advance).time < brakeTime target s.clock.rate
        have : brakeTime target (1 : α) = target := by
          have := estimatedChangeTime_self (1 : α)
          unfold brakeTime; grind
        rw [ticked, rate, this]; grind
      rw [waiting]
      refine ⟨.inr (.inl ⟨⟨phase, rate, goal, rfl, ?_⟩, ?_, ?_⟩), fun _ no => ?_⟩
      · show ((0 : Nat) : α) = 0; grind
      · show f.allowedAfter chosen ≠ 0; omega
      · show (s.clock.tick f.advance).time + 7 ≤ target; rw [ticked]; grind
      · have : s.phase = .finished := no
        rw [phase] at this; cases this
    · have same : ({ s with clock := s.clock.tick f.advance } : AutoWarp α).raise chosen f =
          { s with clock := s.clock.tick f.advance } := by
        unfold AutoWarp.raise; exact ite_eq_right up
      rw [same] at going
      exact absurd (by unfold AutoWarp.check; rw [ite_eq_left step]) going
  · obtain ⟨phase, -, start, goal, elapsed⟩ := fresh
    have cond := warping phase
    exact fast phase (s.driven_fast chosen f phase step (by grind)
      (by rw [goal]; exact one_lt_railsRate _ step) (by grind) cond.1 (cond.2 step)).1
  · have cond := warping run.1
    exact fast run.1 (s.driven_fast chosen f run.1 run.2.1 run.2.2.2.1 run.2.2.2.2.1
      run.2.2.2.2.2.1 cond.1 (cond.2 run.2.1)).1
  · have exact' := braking (by obtain ⟨_, _, phase, _⟩ := slow; exact phase)
    rcases s.slowing_frame target chosen m f small slow exact' with ⟨more, next⟩ | ⟨-, next⟩
    · refine ⟨.inr (.inr (.inr (.inl ⟨m - 1, by omega, ?_⟩))), fun _ no => ?_⟩
      · rwa [Nat.sub_add_cancel (by omega)]
      · obtain ⟨_, _, phase, _⟩ := next; rw [phase] at no; cases no
    · exact ⟨.inr (.inr (.inr (.inr next.1))), fun _ _ => next.2⟩
  · refine ⟨.inr (.inr (.inr (.inr ?_))), fun no => absurd done no⟩
    unfold AutoWarp.frame; rw [done]
    simp only [AutoWarp.cap, AutoWarp.setStep]; split <;> rfl

theorem AutoWarp.onTime_frames (target : α) (chosen : Nat) (frames : List (AutoWarpFrame α))
    (f : AutoWarpFrame α) (s : AutoWarp α) (h : s.OnTime target)
    (calm : s.Undisturbed target chosen (frames ++ [f])) :
    (s.frames target chosen frames).OnTime target ∧
      (s.frames target chosen frames).Undisturbed target chosen [f] := by
  induction frames generalizing s with
  | nil => exact ⟨h, calm⟩
  | cons first rest ih =>
    obtain ⟨warping, braking, going, later⟩ := calm
    have one : s.phase = .warping → 0 < first.advance ∧ (s.step ≠ 0 → (s.cap first).step ≠ 0) := by
      intro phase; have := warping phase; exact ⟨by grind, this.2⟩
    exact ih _ (s.onTime_frame target chosen first h one braking going).1 later

/-- 첫째 기준이 8초 이상이고 1배에서 요청한 자동 가속은, 단이 0이어서 끝나지 않고 도중에 단 0으로 떨어지지도 않으며
지난 시간이 물리 프레임마다 늘되 1배로 내리는 동안에는 `railsFrameStep`씩 늘면, 마칠 때까지 목표 시각을 넘지 않고,
마치는 때에는 1배이며 목표보다 0.01초 앞이다. -/
theorem AutoWarp.never_late (target enough shortest : α) (clock : RateClock α)
    (allowed : Nat → Nat) (frames : List (AutoWarpFrame α)) (f : AutoWarpFrame α)
    (long : 8 ≤ enough) (rate : clock.rate = 1) (goal : clock.goal = 1)
    (calm : (AutoWarp.request clock 0 (autoWarpStep (target - clock.time) enough shortest)
      allowed).Undisturbed target (autoWarpStep (target - clock.time) enough shortest)
      (frames ++ [f])) :
    let chosen := autoWarpStep (target - clock.time) enough shortest
    let s := (AutoWarp.request clock 0 chosen allowed).frames target chosen frames
    s.phase ≠ .finished → s.clock.time ≤ target ∧
      ((s.frame target chosen f).phase = .finished →
        (s.frame target chosen f).clock.rate = 1 ∧
        (s.frame target chosen f).clock.time = target - 1 / 100) := by
  intro chosen s running
  have start : (AutoWarp.request clock 0 chosen allowed).OnTime target := by
    by_cases far : target - clock.time < enough
    · exfalso
      have zero : autoWarpStep (target - clock.time) enough shortest = 0 := by
        unfold autoWarpStep; exact ite_eq_left far
      rw [zero] at calm
      have fresh : (AutoWarp.request clock 0 0 allowed).Fresh :=
        ⟨rfl, rate, goal, rfl, by show ((0 : Nat) : α) = 0; grind⟩
      have ends : ∀ g, ((AutoWarp.request clock 0 0 allowed).frame target 0 g).phase = .stopped := by
        intro g
        rw [AutoWarp.frame_warping _ _ _ _ rfl, AutoWarp.driven_fresh _ _ _ fresh rfl]
        rfl
      cases frames with
      | nil => exact calm.2.2.1 (ends f)
      | cons g rest => exact calm.2.2.1 (ends g)
    · have fresh : (AutoWarp.request clock 0 chosen allowed).Fresh :=
        ⟨rfl, rate, goal, rfl, by show ((0 : Nat) : α) = 0; grind⟩
      by_cases step : (AutoWarp.request clock 0 chosen allowed).step = 0
      · exact .inl ⟨fresh, step, by show clock.time + 8 ≤ target; grind⟩
      · exact .inr (.inl ⟨fresh, step, by show clock.time + 7 ≤ target; grind⟩)
  have := AutoWarp.onTime_frames target chosen frames f _ start calm
  obtain ⟨onTime, warping, braking, going, -⟩ := this
  refine ⟨s.onTime_time_le target onTime running, fun done => ?_⟩
  exact (s.onTime_frame target chosen f onTime
    (fun phase => ⟨by have := (warping phase).1; grind, (warping phase).2⟩) braking going).2
    running done

/-! ### 지난 시간을 재는 오차 -/

private theorem exists_least (p : Nat → Prop) (n : Nat) (h : p n) :
    ∃ m ≤ n, p m ∧ ∀ k < m, ¬ p k := by
  induction n using Nat.strongRecOn with
  | ind n ih =>
    by_cases below : ∃ k < n, p k
    · obtain ⟨k, less, holds⟩ := below
      obtain ⟨m, le, rest⟩ := ih k less holds
      exact ⟨m, by omega, rest⟩
    · exact ⟨n, by omega, h, fun k less holds => below ⟨k, less, holds⟩⟩

/-- 1배로 내리는 동안 물리 프레임 `k`번을 지난 뒤의 배율. -/
theorem RateClock.brake_rate (s : RateClock α) (target : α) (advances : List α) (k : Nat)
    (rate : 1 < s.rate) (forward : ∀ x ∈ advances, 0 ≤ x) (some : k ≠ 0)
    (within : k ≤ advances.length) :
    ((s.brake target).frames (advances.take k)).rate =
      s.rate + (1 - s.rate) * changeProgress (advances.take k).sum := by
  cases advances with
  | nil => simp at within; exact absurd within some
  | cons a rest =>
    obtain ⟨j, rfl⟩ : ∃ j, k = j + 1 := ⟨k - 1, by omega⟩
    rw [List.take_succ_cons]
    have := (s.brake target).frames_rate a (rest.take j)
      (fun x hx => forward x (by
        rcases List.mem_cons.mp hx with rfl | mem
        · exact List.mem_cons_self
        · exact List.mem_cons_of_mem _ (List.mem_of_mem_take mem)))
      (show ((0 : Nat) : α) = 0 by grind) (show s.rate ≠ ((1 : Nat) : α) by grind)
    rw [this]
    show s.rate + (((1 : Nat) : α) - s.rate) * _ = _
    grind

/-- 1 이상인 배율에서 1배로 내리기 시작해 배율이 처음 1이 되는 때까지 다시 바꾸지 않고, 잰 시간이 줄지 않으며
실제보다 많아야 `ε`초(0 이상 0.02 이하) 모자라면 물리 프레임 51번 안에 끝나고 목표 시각을 넘는 양에 상한이 있다. -/
theorem RateClock.brake_late (s : RateClock α) (target ε : α) (advances : List α)
    (rate : 1 ≤ s.rate) (low : 0 ≤ ε) (high : ε ≤ 1 / 50) (enough : 51 ≤ advances.length)
    (forward : ∀ x ∈ advances, 0 ≤ x)
    (measured : ∀ k ≤ advances.length, (k : α) / 50 - ε ≤ (advances.take k).sum) :
    ∃ n ≤ 51, ((s.brake target).frames (advances.take n)).rate = 1 ∧
      (∀ k < n, ((s.brake target).frames (advances.take k)).rate ≠ 1) ∧
      ((s.brake target).frames (advances.take n)).time ≤
        target + 1 / 100 + 51 / 50 * (s.rate - 1) * ε := by
  by_cases one : s.rate = 1
  · refine ⟨0, by omega, one, fun k less => absurd less (by omega), ?_⟩
    show brakeTime target s.rate - railsFrameStep * s.rate / ((2 : Nat) : α) ≤ _
    have := estimatedChangeTime_self (1 : α)
    unfold brakeTime railsFrameStep; rw [one]; grind
  have fast : 1 < s.rate := by grind
  have finishes : ((s.brake target).frames (advances.take 51)).rate = 1 := by
    rw [s.brake_rate target advances 51 fast forward (by omega) enough]
    have := measured 51 enough
    have full : changeProgress (advances.take 51).sum = 1 := by unfold changeProgress; grind
    rw [full]; grind
  obtain ⟨n, le, done, before⟩ :=
    exists_least (fun k => ((s.brake target).frames (advances.take k)).rate = 1) 51 finishes
  refine ⟨n, le, done, before, ?_⟩
  have slow := Lean.Grind.OrderedRing.mul_nonneg (show 0 ≤ s.rate - 1 by grind) low
  have travelled : ∀ k ≤ n, ((s.brake target).frames (advances.take k)).time ≤
      target - (s.rate + 1) / 2 - s.rate / 100 +
        (k * s.rate - (s.rate - 1) * (k * (k - 1)) / 100) / 50 + (s.rate - 1) * ε * k / 50 := by
    intro k
    induction k with
    | zero =>
      intro _
      show brakeTime target s.rate - railsFrameStep * s.rate / ((2 : Nat) : α) ≤ _
      rw [brakeTime_eq _ _ fast]; unfold railsFrameStep; grind
    | succ k ih =>
      intro within
      have ih := ih (by omega)
      have running := before k (by omega)
      have rateLe : ((s.brake target).frames (advances.take k)).rate ≤
          s.rate - (s.rate - 1) * (k / 50 - ε) := by
        by_cases first : k = 0
        · subst first
          show s.rate ≤ _
          grind
        · have eq := s.brake_rate target advances k fast forward first (by omega)
          have time := measured k (by omega)
          rw [eq] at running ⊢
          have part : (k : α) / 50 - ε ≤ changeProgress (advances.take k).sum := by
            by_cases over : 1 < (advances.take k).sum
            · exfalso; apply running
              have : changeProgress (advances.take k).sum = 1 := by unfold changeProgress; grind
              rw [this]; grind
            · unfold changeProgress; grind
          have := Lean.Grind.OrderedRing.mul_nonneg (show 0 ≤ s.rate - 1 by grind)
            (show 0 ≤ changeProgress (advances.take k).sum - ((k : α) / 50 - ε) by grind)
          grind
      have next : ((s.brake target).frames (advances.take (k + 1))).time =
          ((s.brake target).frames (advances.take k)).time +
            railsFrameStep * ((s.brake target).frames (advances.take k)).rate := by
        rw [List.take_succ_eq_append_getElem (by omega), RateClock.frames_concat]
        unfold RateClock.frame RateClock.settle; split <;> rfl
      rw [next]; unfold railsFrameStep; grind
  have total := travelled n (by omega)
  have small : (n : α) ≤ 51 := by
    have := Lean.Grind.OrderedRing.natCast_le_natCast_of_le (R := α) n 51 le
    grind
  have nonneg : (0 : α) ≤ n := Lean.Grind.OrderedRing.natCast_nonneg
  have error := Lean.Grind.OrderedRing.mul_nonneg slow (show 0 ≤ 51 - (n : α) by grind)
  have rest : 0 ≤ (s.rate - 1) * ((50 - (n : α)) * (51 - n)) := by
    refine Lean.Grind.OrderedRing.mul_nonneg (by grind) ?_
    by_cases last : n = 51
    · subst last; grind
    · refine Lean.Grind.OrderedRing.mul_nonneg ?_ (by grind)
      have := Lean.Grind.OrderedRing.natCast_le_natCast_of_le (R := α) n 50 (by omega)
      grind
  grind

/-! ### 알람 -/

/-- 한 단씩 1배까지 내리는 시간은 단마다 어림한 시간을 더한 것이다. -/
theorem stepDownTime_succ (i : Nat) (h : i < 7) : stepDownTime (α := α) (i + 1) =
    stepDownTime i + estimatedChangeTime (railsRate (i + 1)) (railsRate i) := by
  have different : railsRate (α := α) (i + 1) ≠ railsRate i := by
    match i, h with
    | 0, _ | 1, _ | 2, _ | 3, _ | 4, _ | 5, _ | 6, _ => simp [railsRate, railsRates]; grind
  rw [estimatedChangeTime_eq _ _ different]; simp only [stepDownTime]; grind

end

/-- 게임이 시각을 고치기 전보다 늦게 고쳐 놓지 않으면, 물리 프레임을 지난 시각은 처음 시각에 그동안 지난 게임 시간을
더한 것을 넘지 않는다. -/
theorem FrameState.clockedFrames_time_le {Elements Motion : Type} (evaluate : Elements → α → Motion)
    (fit : Motion → α → Elements) (s : FrameState Elements Motion α)
    (frames : List (PhysicsFrame Motion α × Option α))
    (backward : ∀ before frame after, frames = before ++ frame :: after →
      ∀ corrected ∈ frame.2, corrected ≤
        ((s.clockedFrames evaluate fit before).physicsFrame evaluate fit frame.1).time) :
    (s.clockedFrames evaluate fit frames).time ≤ s.time + s.elapsed evaluate fit frames := by
  induction frames generalizing s with
  | nil => show s.time ≤ s.time + ((0 : Nat) : α); grind
  | cons frame rest ih =>
    have later := ih (s.clockedFrame evaluate fit frame)
      (fun before next after eq => backward (frame :: before) next after (by rw [eq]; rfl))
    have first : (s.clockedFrame evaluate fit frame).time ≤ s.time + frame.1.step * s.rate := by
      have := backward [] frame rest rfl
      obtain ⟨p, corrected⟩ := frame
      cases corrected with
      | none => exact Std.le_refl _
      | some value => exact this value rfl
    show ((s.clockedFrame evaluate fit frame).clockedFrames evaluate fit rest).time ≤
      s.time + (frame.1.step * s.rate + (s.clockedFrame evaluate fit frame).elapsed evaluate fit rest)
    grind

end

end WarpModel
