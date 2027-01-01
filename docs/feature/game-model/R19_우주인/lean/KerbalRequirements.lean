/-
R19 우주인 — 요구사항 ID 이름의 정리.

이 정리들이 증명하는 것은 `KerbalModel`에 Lean으로 쓴 게임 모델의 성질이다. 게임이 그 모델대로 움직인다는 것은 증명하지
않는다.

다른 스펙은 이 모듈을 import하지 않는다. 영역이 달라도 요구사항 ID가 같을 수 있어 이름이 겹친다. 같은 정리가
`KerbalModel`에 요구사항 ID가 아닌 이름으로 있다.
-/
import KerbalModel

open OrbitModel AeroModel PropulsionModel DescentModel KerbalModel

/-- `R19-R2`: 회전 입력 없이 한 방향으로 추진제를 다 쓸 때까지 밀면 얻는 속도 변화는, 추력 제한과 입력의 크기와 상관없이
배기 속도 × ln(처음 질량 / 추진제를 다 쓴 질량)이고 미는 쪽을 향한다. -/
theorem «R19-R2» : ∀ (p : Jetpack ℝ) (c : PackControl ℝ) (l : PackLoad ℝ) (duration : ℝ)
    (velocity : ℝ → V3 ℝ),
    0 < p.linearPower → 0 < p.forceScale → 0 < p.consumption → 0 < p.density →
    0 < c.limit → 0 < c.push.norm → c.turn.norm = 0 → c.canPush l.fuel = true →
    l.fuel * p.density < l.mass →
    p.fuelRate c l.fuel * duration = l.fuel →
    IsBurn l.mass (p.fuelRate c l.fuel * p.density) (p.force c l.fuel).norm (unit c.push) duration
      velocity →
    velocity duration - velocity 0 =
      (p.exhaustSpeed * Real.log (l.mass / (l.mass - l.fuel * p.density))) • unit c.push :=
  fun p c l duration velocity hp hs hc hd hl hv ht hpush hm htime h => by
    rw [push_gain p c l duration velocity hp hs hc hd hl hv ht hpush hm htime h]
    change (p.exhaustSpeed / OrbitModel.standardGravity * OrbitModel.standardGravity *
      Real.log _) • _ = _
    rw [div_mul_cancel₀ _ standardGravity_pos.ne']

/-- `R19-R4`: 깨어 있고 누적이 의식을 잃는 한도 이하인 우주인은, 중력가속도가 버티는 한계 이하인 동안 누적이 늘지 않고 의식을
잃지 않는다. -/
theorem «R19-R4» : ∀ (isOn : Bool) (tolerance : ℝ) (s : Strain ℝ) (frames : List (StrainFrame ℝ)),
    0 ≤ tolerance → s.isUnconscious = false → s.isOutFromStrain = false →
    0 ≤ s.load → s.load ≤ faintLoad tolerance →
    (∀ f ∈ frames, 0 ≤ f.geeForce ∧ f.geeForce ≤ steadyGeeForce tolerance ∧ 0 ≤ f.draw ∧
      0 ≤ f.dt) →
    (s.after isOn tolerance frames).load ≤ s.load ∧
      (s.after isOn tolerance frames).isUnconscious = false :=
  fun isOn _ s frames ht ha ho h0 hl hf => steady_stays_awake isOn ht frames s ha ho h0 hl hf

/-- `R19-R5`: 중력가속도가 일정하고 난수를 곱하기 전 누적이 1초에 `excessStrain`만큼 늘면, 깨어 있던 우주인은 한도까지 남은
누적 / (1.05 × 그 양)보다 긴 시간이 지나야 의식을 잃고, 한도까지 남은 누적 / (0.95 × 그 양)보다 긴 시간이 지나면 의식을 잃었다. -/
theorem «R19-R5» : ∀ (tolerance geeForce : ℝ) (s : Strain ℝ) (frames : List (StrainFrame ℝ)),
    0 < excessStrain tolerance geeForce → s.isUnconscious = false → s.isOutFromStrain = false →
    0 ≤ s.load → s.load ≤ faintLoad tolerance →
    (∀ f ∈ frames, f.geeForce = geeForce ∧ 0 ≤ f.draw ∧ f.draw ≤ 1 ∧ 0 ≤ f.dt) →
    ((s.after true tolerance frames).isUnconscious = true →
      (faintLoad tolerance - s.load) / (1.05 * excessStrain tolerance geeForce) <
        total (frames.map (·.dt))) ∧
    ((faintLoad tolerance - s.load) / (0.95 * excessStrain tolerance geeForce) <
        total (frames.map (·.dt)) →
      (s.after true tolerance frames).isUnconscious = true) :=
  fun tolerance geeForce s frames hx ha ho h0 hl hf => by
    rw [div_lt_iff₀' (by positivity), div_lt_iff₀' (by positivity)]
    exact faint_bounds hx frames s ha ho h0 hl hf

/-- `R19-R7`: 상대 속력이 넘어지는 속력 이하이면 충돌로 넘어지지 않고, 충돌 한계 이하이면 충돌로 죽지 않는다. -/
theorem «R19-R7» : ∀ (t : Toughness ℝ) (posture : Posture) (i : Impact ℝ),
    (i.speed ≤ t.stumbleSpeed → t.stumblesOnImpact posture i = false) ∧
    (i.speed ≤ t.crashTolerance → t.dies i = false) :=
  safe_impact
