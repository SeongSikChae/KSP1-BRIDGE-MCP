/-
R17 통신 거리와 신호 세기 — 요구사항 ID 이름의 정리.

이 정리들이 증명하는 것은 `CommModel`에 Lean으로 쓴 게임 모델의 성질이다. 게임이 그 모델대로 움직인다는 것은 증명하지
않는다.

다른 스펙은 이 모듈을 import하지 않는다. 영역이 달라도 요구사항 ID가 같을 수 있어 이름이 겹친다. 같은 정리가
`CommModel`에 요구사항 ID가 아닌 이름으로 있다.
-/
import CommModel

open CommModel OrbitModel

/-- `R17-R2`: 세기는 거리가 최대 거리보다 짧을 때만 0보다 크고, 그 안에서는 거리가 멀수록 작다. -/
theorem «R17-R2» : ∀ powerA powerB : ℝ, 0 ≤ powerA → 0 ≤ powerB →
    (∀ distance, 0 ≤ distance →
      (0 < strength powerA powerB distance ↔ distance < maximumRange powerA powerB)) ∧
    ∀ near far, 0 ≤ near → near < far → far < maximumRange powerA powerB →
      strength powerA powerB far < strength powerA powerB near :=
  fun powerA powerB _ _ =>
    ⟨strength_pos_iff powerA powerB, strength_lt_of_lt powerA powerB⟩

/-- `R17-R4`: 안테나들을 합친 출력은 가장 센 안테나의 출력 이상이고 출력의 합 이하다. -/
theorem «R17-R4» : ∀ antennas : List (Antenna ℝ),
    (∀ a ∈ antennas, 0 < a.power ∧ 0 ≤ a.exponent ∧ a.exponent ≤ 1) →
    strongest antennas ≤ combinedPower antennas ∧ combinedPower antennas ≤ powerSum antennas :=
  combinedPower_bounds

/-- `R17-R6`: 경로의 세기는 그 경로의 어느 링크의 세기보다도 크지 않다. -/
theorem «R17-R6» : ∀ (bodies : List (Blocker ℝ)) (seeker : Node ℝ) (route : List (Node ℝ)),
    ∀ link ∈ routeLinks bodies seeker route, routeStrength bodies seeker route ≤ link :=
  routeStrength_le_link

/-- `R17-R8`: 두 곳이 가리는 구의 밖이나 표면에 있으면, 구가 신호를 가리는 것은 두 곳을 이은 선분이 구의 안을 지나는 것과
같다. -/
theorem «R17-R8» : ∀ (ball : Blocker ℝ) (a b : V3 ℝ), 0 ≤ ball.radius →
    ball.radius ≤ (a - ball.center).norm → ball.radius ≤ (b - ball.center).norm →
    (ball.blocks a b = true ↔
      ∃ t : ℝ, 0 ≤ t ∧ t ≤ 1 ∧ (a + t • (b - a) - ball.center).norm < ball.radius) :=
  blocks_iff_segment
