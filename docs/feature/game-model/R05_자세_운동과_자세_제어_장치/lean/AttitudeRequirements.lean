/-
R05 자세 운동과 자세 제어 장치 — 요구사항 ID 이름의 정리.

이 정리들이 증명하는 것은 `AttitudeModel`에 Lean으로 쓴 게임 모델의 성질이다. 게임이 그 모델대로 움직인다는
것은 증명하지 않는다.

다른 스펙은 이 모듈을 import하지 않는다. 영역이 달라도 요구사항 ID가 같을 수 있어 이름이 겹친다. 같은 정리가
`AttitudeModel`에 요구사항 ID가 아닌 이름으로 있다.
-/
import AttitudeModel

open OrbitModel AeroModel PropulsionModel AttitudeModel Filter Topology

/-- `R05-R4`: 나란한 힘들의 크기의 합이 0이 아니면, 그 회전력은 힘의 크기로 가중 평균한 자리에 합력 하나가 걸린
것과 같다. -/
theorem «R05-R4» : ∀ (center direction : V3 ℝ) (loads : List ParallelLoad), loadSize loads ≠ 0 →
    torqueAbout center (loads.map (ParallelLoad.push direction)) =
      torqueAbout center [⟨loadCenter loads, loadSize loads • direction⟩] :=
  parallel_torque

/-- `R05-R9`: 목표가 그대로이면, 켜진 휠과 천천히 따라가는 짐벌에서 따라간 값과 목표의 차이는 `n`프레임 뒤에 처음의
(1 − 1초에 따라가는 비율 × 프레임의 길이)ⁿ배다. 짐벌의 기울기는 한 프레임 뒤부터 따라간 값과 같다. -/
theorem «R05-R9» :
    (∀ (w : Wheel ℝ) (i : WheelInput ℝ) (start : V3 ℝ), i.isOn = true →
      (i.mode = .sasOnly → i.isSasOn = true) → 0 ≤ w.responseSpeed * i.dt →
      w.responseSpeed * i.dt ≤ 1 → ∀ n : ℕ,
      (fun held => (w.frame i held).held)^[n] start - w.target i =
        (1 - w.responseSpeed * i.dt) ^ n • (start - w.target i)) ∧
    (∀ (g : Gimbal ℝ) (i : GimbalInput ℝ) (start : GimbalState ℝ) (speed : ℝ),
      g.responseSpeed = some speed → i.isActive = true → i.settings.isLocked = false →
      0 ≤ speed * i.dt → speed * i.dt ≤ 1 → ∀ n : ℕ,
      let left := ((g.next i)^[n] start).held
      left.x - (g.target i).x = (1 - speed * i.dt) ^ n * (start.held.x - (g.target i).x) ∧
        left.y - (g.target i).y = (1 - speed * i.dt) ^ n * (start.held.y - (g.target i).y) ∧
        (0 < n → ((g.next i)^[n] start).tilt = left)) :=
  ⟨wheel_gap, gimbal_gap⟩

/-- `R05-R11`: RCS 노즐의 지레 거리는 그 노즐이 힘 1로 밀 때 질량 중심 둘레로 내는 회전력의 크기다. -/
theorem «R05-R11» : ∀ (center offset direction : V3 ℝ), direction.norm = 1 → offset.norm ≠ 0 →
    leverDistance offset direction =
      (torqueAbout center [⟨center + offset, (-1 : ℝ) • direction⟩]).norm :=
  lever_eq_torque

/-- `R05-R13`: 목표가 그대로이면 조종면의 편향각은 목표를 넘어가지 않고, 목표와의 차이는 `n`프레임 뒤에 처음 차이에서
`n` × 움직이는 속도 × 프레임의 길이를 뺀 것이며, 0보다 작아지지 않는다. -/
theorem «R05-R13» : ∀ (f : SteeredSurface ℝ) (goal dt start : ℝ), 0 ≤ f.speed * dt → ∀ n : ℕ,
    (∃ left, 0 ≤ left ∧ left ≤ 1 ∧ (f.next goal dt)^[n] start - goal = left * (start - goal)) ∧
      |(f.next goal dt)^[n] start - goal| = max 0 (|start - goal| - n * (f.speed * dt)) :=
  surface_gap

/-- `R05-R17`: 회전력이 같은 프레임에 걸리는 장치로 한 축을 붙잡는 기체가 흔들리지 않을 필요충분 조건. -/
theorem «R05-R17» : ∀ h : AxisHold ℝ, h.IsWorking → h.isDelayed = false →
    ((∀ e > 0, ∃ d > 0, ∀ s : AxisState ℝ, s.IsWithin d →
        (∀ n, (h.next^[n] s).IsWithin e) ∧
          Tendsto (fun n => (h.next^[n] s).angle) atTop (𝓝 0)) ↔
      h.stiffness * h.dt < h.share * (h.stiffness * h.dt + h.damping) ∧
        h.share * h.dt * (h.stiffness * h.dt + 2 * h.damping) < 8 - 4 * h.share) :=
  settles_iff

/-- `R05-R18`: 회전력이 다음 프레임에 걸리는 장치로 한 축을 붙잡는 기체가 흔들리지 않을 필요충분 조건. -/
theorem «R05-R18» : ∀ h : AxisHold ℝ, h.IsWorking → h.isDelayed = true →
    ((∀ e > 0, ∃ d > 0, ∀ s : AxisState ℝ, s.IsWithin d →
        (∀ n, (h.next^[n] s).IsWithin e) ∧
          Tendsto (fun n => (h.next^[n] s).angle) atTop (𝓝 0)) ↔
      h.stiffness * h.dt < h.share * h.damping * (1 - h.damping * h.dt)) :=
  settles_iff_of_delayed

/-- `R05-R28`: 궤도 기준의 반경 방향은 늘 궤도 속도와 수직이고, `RadialOut`은 천체 쪽, `RadialIn`은 그 반대쪽이다.
속도의 크기 × (위치 × 속도)의 크기가 게임이 0으로 보는 길이 이하이면 둘 다 0 벡터다. -/
theorem «R05-R28» : ∀ s : SasScene ℝ, ∃ out : V3 ℝ,
    s.goal .orbit .radialOut = some (.direction out) ∧
      s.goal .orbit .radialIn = some (.direction ((-1 : ℝ) • out)) ∧
      out.dot s.orbitVelocity = 0 ∧
      (leastLength < s.orbitVelocity.norm * (s.position.cross s.orbitVelocity).norm →
        out.norm = 1 ∧ out.dot s.position < 0) ∧
      (s.orbitVelocity.norm * (s.position.cross s.orbitVelocity).norm ≤ leastLength →
        out = zeroVector) :=
  radial_direction
