/-
R11 힘을 받은 기체의 움직임 — 요구사항 ID 이름의 정리.

이 정리들이 증명하는 것은 `MotionModel`에 Lean으로 쓴 게임 모델의 성질이다. 게임이 그 모델대로 움직인다는 것은 증명하지
않는다.

다른 스펙은 이 모듈을 import하지 않는다. 영역이 달라도 요구사항 ID가 같을 수 있어 이름이 겹친다. 여기의 정리는 `MotionModel`에
요구사항 ID가 아닌 이름으로 있는 정리에서 증명한다.
-/
import MotionModel

open OrbitModel AeroModel PropulsionModel AttitudeModel CouplingModel MotionModel

/-- `R11-R2`: 이어진 부품끼리 주고받는 힘의 합이 0이면, 부품 가속도의 질량 가중 평균은 힘과 상관없이 받는 가속도에, 바깥 힘의
합 / 총질량을 더한 것이다. -/
theorem «R11-R2» : ∀ (fall : V3 ℝ) (parts : List (LoadedPart ℝ)), parts ≠ [] →
    (∀ p ∈ parts, 0 < p.mass) → jointForce parts = zeroVector →
    massCenterAcceleration fall parts =
      MotionModel.acceleration fall (totalMass parts) (outsideForce parts) :=
  fun fall _ hne hmass hjoint => massCenterAcceleration_eq fall hne hmass hjoint

/-- `R11-R5`: n프레임 동안의 속도 변화는 프레임마다의 가속도 × 프레임 시간의 합이고, 위치 변화는 프레임마다의 새 속도 × 프레임
시간의 합이다. -/
theorem «R11-R5» : ∀ (dt : ℕ → ℝ) (a : ℕ → State ℝ → V3 ℝ) (s : State ℝ) (n : ℕ),
    (framePath dt a s n).v =
        s.v + sumVectors ((List.range n).map fun i => dt i • a i (framePath dt a s i)) ∧
      (framePath dt a s n).r =
        s.r + sumVectors ((List.range n).map fun i => dt i • (framePath dt a s (i + 1)).v) :=
  framePath_eq_sums

/-- `R11-R6`: 가속도와 프레임 시간이 바뀌지 않으면, 속도는 연속으로 움직인 것과 같고 위치는 지난 시간 × 프레임 시간 × 가속도 / 2
만큼 앞선다. -/
theorem «R11-R6» : ∀ (dt : ℝ) (a : V3 ℝ) (s : State ℝ) (n : ℕ),
    (framePath (fun _ => dt) (fun _ _ => a) s n).v = (s.accelerate a (n * dt)).v ∧
      (framePath (fun _ => dt) (fun _ _ => a) s n).r =
        (s.accelerate a (n * dt)).r + (n * dt * dt / 2) • a :=
  framePath_const

/-- `R11-R9`: 자전 좌표계를 쓰기 시작하거나 그만두면, 기준 부품의 자리에 있는 것의 관성 속도는 그대로이고, 질량 중심의 관성
속도는 각속도와 (질량 중심 − 기준 부품의 자리)의 외적만큼, 쓰기 시작할 때는 늘고 그만둘 때는 준다. -/
theorem «R11-R9» : ∀ (omega place v : V3 ℝ) (before : Bool),
    inertialVelocity omega (!before)
        ⟨place, velocityAcrossFrames omega place before (!before) v⟩ =
      inertialVelocity omega before ⟨place, v⟩ ∧
    ∀ center : V3 ℝ,
      inertialVelocity omega (!before)
          ⟨center, velocityAcrossFrames omega place before (!before) v⟩ =
        inertialVelocity omega before ⟨center, v⟩ +
          (if before then -1 else 1 : ℝ) • omega.cross (center - place) := by
  intro omega place v before
  have h (r : V3 ℝ) := velocityAcrossFrames_inertial omega place before (!before) ⟨r, v⟩
  refine ⟨(h place).trans ?_, fun center => (h center).trans ?_⟩
  · simp [v3_add, v3_sub, v3_smul, v3_cross]
  · cases before <;> simp

/-- `R11-R12`: 중력을 다 받는 동안 궤도로 옮기는 프레임이 끝나면, 위치는 궤도의 다음 위치에 힘이 준 가속도 × 프레임 시간²을,
속도는 궤도의 다음 속도에 힘이 준 가속도 × 프레임 시간을 더한 것이다. -/
theorem «R11-R12» : ∀ (dt mass : ℝ) (force : V3 ℝ) (onOrbit s : State ℝ),
    carriedStep (fallShare none) dt onOrbit ((1 / mass) • force) s =
      ⟨onOrbit.r + (dt * dt) • (1 / mass) • force, onOrbit.v + dt • (1 / mass) • force⟩ := by
  intro dt mass force onOrbit s
  have full : fallShare (α := ℝ) none = 1 := by simp [fallShare, num_nat]
  rw [full, carriedStep_full]

/-- `R11-R13`: 힘을 받지 않고 중력을 다 받으며 궤도로 옮겨지는 기체는, 프레임마다 그때의 위치와 속도로 궤도를 다시 정해도,
몇 프레임이 지나든 처음의 궤도에서 그 시각의 위치와 속도로 있다. 자전 좌표계를 쓰면 `w`가 자전 각속도이고, 쓰지 않으면 0이다. -/
theorem «R11-R13» : ∀ (mu w start : ℝ) (dt : ℕ → ℝ) (orbit : ℝ → State ℝ) (n : ℕ)
    (s later : ℕ → State ℝ), (∀ i, 0 ≤ dt i) →
    FreeFallOn mu (Set.Icc start (frameTime start dt n)) orbit →
    (∀ t ∈ Set.Icc start (frameTime start dt n), (orbit t).r.norm ≠ 0) →
    s 0 = (orbit start).inRotatingFrame w start →
    (∀ i < n, IsLaterOnOrbit mu w (frameTime start dt i) (dt i) (s i) (later i)) →
    (∀ i < n, s (i + 1) = carriedStep (fallShare none) (dt i) (later i) zeroVector (s i)) →
    s n = (orbit (frameTime start dt n)).inRotatingFrame w (frameTime start dt n) := by
  intro mu w start dt orbit n s later hdt free far first hlater step
  have full : fallShare (α := ℝ) none = 1 := by simp [fallShare, num_nat]
  rw [full] at step
  exact carried_stays_on_orbit hdt free far first hlater step

/-- `R11-R16`: 최근 10프레임의 속도가 같으면 공력에 쓰는 속도는 그 속도와 같다. -/
theorem «R11-R16» : ∀ (velocity : ℕ → V3 ℝ) (frame : ℕ) (v : V3 ℝ), 9 ≤ frame →
    (∀ ago < 10, velocity (frame - ago) = v) → airflowVelocity velocity frame = v :=
  fun _ _ v h hv => airflowVelocity_const h v hv

/-- `R11-R17`: 최근 10프레임 동안 가속도와 프레임 시간이 바뀌지 않으면, 공력에 쓰는 속도는 지금 속도에서 4.5 × 프레임 시간 ×
가속도를 뺀 것이다. -/
theorem «R11-R17» : ∀ (velocity : ℕ → V3 ℝ) (frame : ℕ) (dt : ℝ) (a : V3 ℝ), 9 ≤ frame →
    (∀ ago < 9, velocity (frame - ago) = velocity (frame - (ago + 1)) + dt • a) →
    airflowVelocity velocity frame = velocity frame - (9 / 2 * dt) • a :=
  fun _ _ dt a h hv => airflowVelocity_accelerating h dt a hv

/-- `R11-R18`: 힘과, 위치에 따라 바뀌는 중력을 받는 동안의 속도 변화는, 힘이 주는 가속도를 시간에 따라 더한 것과 지나는 자리의
중력가속도를 시간에 따라 더한 것의 합이다. -/
theorem «R11-R18» : ∀ (mu t0 t1 : ℝ) (thrust : ℝ → V3 ℝ) (path : ℝ → State ℝ), t0 ≤ t1 →
    MovesOn (Set.Icc t0 t1) (poweredAcceleration mu thrust) path →
    (∀ t ∈ Set.Icc t0 t1, (path t).r.norm ≠ 0) → IsIntegrable thrust t0 t1 →
    (path t1).v = (path t0).v + integral thrust t0 t1 +
      integral (fun t => gravity mu (path t).r) t0 t1 :=
  fun _ _ _ _ _ ht h far hthrust => powered_velocity ht h far hthrust

/-- `R11-R19`: 같은 동안 단위 질량당 궤도 에너지의 변화는, 힘이 주는 가속도와 속도의 내적을 시간에 따라 더한 것이다. -/
theorem «R11-R19» : ∀ (mu t0 t1 : ℝ) (thrust : ℝ → V3 ℝ) (path : ℝ → State ℝ), t0 ≤ t1 →
    MovesOn (Set.Icc t0 t1) (poweredAcceleration mu thrust) path →
    (∀ t ∈ Set.Icc t0 t1, (path t).r.norm ≠ 0) → IsIntegrable thrust t0 t1 →
    energy mu (path t1) = energy mu (path t0) + ∫ t in t0..t1, (thrust t).dot (path t).v :=
  fun _ _ _ _ _ ht h far hthrust => powered_energy ht h far hthrust

/-- `R11-R20`: 지나는 자리의 중력가속도가 정한 값 `g`와 `bound` 이하로만 다르면, 같은 위치와 속도에서 시작해 균일한 중력 `g`와
같은 힘을 받은 움직임과, 속도는 `bound` × 지난 시간, 위치는 `bound` × 지난 시간² / 2 이하로만 다르다. -/
theorem «R11-R20» : ∀ (mu t0 t1 bound : ℝ) (g : V3 ℝ) (thrust : ℝ → V3 ℝ)
    (path uniform : ℝ → State ℝ),
    MovesOn (Set.Icc t0 t1) (poweredAcceleration mu thrust) path →
    MovesOn (Set.Icc t0 t1) (fun t _ => g + thrust t) uniform → path t0 = uniform t0 →
    (∀ t ∈ Set.Icc t0 t1, (gravity mu (path t).r - g).norm ≤ bound) →
    ∀ t ∈ Set.Icc t0 t1, ((path t).v - (uniform t).v).norm ≤ bound * (t - t0) ∧
      ((path t).r - (uniform t).r).norm ≤ bound * (t - t0) * (t - t0) / 2 :=
  fun _ _ _ _ _ _ _ _ h hu start near => powered_near_uniform h hu start near

/-- `R11-R21`: 중력과 힘을 받는 기체의 수직 속도가 바뀌는 빠르기는 (힘의 위쪽 성분 + 질량 × 수평 속도² / 천체 중심에서의 거리 −
무게) / 질량이고, 힘의 위쪽 성분과 질량 × 수평 속도² / 거리의 합이 무게와 같을 때, 그리고 그때만 0이다. -/
theorem «R11-R21» : ∀ (mu : ℝ) (S : Set ℝ) (mass : ℝ → ℝ) (force : ℝ → V3 ℝ)
    (path : ℝ → State ℝ),
    MovesOn S (fun t s => MotionModel.acceleration (gravity mu s.r) (mass t) (force t)) path →
    ∀ t ∈ S, 0 < mass t → (path t).r.norm ≠ 0 →
    let lift := upward (path t).r (force t) +
      mass t * horizontalSpeedSquared (path t) / (path t).r.norm
    let rate := (lift - weight mu (mass t) (path t).r) / mass t
    HasDerivWithinAt (fun u => verticalSpeed (path u)) rate S t ∧
      (rate = 0 ↔ lift = weight mu (mass t) (path t).r) :=
  fun _ _ _ _ _ h _ ht hmass far =>
    ⟨verticalSpeed_deriv h ht hmass far, level_iff hmass _ _⟩

/-- `R11-R26`: 자전 좌표계를 쓰는 동안 앞 프레임 뒤에 화면이 그려지지 않은 프레임 `n`에, 자전축에서의 거리의 제곱 ×
2(1 − cos(자전 각속도 × 프레임 시간))이 10⁻¹⁰ m² 이상이면, 그 프레임과 그 뒤 다섯 프레임에는 궤도로 옮기지 않는다. -/
theorem «R11-R26» : ∀ (check : ℕ → OrbitCheck ℝ) (w dt : ℝ) (n : ℕ),
    (check n).recomputed = recomputedState true false w dt (check n).now →
    1 / 10 ^ 10 ≤ 2 * (1 - Real.cos (w * dt)) *
      ((check n).now.r.x * (check n).now.r.x + (check n).now.r.y * (check n).now.r.y) →
    (check n).isEligible = true →
    ∀ later ≤ 5, (carryDecisions check (n + later)).1 = false :=
  fun _ _ _ _ again far eligible _ h =>
    not_carried_after (decide_of_undrawn again far eligible) h
