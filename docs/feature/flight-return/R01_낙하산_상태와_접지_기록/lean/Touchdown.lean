/-
R01 낙하산 상태와 접지 기록 — 형식 명제 `R01-R5`(계획당 첫 접지 프레임에만 `touchdown`).

이 파일의 정리가 증명하는 것은 아래에 Lean으로 쓴 규칙 모델(`model`)이다. C# 구현이나 게임 동작을
증명하지 않는다. 구현이 이 관계(`rel`)를 지키는지는 오라클 실행 파일 `oracle-R01-R5`
(`Oracles/R01R5.lean`)로 판정한다. Lean 기본 라이브러리만 쓴다.

모델로 옮긴 것과 출처:
* 입력은 한 계획의 기록 판정 프레임(`R01` 용어)마다의 상황을 차례대로 늘어놓은 목록이다.
  계획마다 목록이 따로라서, 앞 계획의 기록은 뒤 계획의 판정에 들어가지 않는다.
* 상황 이름은 `R01` 전제의 게임 상황 이름 여덟이다. 공중 상황·접지 상황은 `R01` 용어대로다.
* 출력은 입력의 프레임마다, 그 프레임에 남긴 `touchdown` 가운데 그 계획 번호를 단 것의 개수와
  그 밖의 것(다른 계획 번호를 달았거나 계획 번호가 없는 것)의 개수의 쌍이다.
  필드 값(`R01-R7`)과 계획이 끝나는 프레임의 순서(`R01-R8`)는 다루지 않는다.
-/

namespace Touchdown

/-- 게임 상황 이름(`R01` 전제). -/
inductive Situation where
  | landed
  | splashed
  | prelaunch
  | flying
  | subOrbital
  | orbiting
  | escaping
  | docked

/-- 공중 상황(`R01` 용어). -/
def Situation.airborne : Situation → Bool
  | .flying | .subOrbital | .orbiting | .escaping => true
  | .landed | .splashed | .prelaunch | .docked => false

/-- 접지 상황(`R01` 용어). -/
def Situation.grounded : Situation → Bool
  | .landed | .splashed => true
  | .prelaunch | .flying | .subOrbital | .orbiting | .escaping | .docked => false

/-! ## 요구의 문장 -/

/-- 접지 프레임(`R01` 용어): `i`번째 기록 판정 프레임의 상황이 접지 상황이고 바로 앞
기록 판정 프레임의 상황이 공중 상황이다. 계획의 첫 프레임(`i = 0`)은 앞 프레임이 없어 들지 않는다. -/
def isTouchdown (fs : List Situation) : Nat → Bool
  | 0 => false
  | k + 1 =>
    match fs[k]?, fs[k + 1]? with
    | some p, some s => p.airborne && s.grounded
    | _, _ => false

/-- `R01-R5`의 문장: 출력은 입력의 프레임마다 하나이고, 첫 접지 프레임(`R01` 용어)에서는 그 계획 번호를
단 `touchdown` 하나와 그 밖의 `touchdown` 없음(`(1, 0)`), 다른 프레임에서는 둘 다 없음(`(0, 0)`)이다. -/
def rel (fs : List Situation) (out : List (Nat × Nat)) : Prop :=
  out.length = fs.length ∧
    ∀ i, i < fs.length →
      out[i]? = some (if isTouchdown fs i = true ∧ ∀ j, j < i → isTouchdown fs j = false
                      then (1, 0) else (0, 0))

instance (fs : List Situation) (out : List (Nat × Nat)) : Decidable (rel fs out) := by
  unfold rel; infer_instance

/-! ## 규칙 -/

/-- 바로 앞 프레임의 상황 `prev`(첫 프레임이면 `none`)와 이 프레임의 상황으로 본 접지 프레임 여부. -/
def touch : Option Situation → Situation → Bool
  | some p, s => p.airborne && s.grounded
  | none, _ => false

/-- 앞 프레임의 상황과 이미 남겼는지를 들고 프레임을 차례로 판정한다. -/
def go : Option Situation → Bool → List Situation → List Bool
  | _, _, [] => []
  | prev, done, s :: rest =>
    let t := !done && touch prev s
    t :: go (some s) (done || t) rest

/-- 남기는 프레임은 그 계획 번호를 단 것 하나, 남기지 않는 프레임은 없음. -/
def count : Bool → Nat × Nat
  | true => (1, 0)
  | false => (0, 0)

/-- 한 계획의 기록 규칙. -/
def model (fs : List Situation) : List (Nat × Nat) := (go none false fs).map count

/-! ## 오라클 입력 생성 -/

/-- 64비트 선형 합동 수열의 한 걸음. -/
def lcg (s : Nat) : Nat := (s * 6364136223846793005 + 1442695040888963407) % 2 ^ 64

def situationOf (n : Nat) : Situation :=
  match n % 8 with
  | 0 => .landed
  | 1 => .splashed
  | 2 => .prelaunch
  | 3 => .flying
  | 4 => .subOrbital
  | 5 => .orbiting
  | 6 => .escaping
  | _ => .docked

def genList : Nat → Nat → List Situation
  | 0, _ => []
  | n + 1, s => situationOf (lcg s / 65536) :: genList n (lcg s)

/-- 시드와 크기 상한으로 정해지는 입력. 길이는 크기 상한 이하다. -/
def gen (seed size : Nat) : List Situation := genList (seed % (size + 1)) seed

/-! ## 증명 -/

/-- `prev`에서 시작한 목록의 `i`번째가 접지 프레임인지. -/
def tAt : Option Situation → List Situation → Nat → Bool
  | _, [], _ => false
  | p, s :: _, 0 => touch p s
  | _, s :: rest, i + 1 => tAt (some s) rest i

theorem go_length (p : Option Situation) (d : Bool) (fs : List Situation) :
    (go p d fs).length = fs.length := by
  induction fs generalizing p d with
  | nil => rfl
  | cons s rest ih => simp [go, ih]

theorem go_get (fs : List Situation) :
    ∀ (p : Option Situation) (d : Bool) (i : Nat),
      (go p d fs)[i]? = some true ↔
        d = false ∧ tAt p fs i = true ∧ ∀ j, j < i → tAt p fs j = false := by
  induction fs with
  | nil => intro p d i; simp [go, tAt]
  | cons s rest ih =>
    intro p d i
    cases i with
    | zero =>
      cases d <;> simp [go, tAt]
    | succ k =>
      simp only [go, List.getElem?_cons_succ, ih, tAt]
      constructor
      · rintro ⟨hd, ht, hall⟩
        have hd' : d = false := by cases d <;> simp_all
        have hs : touch p s = false := by cases d <;> cases h : touch p s <;> simp_all
        refine ⟨hd', ht, ?_⟩
        intro j hj
        cases j with
        | zero => simpa [tAt] using hs
        | succ j' => simpa [tAt] using hall j' (by omega)
      · rintro ⟨hd, ht, hall⟩
        have hs : touch p s = false := by simpa [tAt] using hall 0 (by omega)
        refine ⟨by simp [hd, hs], ht, ?_⟩
        intro j hj
        simpa [tAt] using hall (j + 1) (by omega)

theorem tAt_some (fs : List Situation) :
    ∀ (x : Situation) (k : Nat),
      tAt (some x) fs k = isTouchdown (x :: fs) (k + 1) := by
  induction fs with
  | nil => intro x k; cases k <;> simp [tAt, isTouchdown]
  | cons y ys ih =>
    intro x k
    cases k with
    | zero => simp [tAt, touch, isTouchdown]
    | succ k => simp only [tAt, ih, isTouchdown, List.getElem?_cons_succ]

theorem tAt_none (fs : List Situation) (i : Nat) : tAt none fs i = isTouchdown fs i := by
  cases fs with
  | nil => cases i <;> simp [tAt, isTouchdown]
  | cons s rest =>
    cases i with
    | zero => simp [tAt, touch, isTouchdown]
    | succ k => simp only [tAt, tAt_some]

theorem flags_get (fs : List Situation) (i : Nat) :
    (go none false fs)[i]? = some true ↔
      (isTouchdown fs i = true ∧ ∀ j, j < i → isTouchdown fs j = false) := by
  simp only [go_get, ← tAt_none]
  constructor
  · rintro ⟨_, ht, hall⟩
    exact ⟨ht, hall⟩
  · rintro ⟨ht, hall⟩
    exact ⟨trivial, ht, hall⟩

end Touchdown

open Touchdown

/-- `R01-R5`: 기록 규칙은 어떤 상황 목록에서든 `R01-R5`의 관계를 채운다. -/
theorem «R01-R5» : ∀ fs : List Situation, rel fs (model fs) := by
  intro fs
  refine ⟨by simp [model, go_length], ?_⟩
  intro i hi
  have hlen : i < (go none false fs).length := by rw [go_length]; exact hi
  have hiff := flags_get fs i
  rw [List.getElem?_eq_getElem hlen] at hiff
  simp only [model, List.getElem?_map, List.getElem?_eq_getElem hlen, Option.map_some]
  cases hb : (go none false fs)[i] with
  | true =>
    rw [hb] at hiff
    rw [ite_eq_left (hiff.mp rfl)]
    rfl
  | false =>
    rw [hb] at hiff
    have hn : ¬ (isTouchdown fs i = true ∧ ∀ j, j < i → isTouchdown fs j = false) := by
      intro h
      exact absurd (hiff.mpr h) (by simp)
    rw [ite_eq_right hn]
    rfl
