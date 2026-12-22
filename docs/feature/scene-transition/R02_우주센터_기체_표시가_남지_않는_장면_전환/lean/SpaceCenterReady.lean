/-
R02 우주센터 기체 표시가 남지 않는 장면 전환 — 형식 명제 `R02-R1`(우주센터 장면이 준비됨이 되는 때).

이 파일의 정리가 증명하는 것은 아래에 Lean으로 쓴 규칙 모델(`model`)이다. C# 구현이나 게임 동작을
증명하지 않는다. 구현이 이 관계(`rel`)를 지키는지는 오라클 실행 파일 `oracle-R02-R1`
(`Oracles/R02R1.lean`)로 판정한다. Lean 기본 라이브러리만 쓴다.

모델로 옮긴 것:
* 입력은 우주센터 장면이 한 번 열릴 때다. 프레임은 우주센터 장면 로드를 요청한 프레임을 0으로 하여 센다.
  `placement`는 그 장면의 표시 배치 프레임(`R02` 용어)의 번호, `frames`는 0번부터 차례로 보는 프레임 수다.
  착륙 기체가 있는지는 입력에 없다. 표시 배치 프레임은 착륙 기체가 없어도 정해진다(`R02` 용어).
* Mod 로직 세대가 다시 읽히는 일은 입력에 없다(한 세대 모델). 그래서 `R02-R1`이 빼는 `R02-R3`의 경우는
  이 입력에 생기지 않고, 정리 `«R02-R1»`은 그 경우를 다루지 않는다.
* 출력은 보는 프레임마다, 그 프레임에 처리하는 요청에서 `R02-R1` 때문에 준비 판정을 준비됨으로 하지 않는지
  (`true` = 막음)다. 다른 까닭(장면 로딩 중 등)으로 준비되지 않음인지는 다루지 않는다.
-/

namespace SpaceCenterReady

/-- 우주센터 장면이 한 번 열릴 때. -/
structure Entry where
  /-- 장면 로드를 요청한 프레임(0번)부터 센 표시 배치 프레임의 번호. -/
  placement : Nat
  /-- 0번 프레임부터 차례로 보는 프레임 수. -/
  frames : Nat

/-! ## 요구의 문장 -/

/-- `R02-R1`의 문장: 출력은 보는 프레임마다 하나이고, 표시 배치 프레임과 그 앞 프레임(`i ≤ placement`)에서는
준비됨을 막고(`true`), 표시 배치 프레임의 다음 프레임부터는 막지 않는다(`false`). -/
def rel (e : Entry) (out : List Bool) : Prop :=
  out.length = e.frames ∧ ∀ i, i < e.frames → out[i]? = some (decide (i ≤ e.placement))

instance (e : Entry) (out : List Bool) : Decidable (rel e out) := by
  unfold rel; infer_instance

/-! ## 규칙 -/

/-- 프레임마다 표시 배치 프레임이 지났는지로 막을지 정한다. -/
def model (e : Entry) : List Bool := (List.range e.frames).map (fun i => decide (i ≤ e.placement))

/-! ## 오라클 입력 생성 -/

/-- 64비트 선형 합동 수열의 한 걸음. -/
def lcg (s : Nat) : Nat := (s * 6364136223846793005 + 1442695040888963407) % 2 ^ 64

/-- 시드와 크기 상한으로 정해지는 입력. 두 값 모두 크기 상한 이하다. -/
def gen (seed size : Nat) : Entry :=
  { placement := (lcg seed / 65536) % (size + 1), frames := seed % (size + 1) }

end SpaceCenterReady

open SpaceCenterReady

/-- `R02-R1`: 규칙은 우주센터 장면이 어떻게 열리든 `R02-R1`의 관계를 채운다. -/
theorem «R02-R1» : ∀ e : Entry, rel e (model e) := by
  intro e
  refine ⟨by simp [model], ?_⟩
  intro i hi
  simp [model, hi]
