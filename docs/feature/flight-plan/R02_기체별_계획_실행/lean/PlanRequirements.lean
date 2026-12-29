import PlanModel

/-
R02 기체별 계획 실행 — 형식 명제.

정리의 이름은 요구사항 ID다. 정리마다 `PlanModel`의 규칙이 그 요구사항 문장을 지키는지 증명한다.
계획의 자리는 낸 차례(목록의 번호)로 가리킨다. 어느 사건도 자리를 바꾸지 않는다.
-/

namespace PlanModel

/-! ## 보조 정리 -/

theorem finish_vessel (p : Plan) (r : EndReason) : (p.finish r).vessel = p.vessel := rfl

theorem finish_not_running (p : Plan) (r : EndReason) : (p.finish r).phase ≠ .running := by
  simp [Plan.finish]

theorem getElem?_finishWhere (cond : Plan → Prop) [DecidablePred cond] (r : EndReason)
    (ps : List Plan) (i : Nat) :
    (finishWhere cond r ps)[i]? =
      ps[i]?.map fun p => if p.isOpen ∧ cond p then p.finish r else p := by
  simp [finishWhere]

theorem finishWhere_length (cond : Plan → Prop) [DecidablePred cond] (r : EndReason)
    (ps : List Plan) : (finishWhere cond r ps).length = ps.length := by
  simp [finishWhere]

/-- 끝나는 조건에 든 계획은 그 사유로 끝난다. -/
theorem finishWhere_hit {cond : Plan → Prop} [DecidablePred cond] {r : EndReason}
    {ps : List Plan} {i : Nat} {p : Plan} (h : ps[i]? = some p) (ho : p.isOpen) (hc : cond p) :
    (finishWhere cond r ps)[i]? = some (p.finish r) := by
  simp [getElem?_finishWhere, h, ho, hc]

/-- 끝나는 조건에 들지 않은 계획은 그대로다. -/
theorem finishWhere_miss {cond : Plan → Prop} [DecidablePred cond] {r : EndReason}
    {ps : List Plan} {i : Nat} {p : Plan} (h : ps[i]? = some p) (hc : ¬ cond p) :
    (finishWhere cond r ps)[i]? = some p := by
  simp [getElem?_finishWhere, h, hc]

theorem finishWhere_running {cond : Plan → Prop} [DecidablePred cond] {r : EndReason}
    {ps : List Plan} {i : Nat} {q : Plan} (h : (finishWhere cond r ps)[i]? = some q)
    (hq : q.phase = .running) : ps[i]? = some q ∧ ¬ cond q := by
  rw [getElem?_finishWhere] at h
  cases hp : ps[i]? with
  | none => simp [hp] at h
  | some p =>
    simp only [hp, Option.map_some, Option.some.injEq] at h
    split at h
    · subst h; exact absurd hq (finish_not_running p r)
    · next hn =>
      subst h
      exact ⟨rfl, fun hc => hn ⟨Or.inl hq, hc⟩⟩

theorem onePerVessel_finishWhere {cond : Plan → Prop} [DecidablePred cond] {r : EndReason}
    {ps : List Plan} (h : OnePerVessel ps) : OnePerVessel (finishWhere cond r ps) := by
  intro i j p q hi hj hp hq hv
  exact h i j p q (finishWhere_running hi hp).1 (finishWhere_running hj hq).1 hp hq hv

theorem track_phase (w : World) (p : Plan) : (track w p).phase = p.phase := by
  unfold track; split <;> rfl

theorem track_target (w : World) (p : Plan) : (track w p).target = p.target := by
  unfold track; split <;> rfl

theorem track_vessel_of_part {w : World} {p : Plan} {part : PartId} {v : VesselId}
    (ho : p.isOpen) (ht : p.target.part? = some part) (hv : w.vesselOf part = some v) :
    (track w p).vessel = v := by
  simp [track, ho, ht, hv]

theorem judgeStart_vessel (w : World) (busy : List VesselId) (p : Plan) :
    (judgeStart w busy p).vessel = p.vessel := by
  unfold judgeStart; repeat' (first | rfl | split)

theorem judgeStart_of_not_waiting {w : World} {busy : List VesselId} {p : Plan}
    (h : p.phase ≠ .waiting) : judgeStart w busy p = p := by
  unfold judgeStart; split
  · next h1 _ => exact absurd h1 h
  · rfl

/-- 자리 `i`를 판정할 때 실행 중인 계획이 있는 기체. -/
def busyBefore (w : World) : List VesselId → List Plan → Nat → List VesselId
  | busy, _, 0 => busy
  | busy, [], _ + 1 => busy
  | busy, p :: ps, i + 1 => busyBefore w (noteRunning busy (judgeStart w busy p)) ps i

theorem getElem?_startPass (w : World) (ps : List Plan) :
    ∀ (busy : List VesselId) (i : Nat),
      (startPass w busy ps)[i]? = ps[i]?.map (judgeStart w (busyBefore w busy ps i)) := by
  induction ps with
  | nil => intro busy i; simp [startPass]
  | cons p ps ih =>
    intro busy i
    cases i with
    | zero => simp [startPass, busyBefore]
    | succ i => simp [startPass, busyBefore, ih]

theorem mem_noteRunning {busy : List VesselId} {p : Plan} {v : VesselId} :
    v ∈ noteRunning busy p ↔ v ∈ busy ∨ (p.phase = .running ∧ p.vessel = v) := by
  unfold noteRunning; split
  · next h => simp [h, or_comm, eq_comm]
  · next h => simp [h]

theorem mem_busyBefore (w : World) (v : VesselId) (ps : List Plan) :
    ∀ (busy : List VesselId) (i : Nat), i ≤ ps.length →
      (v ∈ busyBefore w busy ps i ↔ v ∈ busy ∨
        ∃ j q, j < i ∧ (startPass w busy ps)[j]? = some q ∧ q.phase = .running ∧ q.vessel = v) := by
  induction ps with
  | nil => intro busy i hi; simp at hi; subst hi; simp [busyBefore]
  | cons p ps ih =>
    intro busy i hi
    cases i with
    | zero => simp [busyBefore]
    | succ i =>
      simp only [busyBefore, startPass]
      rw [ih _ i (by simpa using hi), mem_noteRunning]
      constructor
      · rintro ((h | h) | ⟨j, q, hj, hq, h1, h2⟩)
        · exact Or.inl h
        · exact Or.inr ⟨0, _, by omega, by simp, h.1, h.2⟩
        · exact Or.inr ⟨j + 1, q, by omega, by simpa using hq, h1, h2⟩
      · rintro (h | ⟨j, q, hj, hq, h1, h2⟩)
        · exact Or.inl (Or.inl h)
        · cases j with
          | zero => simp at hq; subst hq; exact Or.inl (Or.inr ⟨h1, h2⟩)
          | succ j => exact Or.inr ⟨j, q, by omega, by simpa using hq, h1, h2⟩

theorem mem_foldl_noteRunning (v : VesselId) (ps : List Plan) : ∀ busy,
    v ∈ ps.foldl noteRunning busy ↔ v ∈ busy ∨ ∃ p ∈ ps, p.phase = .running ∧ p.vessel = v := by
  induction ps with
  | nil => intro busy; simp
  | cons p ps ih => intro busy; simp [ih, mem_noteRunning, or_assoc]

theorem mem_runningVessels (v : VesselId) (ps : List Plan) :
    v ∈ runningVessels ps ↔ ∃ p ∈ ps, p.phase = .running ∧ p.vessel = v := by
  simp [runningVessels, mem_foldl_noteRunning]

/-- 프레임이 자리 `i`의 계획에 하는 일. -/
theorem frame_getElem? {w : World} {s : State} {i : Nat} {p : Plan} (h : s.plans[i]? = some p) :
    (frame w s).plans[i]? = some (judgeStart w
      (busyBefore w (runningVessels (s.plans.map (track w))) (s.plans.map (track w)) i)
      (track w p)) := by
  simp [frame, getElem?_startPass, h]

theorem frame_getElem?_inv {w : World} {s : State} {i : Nat} {q : Plan}
    (h : (frame w s).plans[i]? = some q) : ∃ p, s.plans[i]? = some p ∧
      q = judgeStart w (busyBefore w (runningVessels (s.plans.map (track w)))
        (s.plans.map (track w)) i) (track w p) := by
  cases hp : s.plans[i]? with
  | none => simp [frame, getElem?_startPass, hp] at h
  | some p => rw [frame_getElem? hp] at h; exact ⟨p, rfl, (Option.some.inj h).symm⟩

/-- 자리 `i`를 판정할 때 `v`가 차 있는 것은, 프레임이 끝난 뒤 `v`에서 실행 중인 계획이
프레임 전부터 실행 중이었거나 앞자리에 있는 것과 같다. -/
theorem mem_busy_frame {w : World} {s : State} {i : Nat} (hi : i ≤ s.plans.length) (v : VesselId) :
    v ∈ busyBefore w (runningVessels (s.plans.map (track w))) (s.plans.map (track w)) i ↔
      ∃ j p q, s.plans[j]? = some p ∧ (frame w s).plans[j]? = some q ∧ q.phase = .running ∧
        q.vessel = v ∧ (p.phase = .running ∨ j < i) := by
  rw [mem_busyBefore w v _ _ i (by simpa using hi), mem_runningVessels]
  constructor
  · rintro (⟨t, ht, h1, h2⟩ | ⟨j, q, hj, hq, h1, h2⟩)
    · obtain ⟨p, hp, rfl⟩ := List.mem_map.1 ht
      obtain ⟨j, hj⟩ := List.mem_iff_getElem?.1 hp
      have hr : (track w p).phase ≠ .waiting := by rw [h1]; simp
      exact ⟨j, p, track w p, hj, by rw [frame_getElem? hj, judgeStart_of_not_waiting hr], h1, h2,
        Or.inl (by rwa [track_phase] at h1)⟩
    · have hq' : (frame w s).plans[j]? = some q := hq
      obtain ⟨p, hp, _⟩ := frame_getElem?_inv hq'
      exact ⟨j, p, q, hp, hq', h1, h2, Or.inr hj⟩
  · rintro ⟨j, p, q, hp, hq, h1, h2, h3⟩
    rcases h3 with h3 | h3
    · refine Or.inl ⟨track w p, List.mem_map.2 ⟨p, List.mem_iff_getElem?.2 ⟨j, hp⟩, rfl⟩, ?_, ?_⟩
      · rwa [track_phase]
      · rw [frame_getElem? hp, judgeStart_of_not_waiting (by rw [track_phase, h3]; simp)] at hq
        cases hq; exact h2
    · exact Or.inr ⟨j, q, h3, hq, h1, h2⟩

/-- 대기하던 계획이 실행 중이 되었으면 그 기체는 그때 비어 있었다. -/
theorem started_not_busy {w : World} {busy : List VesselId} {p : Plan} (hp : p.phase ≠ .running)
    (h : (judgeStart w busy p).phase = .running) : p.vessel ∉ busy := by
  unfold judgeStart at h
  split at h
  · split at h
    · exact absurd h (finish_not_running _ _)
    · split at h
      · exact absurd h (finish_not_running _ _)
      · split at h
        · exact absurd h (finish_not_running _ _)
        · split at h
          · split at h
            · exact absurd h (finish_not_running _ _)
            · assumption
          · exact absurd h hp
  · exact absurd h hp

theorem index_le {ps : List Plan} {i : Nat} {p : Plan} (h : ps[i]? = some p) : i ≤ ps.length := by
  have := (List.getElem?_eq_some_iff.1 h).1; omega

theorem onePerVessel_frame {w : World} {s : State} (h : OnePerVessel s.plans)
    (ha : KeepsVesselsApart w s.plans) : OnePerVessel (frame w s).plans := by
  have before : ∀ (i j : Nat) (p q : Plan), i < j → (frame w s).plans[i]? = some p →
      (frame w s).plans[j]? = some q → p.phase = .running → q.phase = .running →
      p.vessel ≠ q.vessel := by
    intro i j p q hij hi hj hp hq hv
    obtain ⟨p0, hp0, ep⟩ := frame_getElem?_inv hi
    obtain ⟨q0, hq0, eq0⟩ := frame_getElem?_inv hj
    by_cases rq : q0.phase = .running
    · by_cases rp : p0.phase = .running
      · have hne : p0.vessel ≠ q0.vessel := by
          intro e; have := h i j p0 q0 hp0 hq0 rp rq e; omega
        have hne' := ha p0 (List.mem_iff_getElem?.2 ⟨i, hp0⟩) q0 (List.mem_iff_getElem?.2 ⟨j, hq0⟩)
          rp rq hne
        apply hne'
        rw [ep, eq0, judgeStart_vessel, judgeStart_vessel] at hv; exact hv
      · have hb : (track w p0).vessel ∉ _ :=
          started_not_busy (by rwa [track_phase]) (by rw [← ep]; exact hp)
        apply hb
        rw [mem_busy_frame (index_le hp0)]
        exact ⟨j, q0, q, hq0, hj, hq, by rw [← hv, ep, judgeStart_vessel], Or.inl rq⟩
    · have hb : (track w q0).vessel ∉ _ :=
        started_not_busy (by rwa [track_phase]) (by rw [← eq0]; exact hq)
      apply hb
      rw [mem_busy_frame (index_le hq0)]
      exact ⟨i, p0, p, hp0, hi, hp, by rw [hv, eq0, judgeStart_vessel], Or.inr hij⟩
  intro i j p q hi hj hp hq hv
  rcases Nat.lt_trichotomy i j with hl | he | hg
  · exact absurd hv (before i j p q hl hi hj hp hq)
  · exact he
  · exact absurd hv.symm (before j i q p hg hj hi hq hp)

theorem onePerVessel_append {ps : List Plan} {p : Plan} (h : OnePerVessel ps)
    (hp : p.phase = .running → ¬ hasRunning p.vessel ps) : OnePerVessel (ps ++ [p]) := by
  have key : ∀ (i j : Nat) (a b : Plan), i < j → (ps ++ [p])[i]? = some a → (ps ++ [p])[j]? = some b →
      a.phase = .running → b.phase = .running → a.vessel ≠ b.vessel := by
    intro i j a b hij hi hj ha hb hv
    have hjl : j < (ps ++ [p]).length := (List.getElem?_eq_some_iff.1 hj).1
    simp at hjl
    have hi' : ps[i]? = some a := by rwa [List.getElem?_append_left (by omega)] at hi
    by_cases hl : j < ps.length
    · rw [List.getElem?_append_left hl] at hj
      have := h i j a b hi' hj ha hb hv; omega
    · have e : j = ps.length := by omega
      subst e
      simp at hj; subst hj
      exact hp hb ⟨a, List.mem_iff_getElem?.2 ⟨i, hi'⟩, ha, hv⟩
  intro i j a b hi hj ha hb hv
  rcases Nat.lt_trichotomy i j with hl | he | hg
  · exact absurd hv (key i j a b hl hi hj ha hb)
  · exact he
  · exact absurd hv.symm (key j i b a hg hj hi hb ha)

theorem not_hasRunning_finishWhere (v : VesselId) (r : EndReason) (ps : List Plan) :
    ¬ hasRunning v (finishWhere (fun q => q.phase = .running ∧ q.vessel = v) r ps) := by
  rintro ⟨q, hq, h1, h2⟩
  obtain ⟨i, hi⟩ := List.mem_iff_getElem?.1 hq
  exact (finishWhere_running hi h1).2 ⟨h1, h2⟩

theorem plan_phase (w : World) (r : Request) : (r.plan w).phase = .waiting := by
  simp [Request.plan, track_phase]

theorem plan_target (w : World) (r : Request) : (r.plan w).target = r.target := by
  simp [Request.plan, track_target]

theorem submit_invariant {r : Request} {s t : State} (hs : OnePerVessel s.plans)
    (h : submit r s = some t) : OnePerVessel t.plans := by
  unfold submit at h
  simp only at h
  split at h
  · cases h
  · split at h
    · split at h
      · cases h
      · cases h
        exact onePerVessel_append (onePerVessel_finishWhere hs)
          fun _ => not_hasRunning_finishWhere _ _ _
    · cases h
      refine onePerVessel_append ?_ fun hr => absurd hr (by rw [plan_phase]; simp)
      split
      · exact onePerVessel_finishWhere hs
      · exact hs

theorem step_invariant {s t : State} (h : Step s t) (hs : OnePerVessel s.plans) :
    OnePerVessel t.plans := by
  cases h with
  | frame w _ ha => exact onePerVessel_frame hs ha
  | endOwn => exact onePerVessel_finishWhere hs
  | autoSwitch => exact onePerVessel_finishWhere hs
  | otherSwitch => exact onePerVessel_finishWhere hs
  | dock a b v =>
    unfold dock; simp only; split
    · exact onePerVessel_finishWhere hs
    · exact onePerVessel_finishWhere (onePerVessel_finishWhere hs)
  | leaveRange => exact onePerVessel_finishWhere hs
  | endAll => exact onePerVessel_finishWhere hs
  | abort id _ _ ha =>
    unfold abort at ha
    split at ha <;> split at ha <;> cases ha <;> exact onePerVessel_finishWhere hs
  | submit r _ _ hr => exact submit_invariant hs hr

theorem reachable_onePerVessel {s : State} (h : Reachable s) : OnePerVessel s.plans := by
  induction h with
  | start w => intro i j p q hi; simp at hi
  | step _ hst ih => exact step_invariant hst ih

/-- 분리됨: 대상 부품과 기준 부품이 서로 다른 기체에 속한 때가 있었다. -/
def Separated (w : World) (p : Plan) (part ref : PartId) : Prop :=
  p.separated = true ∨ ∃ a b, w.vesselOf part = some a ∧ w.vesselOf ref = some b ∧ a ≠ b

theorem track_separated {w : World} {p : Plan} {part : PartId} {c : StartCondition}
    (ho : p.isOpen) (ht : p.target = .partAfterSplit part c) :
    (track w p).separated = true ↔ Separated w p part c.separatedFrom := by
  simp only [track, ho, ite_true, ht, Separated, splitIn, Bool.or_eq_true]
  cases w.vesselOf part <;> cases w.vesselOf c.separatedFrom <;> simp

/-- 낸 계획은 목록의 끝에 놓인다. -/
theorem submit_last {r : Request} {s t : State} (h : submit r s = some t) :
    ∃ q, t.plans.getLast? = some q ∧ q.vessel = (r.plan s.world).vessel ∧
      (q.phase = .running ↔ startsNow s.world (r.plan s.world)) ∧
      (q.phase = .waiting ↔ ¬ startsNow s.world (r.plan s.world)) := by
  unfold submit at h
  simp only at h
  split at h
  · cases h
  · split at h
    · next hn =>
      split at h
      · cases h
      · cases h; exact ⟨_, List.getLast?_concat, rfl, by simp [hn], by simp [hn]⟩
    · next hn =>
      cases h
      exact ⟨_, List.getLast?_concat, rfl, by simp [hn, plan_phase], by simp [hn, plan_phase]⟩

theorem judge_waiting {w : World} {busy : List VesselId} {p : Plan} {part : PartId}
    {c : StartCondition} (hp : p.phase = .waiting) (ht : p.target = .partAfterSplit part c) :
    judgeStart w busy p =
      if w.vesselOf part = none then p.finish .startFailed
      else if p.separated = false ∧ w.vesselOf c.separatedFrom = none then p.finish .startFailed
      else if c.expired w.now then p.finish .startFailed
      else if p.separated = true ∧ w.controllable p.vessel = true then
        if p.vessel ∈ busy then p.finish .startFailed else { p with phase := .running }
      else p := by
  unfold judgeStart; split
  · next h1 h2 => rw [ht] at h2; cases h2; rfl
  · next h => exact absurd ht (h _ _ hp)

end PlanModel

open PlanModel

/-! ## 요구사항 -/

/-- 대상 부품을 적은 계획의 기체는 낼 때도, 그 뒤 프레임마다도 그 부품이 속한 기체다.
그 부품이 없어지면 마지막으로 속했던 기체다. -/
theorem «R02-R1» :
    (∀ r s t part v, submit r s = some t → r.target.part? = some part →
      s.world.vesselOf part = some v → ∃ q, t.plans.getLast? = some q ∧ q.vessel = v) ∧
    (∀ w s (i : Nat) p part, s.plans[i]? = some p → p.isOpen → p.target.part? = some part →
      ∃ q, (frame w s).plans[i]? = some q ∧
        (∀ v, w.vesselOf part = some v → q.vessel = v) ∧
        (w.vesselOf part = none → q.vessel = p.vessel)) := by
  constructor
  · intro r s t part v h ht hv
    obtain ⟨q, hq, e, _⟩ := submit_last h
    refine ⟨q, hq, e.trans ?_⟩
    exact track_vessel_of_part (Or.inr rfl) ht hv
  · intro w s i p part h ho ht
    refine ⟨_, frame_getElem? h, ?_, ?_⟩
    · intro v hv; rw [judgeStart_vessel, track_vessel_of_part ho ht hv]
    · intro hn; rw [judgeStart_vessel]; simp [track, ho, ht, hn]

/-- 대상 부품을 적지 않은 계획의 기체는 낼 때의 활성 기체이고, 기체가 나뉘어도 그 기체다. -/
theorem «R02-R2» :
    (∀ r s t, submit r s = some t → r.target = .activeVessel →
      ∃ q, t.plans.getLast? = some q ∧ q.vessel = s.world.active) ∧
    (∀ w s (i : Nat) p, s.plans[i]? = some p → p.target = .activeVessel →
      ∃ q, (frame w s).plans[i]? = some q ∧ q.vessel = p.vessel) := by
  constructor
  · intro r s t h ht
    obtain ⟨q, hq, e, _⟩ := submit_last h
    refine ⟨q, hq, e.trans ?_⟩
    simp only [Request.plan, track, ht, Target.part?]
    split <;> rfl
  · intro w s i p h ht
    refine ⟨_, frame_getElem? h, ?_⟩
    rw [judgeStart_vessel]
    unfold track; split
    · simp [ht, Target.part?]
    · rfl

/-- 시작 조건을 적은 계획은 분리됐고 그 기체가 조종 가능하기 전에는 실행 중이 되지 않고,
대기를 끝내는 일(`R02-R6`~`R02-R8`)이 없으면 대기 중으로 남는다. -/
theorem «R02-R4» :
    (∀ r s t part c, submit r s = some t → r.target = .partAfterSplit part c →
      ¬ startsNow s.world (r.plan s.world) →
      ∃ q, t.plans.getLast? = some q ∧ q.phase = .waiting) ∧
    (∀ w s (i : Nat) p part c, s.plans[i]? = some p → p.phase = .waiting →
      p.target = .partAfterSplit part c →
      ∃ q, (frame w s).plans[i]? = some q ∧
        (q.phase = .running →
          Separated w p part c.separatedFrom ∧ w.controllable q.vessel = true) ∧
        (w.vesselOf part ≠ none →
          (p.separated = true ∨ w.vesselOf c.separatedFrom ≠ none) → ¬ c.expired w.now →
          ¬ (Separated w p part c.separatedFrom ∧ w.controllable q.vessel = true) →
          q.phase = .waiting)) := by
  constructor
  · intro r s t part c h _ hn
    obtain ⟨q, hq, _, _, hw⟩ := submit_last h
    exact ⟨q, hq, hw.2 hn⟩
  · intro w s i p part c h hp ht
    refine ⟨_, frame_getElem? h, ?_, ?_⟩
    · intro hr
      rw [judge_waiting (by rwa [track_phase]) (by rwa [track_target])] at hr
      rw [judgeStart_vessel, ← track_separated (Or.inr hp) ht]
      repeat' split at hr
      all_goals first
        | exact absurd hr (finish_not_running _ _)
        | assumption
        | (rw [track_phase, hp] at hr; cases hr)
    · intro h1 h2 h3 h4
      have h2' : ¬ ((track w p).separated = false ∧ w.vesselOf c.separatedFrom = none) := by
        rintro ⟨a, b⟩
        rcases h2 with h2 | h2
        · rw [(track_separated (Or.inr hp) ht).2 (Or.inl h2)] at a; cases a
        · exact h2 b
      rw [judgeStart_vessel, ← track_separated (Or.inr hp) ht] at h4
      rw [judge_waiting (by rwa [track_phase]) (by rwa [track_target])]
      rw [ite_eq_right h1, ite_eq_right h2', ite_eq_right h3, ite_eq_right h4, track_phase, hp]

/-- 분리됐고 그 기체가 조종 가능하면 그 프레임에 실행 중이 된다. 낼 때 이미 그러면 바로 실행 중이다. -/
theorem «R02-R5» :
    (∀ r s t part c, submit r s = some t → r.target = .partAfterSplit part c →
      startsNow s.world (r.plan s.world) →
      ∃ q, t.plans.getLast? = some q ∧ q.phase = .running) ∧
    (∀ w s (i : Nat) p part c v, s.plans[i]? = some p → p.phase = .waiting →
      p.target = .partAfterSplit part c → w.vesselOf part = some v →
      Separated w p part c.separatedFrom → w.controllable v = true → ¬ c.expired w.now →
      (∀ (j : Nat) q, j ≠ i → (frame w s).plans[j]? = some q → q.phase = .running →
        q.vessel ≠ v) →
      ∃ q, (frame w s).plans[i]? = some q ∧ q.phase = .running ∧ q.vessel = v) := by
  constructor
  · intro r s t part c h _ hn
    obtain ⟨q, hq, _, hr, _⟩ := submit_last h
    exact ⟨q, hq, hr.2 hn⟩
  · intro w s i p part c v h hp ht hv hs hc he hfree
    have hve : (track w p).vessel = v :=
      track_vessel_of_part (Or.inr hp) (by simp [ht, Target.part?]) hv
    have hb : v ∉ busyBefore w (runningVessels (s.plans.map (track w))) (s.plans.map (track w)) i := by
      rw [mem_busy_frame (index_le h)]
      rintro ⟨j, p', q, hp', hq, h1, h2, h3⟩
      by_cases e : j = i
      · subst e
        rw [h] at hp'; cases hp'
        rcases h3 with h3 | h3
        · rw [hp] at h3; cases h3
        · omega
      · exact hfree j q e hq h1 h2
    have hsep := (track_separated (Or.inr hp) ht).2 hs
    refine ⟨_, frame_getElem? h, ?_, ?_⟩
    · rw [judge_waiting (by rwa [track_phase]) (by rwa [track_target])]
      simp [hv, hsep, he, hve, hc, hb]
    · rw [judgeStart_vessel, hve]

/-- 시작 시간 한도가 지나도록 시작하지 못한 대기 계획은 `start_failed`로 끝난다. 한도를 적지 않은
계획은 부품이 없어지지 않는 한 시각이 얼마든 시작 조건이 맞을 때까지 대기 중으로 남는다. -/
theorem «R02-R6» (w : World) (s : State) (i : Nat) (p : Plan) (part : PartId) (c : StartCondition)
    (h : s.plans[i]? = some p) (hp : p.phase = .waiting) (ht : p.target = .partAfterSplit part c) :
    (c.expired w.now →
      ∃ q, (frame w s).plans[i]? = some q ∧ q.phase = .ended .startFailed) ∧
    (c.deadline = none → w.vesselOf part ≠ none →
      (p.separated = true ∨ w.vesselOf c.separatedFrom ≠ none) →
      ∃ q, (frame w s).plans[i]? = some q ∧
        (¬ (Separated w p part c.separatedFrom ∧ w.controllable q.vessel = true) →
          q.phase = .waiting)) := by
  constructor
  · intro he
    refine ⟨_, frame_getElem? h, ?_⟩
    rw [judge_waiting (by rwa [track_phase]) (by rwa [track_target])]
    repeat' split
    all_goals first | rfl | contradiction
  · intro hd h1 h2
    obtain ⟨q, hq, _, hw⟩ := «R02-R4».2 w s i p part c h hp ht
    refine ⟨q, hq, hw h1 h2 ?_⟩
    rintro ⟨t, e, _⟩
    rw [hd] at e; cases e

/-- 분리되기 전에 기준 부품이 없어진 대기 계획은 `start_failed`로 끝난다. -/
theorem «R02-R7» (w : World) (s : State) (i : Nat) (p : Plan) (part : PartId) (c : StartCondition)
    (h : s.plans[i]? = some p) (hp : p.phase = .waiting) (ht : p.target = .partAfterSplit part c)
    (hs : p.separated = false) (hn : w.vesselOf c.separatedFrom = none) :
    ∃ q, (frame w s).plans[i]? = some q ∧ q.phase = .ended .startFailed := by
  have hsep : (track w p).separated = false := by
    rw [← Bool.not_eq_true, track_separated (Or.inr hp) ht]
    rintro (h1 | ⟨a, b, _, h2, _⟩)
    · rw [hs] at h1; cases h1
    · rw [hn] at h2; cases h2
  refine ⟨_, frame_getElem? h, ?_⟩
  rw [judge_waiting (by rwa [track_phase]) (by rwa [track_target])]
  simp only [hsep, hn, and_self, ite_true]
  split <;> rfl

/-- 대상 부품이 없어진 대기 계획은 `start_failed`로 끝난다. -/
theorem «R02-R8» (w : World) (s : State) (i : Nat) (p : Plan) (part : PartId) (c : StartCondition)
    (h : s.plans[i]? = some p) (hp : p.phase = .waiting) (ht : p.target = .partAfterSplit part c)
    (hn : w.vesselOf part = none) :
    ∃ q, (frame w s).plans[i]? = some q ∧ q.phase = .ended .startFailed := by
  refine ⟨_, frame_getElem? h, ?_⟩
  rw [judge_waiting (by rwa [track_phase]) (by rwa [track_target])]
  simp [hn, Plan.finish]

/-- 시작하려는 기체에 이미 실행 중인 계획이 있으면 시작하려던 계획이 `start_failed`로 끝나고,
실행 중이던 계획은 그대로 실행 중이다. 같은 프레임에 둘이 시작하려 하면 먼저 낸 것이 실행된다. -/
theorem «R02-R9» (w : World) (s : State) (i j : Nat) (p p' : Plan) (part : PartId)
    (c : StartCondition) (v : VesselId)
    (h : s.plans[i]? = some p) (hp : p.phase = .waiting) (ht : p.target = .partAfterSplit part c)
    (hv : w.vesselOf part = some v) (hs : Separated w p part c.separatedFrom)
    (hc : w.controllable v = true) (hj : s.plans[j]? = some p')
    (hb : (p'.phase = .running ∧ (track w p').vessel = v) ∨
      (j < i ∧ ∃ q, (frame w s).plans[j]? = some q ∧ q.phase = .running ∧ q.vessel = v)) :
    (∃ q, (frame w s).plans[i]? = some q ∧ q.phase = .ended .startFailed) ∧
    (∃ q, (frame w s).plans[j]? = some q ∧ q.phase = .running) := by
  have hrun : ∃ q, (frame w s).plans[j]? = some q ∧ q.phase = .running ∧ q.vessel = v := by
    rcases hb with ⟨h1, h2⟩ | ⟨_, h1⟩
    · refine ⟨track w p', ?_, by rwa [track_phase], h2⟩
      rw [frame_getElem? hj, judgeStart_of_not_waiting (by rw [track_phase, h1]; simp)]
    · exact h1
  obtain ⟨q, hq, h1, h2⟩ := hrun
  have hve : (track w p).vessel = v :=
    track_vessel_of_part (Or.inr hp) (by simp [ht, Target.part?]) hv
  have hbusy :=
    (mem_busy_frame (w := w) (index_le h) v).2 ⟨j, p', q, hj, hq, h1, h2, hb.imp And.left And.left⟩
  have hsep := (track_separated (Or.inr hp) ht).2 hs
  refine ⟨⟨_, frame_getElem? h, ?_⟩, ⟨q, hq, h1⟩⟩
  rw [judge_waiting (by rwa [track_phase]) (by rwa [track_target])]
  simp only [hv, hsep, hve, hc, hbusy]
  split
  · rfl
  · split
    · rfl
    · split
      · rfl
      · rfl

/-- 한 기체에서 실행 중인 계획은 하나 이하이고, 실행 중인 계획이 없는 기체의 계획은 다른 기체의
계획을 그대로 둔 채 실행 중이 된다. -/
theorem «R02-R10» :
    (∀ s, Reachable s → OnePerVessel s.plans) ∧
    (∀ r s, r.valid s.world → startsNow s.world (r.plan s.world) →
      ¬ hasRunning (r.plan s.world).vessel s.plans →
      ∃ t, submit r s = some t ∧ (∃ q, t.plans.getLast? = some q ∧ q.phase = .running) ∧
        ∀ (i : Nat) p, s.plans[i]? = some p → t.plans[i]? = some p) := by
  refine ⟨fun s => reachable_onePerVessel, ?_⟩
  intro r s hv hn hf
  have ht : ∃ t, submit r s = some t := by simp [submit, hv, hn, hf]
  obtain ⟨t, ht⟩ := ht
  obtain ⟨q, hq, _, hr, _⟩ := submit_last ht
  refine ⟨t, ht, ⟨q, hq, hr.2 hn⟩, ?_⟩
  intro i p hp
  simp only [submit, hv, hn, hf, not_true, ite_false, ite_true, false_and] at ht
  cases ht
  have hl := (List.getElem?_eq_some_iff.1 hp).1
  simp only
  rw [List.getElem?_append_left (by rwa [finishWhere_length])]
  exact finishWhere_miss hp fun hc => hf ⟨p, List.mem_iff_getElem?.2 ⟨i, hp⟩, hc⟩

/-- 바로 시작하는 계획을 낼 때 그 기체에 실행 중인 계획이 있고 `replace`가 거짓이면 거절한다. -/
theorem «R02-R11» (r : Request) (s : State) (hn : startsNow s.world (r.plan s.world))
    (hb : hasRunning (r.plan s.world).vessel s.plans) (hr : r.replace = false) :
    submit r s = none := by
  simp [submit, hn, hb, hr]

/-- 바로 시작하는 계획을 `replace`로 내면 같은 기체의 실행 중 계획만 `planner_abort`로 끝난다. -/
theorem «R02-R12» (r : Request) (s : State) (hv : r.valid s.world)
    (hn : startsNow s.world (r.plan s.world)) (hr : r.replace = true) :
    ∃ t, submit r s = some t ∧ (∃ q, t.plans.getLast? = some q ∧ q.phase = .running) ∧
      ∀ (i : Nat) p, s.plans[i]? = some p →
        (p.phase = .running ∧ p.vessel = (r.plan s.world).vessel →
          t.plans[i]? = some (p.finish .plannerAbort)) ∧
        (¬ (p.phase = .running ∧ p.vessel = (r.plan s.world).vessel) → t.plans[i]? = some p) := by
  have ht : ∃ t, submit r s = some t := by simp [submit, hv, hn, hr]
  obtain ⟨t, ht⟩ := ht
  obtain ⟨q, hq, _, h1, _⟩ := submit_last ht
  refine ⟨t, ht, ⟨q, hq, h1.2 hn⟩, ?_⟩
  intro i p hp
  simp [submit, hv, hn, hr] at ht
  subst ht
  have hl := (List.getElem?_eq_some_iff.1 hp).1
  simp only
  rw [List.getElem?_append_left (by rwa [finishWhere_length])]
  exact ⟨fun hc => finishWhere_hit hp (Or.inl hc.1) hc, fun hc => finishWhere_miss hp hc⟩

/-- 대기할 계획을 `replace`로 내면 대상 부품이 같은 대기 계획만 `planner_abort`로 끝난다. -/
theorem «R02-R13» (r : Request) (s : State) (hv : r.valid s.world)
    (hn : ¬ startsNow s.world (r.plan s.world)) (hr : r.replace = true) :
    ∃ t, submit r s = some t ∧ (∃ q, t.plans.getLast? = some q ∧ q.phase = .waiting) ∧
      ∀ (i : Nat) p, s.plans[i]? = some p →
        (p.phase = .waiting ∧ p.target.part? = r.target.part? →
          t.plans[i]? = some (p.finish .plannerAbort)) ∧
        (¬ (p.phase = .waiting ∧ p.target.part? = r.target.part?) → t.plans[i]? = some p) := by
  have ht : ∃ t, submit r s = some t := by simp [submit, hv, hn]
  obtain ⟨t, ht⟩ := ht
  obtain ⟨q, hq, _, _, h1⟩ := submit_last ht
  refine ⟨t, ht, ⟨q, hq, h1.2 hn⟩, ?_⟩
  intro i p hp
  simp [submit, hv, hn, hr, plan_target] at ht
  subst ht
  have hl := (List.getElem?_eq_some_iff.1 hp).1
  simp only
  rw [List.getElem?_append_left (by rwa [finishWhere_length])]
  exact ⟨fun hc => finishWhere_hit hp (Or.inr hc.1) hc, fun hc => finishWhere_miss hp hc⟩

/-- 계획이 제 단계와 감시의 사유로 끝나면 그 계획만 끝나고 다른 계획은 그대로다. -/
theorem «R02-R14» (id : PlanId) (s : State) (i : Nat) (p : Plan) (h : s.plans[i]? = some p) :
    (p.isOpen → p.id = id → (endOwn id s).plans[i]? = some (p.finish .own)) ∧
    (p.id ≠ id → (endOwn id s).plans[i]? = some p) :=
  ⟨fun ho hc => finishWhere_hit h ho hc, fun hc => finishWhere_miss h hc⟩

/-- 자동 전환이 일어나도 대상 부품을 적은 실행 중 계획과 대기 계획은 그대로다. -/
theorem «R02-R20» (v : VesselId) (s : State) (i : Nat) (p : Plan) (h : s.plans[i]? = some p)
    (hk : p.target.part? ≠ none ∨ p.phase = .waiting) :
    (autoSwitch v s).plans[i]? = some p := by
  refine finishWhere_miss h ?_
  rintro ⟨h1, h2⟩
  rcases hk with hk | hk
  · exact hk h2
  · rw [h1] at hk; cases hk

/-- 자동 전환이 일어나면 대상 부품을 적지 않은 실행 중 계획은 `vessel_change`로 끝난다. -/
theorem «R02-R21» (v : VesselId) (s : State) (i : Nat) (p : Plan) (h : s.plans[i]? = some p)
    (hr : p.phase = .running) (hn : p.target.part? = none) :
    (autoSwitch v s).plans[i]? = some (p.finish .vesselChange) :=
  finishWhere_hit h (Or.inl hr) ⟨hr, hn⟩

/-- 자동 전환이 아닌 까닭으로 활성 기체가 바뀌면 실행 중이거나 대기 중인 계획이 모두 `vessel_change`로 끝난다.
결합 때문인 전환이면 결합한 기체에서 실행 중이던 계획은 `docked`로 끝난다. -/
theorem «R02-R23» (s : State) (i : Nat) (p : Plan) (h : s.plans[i]? = some p) (ho : p.isOpen) :
    (∀ v, (otherSwitch v s).plans[i]? = some (p.finish .vesselChange)) ∧
    (∀ a b v, v ≠ s.world.active →
      (p.phase = .running ∧ (p.vessel = a ∨ p.vessel = b) →
        (dock a b v s).plans[i]? = some (p.finish .docked)) ∧
      (¬ (p.phase = .running ∧ (p.vessel = a ∨ p.vessel = b)) →
        (dock a b v s).plans[i]? = some (p.finish .vesselChange))) := by
  refine ⟨fun v => finishWhere_hit h ho trivial, fun a b v hv => ⟨fun hc => ?_, fun hc => ?_⟩⟩
  · have h1 := finishWhere_hit (r := .docked)
      (cond := fun q => q.phase = .running ∧ (q.vessel = a ∨ q.vessel = b)) h ho hc
    simp only [dock, hv, ite_false]
    rw [getElem?_finishWhere, h1]
    simp [Plan.isOpen, Plan.finish]
  · have h1 := finishWhere_miss (r := .docked)
      (cond := fun q => q.phase = .running ∧ (q.vessel = a ∨ q.vessel = b)) h hc
    simp only [dock, hv, ite_false]
    exact finishWhere_hit h1 ho trivial

/-- 기체가 물리 범위를 벗어나면 그 기체의 계획만 `out_of_range`로 끝난다. -/
theorem «R02-R24» (v : VesselId) (s : State) (i : Nat) (p : Plan) (h : s.plans[i]? = some p) :
    (p.isOpen → p.vessel = v → (leaveRange v s).plans[i]? = some (p.finish .outOfRange)) ∧
    (p.vessel ≠ v → (leaveRange v s).plans[i]? = some p) :=
  ⟨fun ho hc => finishWhere_hit h ho hc, fun hc => finishWhere_miss h hc⟩

/-- 장면 전환, 새 비행, 다시 읽기는 실행 중이거나 대기 중인 계획을 모두 그 사유로 끝낸다. -/
theorem «R02-R25» (r : EndReason) (_ : r = .sceneChange ∨ r = .newFlight ∨ r = .reload)
    (s : State) (i : Nat) (p : Plan) (h : s.plans[i]? = some p) (ho : p.isOpen) :
    (endAll r s).plans[i]? = some (p.finish r) :=
  finishWhere_hit h ho trivial

/-- 번호 없는 `abort_plan`은 실행 중이거나 대기 중인 계획을 모두 `planner_abort`로 끝내고,
그런 계획이 없으면 거절한다. -/
theorem «R02-R30» (s : State) :
    ((¬ ∃ p ∈ s.plans, p.isOpen) → abort none s = none) ∧
    ((∃ p ∈ s.plans, p.isOpen) → ∃ t, abort none s = some t ∧
      ∀ (i : Nat) p, s.plans[i]? = some p → p.isOpen →
        t.plans[i]? = some (p.finish .plannerAbort)) := by
  constructor
  · intro h; simp only [abort, h, ite_false]
  · intro h
    refine ⟨_, by simp only [abort, h, ite_true]; rfl, ?_⟩
    intro i p hp ho
    exact finishWhere_hit hp ho trivial

/-- 번호를 준 `abort_plan`은 그 계획만 `planner_abort`로 끝내고, 실행 중이거나 대기 중인 계획에
그 번호가 없으면 거절한다. -/
theorem «R02-R31» (n : PlanId) (s : State) :
    ((¬ ∃ p ∈ s.plans, p.isOpen ∧ p.id = n) → abort (some n) s = none) ∧
    ((∃ p ∈ s.plans, p.isOpen ∧ p.id = n) → ∃ t, abort (some n) s = some t ∧
      ∀ (i : Nat) p, s.plans[i]? = some p →
        (p.isOpen → p.id = n → t.plans[i]? = some (p.finish .plannerAbort)) ∧
        (p.id ≠ n → t.plans[i]? = some p)) := by
  constructor
  · intro h; simp only [abort, h, ite_false]
  · intro h
    refine ⟨_, by simp only [abort, h, ite_true]; rfl, ?_⟩
    intro i p hp
    exact ⟨fun ho hc => finishWhere_hit hp ho hc, fun hc => finishWhere_miss hp hc⟩
