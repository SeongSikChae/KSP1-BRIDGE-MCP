/-
R01 계획 밖 조종 — 형식 명제 `R01-R17`, `R01-R19`(시간 가속 단 고르기와 응답).

이 파일의 정리가 증명하는 것은 아래에 Lean으로 쓴 규칙 모델이다. C# 구현이나 게임 동작을
증명하지 않는다. Lean 기본 라이브러리만 쓴다.

모델로 옮긴 것과 출처:
* 요청 배율 `rate`는 `Rat`로 둔다. `C01-I3` 입력 `rate`는 number이고 유한한 number는 모두 유리수다.
* 방식마다의 배율 단 값은 `D01_03` 전제 25의 값이다.
* 허용 상한(`R01` 용어 "허용 상한")은 그 호출의 게임 상태에서 오는 값이라 입력 `cap`으로 둔다.
* 거절 조건이 아닌 호출의 처리만 모델로 둔다. 거절은 `Rejection.lean`이 다룬다.
-/

namespace TimeWarpStep

/-- `C01-I3` 입력 `mode`의 두 방식. -/
inductive Mode where
  | rails
  | physics
  deriving DecidableEq

/-- 방식마다의 게임 배율 단 값(`D01_03` 전제 25). -/
def steps : Mode → List Nat
  | .rails => [1, 5, 10, 50, 100, 1000, 10000, 100000]
  | .physics => [1, 2, 3, 4]

theorem one_mem_steps : ∀ m : Mode, 1 ∈ steps m := by
  intro m; cases m <;> decide

theorem steps_pos : ∀ m : Mode, ∀ s ∈ steps m, 1 ≤ s := by
  intro m; cases m <;> decide

/-- `l`에서 `p`를 채우는 가장 큰 값. 없으면 `none`. -/
def best (p : Nat → Prop) [DecidablePred p] : List Nat → Option Nat
  | [] => none
  | s :: rest =>
    match best p rest with
    | none => if p s then some s else none
    | some b => if p s ∧ b < s then some s else some b

theorem best_none (p : Nat → Prop) [DecidablePred p] :
    ∀ l : List Nat, best p l = none → ∀ s ∈ l, ¬ p s := by
  intro l
  induction l with
  | nil => intro _ s hs; simp at hs
  | cons x rest ih =>
    intro h s hs hp
    simp only [best] at h
    cases hr : best p rest with
    | none =>
      rw [hr] at h
      by_cases hx : p x
      · rw [ite_eq_left hx] at h; cases h
      · cases List.mem_cons.mp hs with
        | inl e => rw [e] at hp; exact hx hp
        | inr m => exact ih hr s m hp
    | some b =>
      rw [hr] at h; dsimp only at h
      by_cases hx : p x ∧ b < x
      · rw [ite_eq_left hx] at h; cases h
      · rw [ite_eq_right hx] at h; cases h

theorem best_sound (p : Nat → Prop) [DecidablePred p] :
    ∀ (l : List Nat) (c : Nat), best p l = some c →
      c ∈ l ∧ p c ∧ ∀ s ∈ l, p s → s ≤ c := by
  intro l
  induction l with
  | nil => intro c h; simp [best] at h
  | cons x rest ih =>
    intro c h
    simp only [best] at h
    cases hr : best p rest with
    | none =>
      rw [hr] at h
      by_cases hx : p x
      · rw [ite_eq_left hx] at h
        cases h
        refine ⟨List.mem_cons_self .., hx, ?_⟩
        intro s hs hps
        cases List.mem_cons.mp hs with
        | inl e => omega
        | inr m => exact absurd hps (best_none p rest hr s m)
      · rw [ite_eq_right hx] at h; cases h
    | some b =>
      rw [hr] at h; dsimp only at h
      have ⟨hbm, hbp, hbmax⟩ := ih b hr
      by_cases hx : p x ∧ b < x
      · rw [ite_eq_left hx] at h
        cases h
        refine ⟨List.mem_cons_self .., hx.1, ?_⟩
        intro s hs hps
        cases List.mem_cons.mp hs with
        | inl e => omega
        | inr m => have := hbmax s m hps; omega
      · rw [ite_eq_right hx] at h
        have hEq : b = c := Option.some.inj h
        rw [← hEq]
        refine ⟨List.mem_cons_of_mem _ hbm, hbp, ?_⟩
        intro s hs hps
        cases List.mem_cons.mp hs with
        | inl e =>
          rw [e] at hps ⊢
          by_cases hlt : b < x
          · exact absurd ⟨hps, hlt⟩ hx
          · omega
        | inr m => exact hbmax s m hps

theorem best_exists (p : Nat → Prop) [DecidablePred p] :
    ∀ l : List Nat, (∃ s ∈ l, p s) → ∃ c, best p l = some c := by
  intro l
  induction l with
  | nil => intro ⟨s, hs, _⟩; simp at hs
  | cons x rest ih =>
    intro ⟨s, hs, hps⟩
    simp only [best]
    cases hr : best p rest with
    | none =>
      cases List.mem_cons.mp hs with
      | inl e =>
        rw [e] at hps
        exact ⟨x, by simp [hps]⟩
      | inr m =>
        have ⟨c, hc⟩ := ih ⟨s, m, hps⟩
        rw [hr] at hc; cases hc
    | some b =>
      dsimp only
      by_cases hx : p x ∧ b < x
      · exact ⟨x, by rw [ite_eq_left hx]⟩
      · exact ⟨b, by rw [ite_eq_right hx]⟩

/-- `set_time_warp` 호출의 입력(`C01-I3`): 요청 배율과 방식(생략하면 `none`). -/
structure Req where
  rate : Rat
  mode : Option Mode

/-- 생략한 방식은 `rails`로 본다(`C01-I3` 입력 `mode`, `D01_03` 결정). -/
def Req.effMode (q : Req) : Mode := q.mode.getD .rails

/-- 시스템이 그 호출로 거는 방식과 배율 단. -/
structure Applied where
  mode : Mode
  step : Nat

/-- 배율 단 `s`가 `rate` 이하이고 허용 상한 `cap` 이하인가. -/
abbrev fits (rate : Rat) (cap : Nat) (s : Nat) : Prop := (s : Rat) ≤ rate ∧ s ≤ cap

/-- 거절 조건이 아닌 호출의 처리.
`rate`가 1보다 크면 `fits`를 채우는 가장 큰 단을 건다(`R01-R17`).
`rate`가 1이면 가속을 풀고 건 단은 1이다(`R01-R18`, `C01-I3` 출력 `rate`).
`rate` 1일 때의 `mode` 칸은 응답(`none`)에 쓰이지 않는다. -/
def apply (q : Req) (cap : Nat) : Applied :=
  if 1 < q.rate then
    { mode := q.effMode, step := (best (fits q.rate cap) (steps q.effMode)).getD 1 }
  else
    { mode := q.effMode, step := 1 }

/-- `C01-I3` 출력 `mode`의 이름. -/
inductive RespMode where
  | none
  | rails
  | physics
  deriving DecidableEq

def RespMode.ofMode : Mode → RespMode
  | .rails => .rails
  | .physics => .physics

/-- `C01-I3` 출력: `rate`, `mode`, `requested_rate`. -/
structure Resp where
  rate : Nat
  mode : RespMode
  requestedRate : Rat

/-- 응답은 건 단과 방식(단이 1이면 `none`), 요청한 배율이다(`C01-I3` 출력). -/
def respond (q : Req) (a : Applied) : Resp :=
  { rate := a.step
    mode := if a.step = 1 then .none else .ofMode a.mode
    requestedRate := q.rate }

/-- 요청한 방식의 배율 단 가운데 `rate` 이하인 가장 큰 단. -/
def topStep (q : Req) : Option Nat :=
  best (fun s => (s : Rat) ≤ q.rate) (steps q.effMode)

theorem one_le_rate (r : Rat) (h : 1 < r) : ((1 : Nat) : Rat) ≤ r := by
  have e : ((1 : Nat) : Rat) = 1 := Rat.ext rfl rfl
  rw [e]; exact Rat.le_of_lt h

end TimeWarpStep

open TimeWarpStep in
/-- `R01-R17`: `set_time_warp`의 거절 조건이 아닐 때 1보다 큰 `rate`를 주면, 시스템은
`mode`(생략하면 `rails`)의 배율 단 가운데 `rate` 이하이고 그 방식의 허용 상한 이하인
가장 큰 단을 건다.
가정 `1 ≤ cap`의 출처: 허용 상한은 1이거나 그 방식의 배율 단이고(`R01` 용어 "허용 상한"),
배율 단은 모두 1 이상이다(`D01_03` 전제 25, `steps_pos`). -/
theorem «R01-R17» (q : Req) (cap : Nat) (hr : 1 < q.rate) (hc : 1 ≤ cap) :
    (apply q cap).mode = q.effMode ∧
    (apply q cap).step ∈ steps q.effMode ∧
    ((apply q cap).step : Rat) ≤ q.rate ∧ (apply q cap).step ≤ cap ∧
    ∀ s ∈ steps q.effMode, (s : Rat) ≤ q.rate → s ≤ cap → s ≤ (apply q cap).step := by
  obtain ⟨c, hcs⟩ := best_exists (fits q.rate cap) (steps q.effMode)
    ⟨1, one_mem_steps _, one_le_rate _ hr, hc⟩
  obtain ⟨cm, ⟨cr, ccap⟩, cmax⟩ := best_sound (fits q.rate cap) (steps q.effMode) c hcs
  have happ : apply q cap = { mode := q.effMode, step := c } := by
    simp [apply, hr, hcs]
  rw [happ]
  exact ⟨rfl, cm, cr, ccap, fun s hs h1 h2 => cmax s hs ⟨h1, h2⟩⟩

open TimeWarpStep in
/-- `R01-R19`: `set_time_warp`가 성공하면, 시스템은 응답에 건 배율 단(`rate`)과
방식(`mode`. 건 단이 1이면 `none`, `C01-I3` 출력 `mode`), 요청한 배율(`requested_rate`)을 담는다. -/
theorem «R01-R19» (q : Req) (cap : Nat) :
    (respond q (apply q cap)).rate = (apply q cap).step ∧
    (respond q (apply q cap)).mode =
      (if (apply q cap).step = 1 then RespMode.none else RespMode.ofMode (apply q cap).mode) ∧
    (respond q (apply q cap)).requestedRate = q.rate :=
  ⟨rfl, rfl, rfl⟩

namespace TimeWarpStep

/-- `R01-A21`·`R01-A43`의 꼴: 허용 상한이 `rate` 이하인 가장 큰 단 `t` 이상이면
응답 `rate`는 `t`이고 응답 `mode`는 `t`가 1이면 `none`, 아니면 요청한 방식이다. -/
theorem shape_cap_at_least_top (q : Req) (cap t : Nat) (hr : 1 < q.rate)
    (ht : topStep q = some t) (hcap : t ≤ cap) :
    (respond q (apply q cap)).rate = t ∧
    (respond q (apply q cap)).mode = (if t = 1 then .none else .ofMode q.effMode) := by
  obtain ⟨tm, tr, tmax⟩ := best_sound _ (steps q.effMode) t ht
  have hc : 1 ≤ cap := Nat.le_trans (steps_pos _ t tm) hcap
  obtain ⟨hm, cm, cr, ccap, cmax⟩ := «R01-R17» q cap hr hc
  have h1 : (apply q cap).step ≤ t := tmax _ cm cr
  have h2 : t ≤ (apply q cap).step := cmax t tm tr hcap
  have he : (apply q cap).step = t := by omega
  simp [respond, he, hm]

/-- `R01-A23`·`R01-A44`의 꼴: 허용 상한이 그 방식의 배율 단이고(`R01` 용어 "허용 상한")
`rate` 이하인 가장 큰 단 `t`보다 작으면, 응답 `rate`는 허용 상한이고 응답 `mode`는
허용 상한이 1이면 `none`, 아니면 요청한 방식이다. -/
theorem shape_cap_below_top (q : Req) (cap t : Nat) (hr : 1 < q.rate)
    (ht : topStep q = some t) (hcapStep : cap ∈ steps q.effMode) (hlt : cap < t) :
    (respond q (apply q cap)).rate = cap ∧
    (respond q (apply q cap)).mode = (if cap = 1 then .none else .ofMode q.effMode) := by
  obtain ⟨_, tr, _⟩ := best_sound _ (steps q.effMode) t ht
  have hc : 1 ≤ cap := steps_pos _ cap hcapStep
  have hcr : (cap : Rat) ≤ q.rate :=
    Rat.le_trans (Rat.natCast_le_natCast.mpr (Nat.le_of_lt hlt)) tr
  obtain ⟨hm, _, _, ccap, cmax⟩ := «R01-R17» q cap hr hc
  have h2 : cap ≤ (apply q cap).step := cmax cap hcapStep hcr (Nat.le_refl _)
  have he : (apply q cap).step = cap := by omega
  simp [respond, he, hm]

/-- `R01-A45`의 꼴: `rate` 1인 호출의 응답 `rate`는 1이고 응답 `mode`는 `none`이다. -/
theorem shape_rate_one (q : Req) (cap : Nat) (h : q.rate = 1) :
    (respond q (apply q cap)).rate = 1 ∧ (respond q (apply q cap)).mode = .none := by
  have hn : ¬ (1 < q.rate) := by rw [h]; exact Rat.not_lt.mpr rfl
  simp [respond, apply, hn]

end TimeWarpStep
