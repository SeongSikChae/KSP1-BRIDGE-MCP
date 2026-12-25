/-
R01 중력·궤도·영향권 전환 — 요구사항 ID 이름의 정리.

이 정리들이 증명하는 것은 `OrbitModel`에 Lean으로 쓴 게임 모델의 성질이다. 게임이 그 모델대로 움직인다는 것은
증명하지 않는다.

다른 스펙은 이 모듈을 import하지 않는다. 영역이 달라도 요구사항 ID가 같을 수 있어 이름이 겹친다. 같은 정리가
`OrbitModel`에 요구사항 ID가 아닌 이름으로 있다.
-/
import OrbitModel

open OrbitModel

/-- `R01-R1`: 중력 가속도의 크기는 μ를 거리의 제곱으로 나눈 값이고 방향은 천체 중심 쪽이다. -/
theorem «R01-R1» : ∀ (mu : ℝ) (r : V3 ℝ), 0 ≤ mu → r.norm ≠ 0 →
    (gravity mu r).norm = mu / (r.norm * r.norm) ∧
      ∃ c : ℝ, 0 ≤ c ∧ gravity mu r = (-c) • r :=
  gravity_inverse_square

/-- `R01-R3`: 시간 구간 `S` 동안 중력만 받으면 그동안 단위 질량의 궤도 에너지는 변하지 않는다. -/
theorem «R01-R3» : ∀ (mu : ℝ) (S : Set ℝ) (path : ℝ → State ℝ), S.OrdConnected →
    FreeFallOn mu S path → (∀ t ∈ S, (path t).r.norm ≠ 0) →
    ∀ t ∈ S, ∀ u ∈ S, energy mu (path t) = energy mu (path u) :=
  fun _ _ _ hS h hr _ ht _ hu => h.energy_eq hS hr ht hu

/-- `R01-R4`: 관성 좌표계에서 시각의 집합 `S` 동안 중력만 받는 움직임을 자전 좌표계에서 보면, 그동안 위치의 미분은
자전 좌표계 속도이고 그 속도의 미분은 중력·코리올리·원심 가속도의 합이다. -/
theorem «R01-R4» : ∀ (mu w : ℝ) (S : Set ℝ) (path : ℝ → State ℝ), FreeFallOn mu S path → ∀ t ∈ S,
    V3.HasDerivOn S (fun u => ((path u).inRotatingFrame w u).r) ((path t).inRotatingFrame w t).v t ∧
    V3.HasDerivOn S (fun u => ((path u).inRotatingFrame w u).v)
      (rotatingAcceleration mu ⟨0, 0, w⟩ ((path t).inRotatingFrame w t)) t :=
  fun _ w _ _ h _ ht => h.inRotatingFrame w ht

/-- `R01-R5`: 타원과 쌍곡선 궤도에서 시각마다 근점 이각이 하나뿐이고, 그 시각의 위치와 속도는 그 이각의 것이다. -/
theorem «R01-R5» : ∀ (mu : ℝ) (el : Elements ℝ) (t : ℝ),
    (el.IsEllipse → ∃ E, ellipseMeanAnomaly el.eccentricity E = el.meanAnomalyAt mu t ∧
      (∀ E', ellipseMeanAnomaly el.eccentricity E' = el.meanAnomalyAt mu t → E' = E) ∧
      el.ellipseAt mu t = el.ellipseState mu E) ∧
    (el.IsHyperbola → ∃ H, hyperbolaMeanAnomaly el.eccentricity H = el.meanAnomalyAt mu t ∧
      (∀ H', hyperbolaMeanAnomaly el.eccentricity H' = el.meanAnomalyAt mu t → H' = H) ∧
      el.hyperbolaAt mu t = el.hyperbolaState mu H) :=
  fun mu _ t => ⟨fun h => h.unique_anomaly mu t, fun h => h.unique_anomaly mu t⟩

/-- `R01-R6`: 타원 궤도의 위치와 속도는 중력만 받는 움직임이다. -/
theorem «R01-R6» : ∀ (mu : ℝ) (el : Elements ℝ), 0 < mu → el.IsEllipse →
    FreeFall mu (el.ellipseAt mu) :=
  fun _ _ hmu h => h.freeFall hmu

/-- `R01-R7`: 쌍곡선 궤도의 위치와 속도는 중력만 받는 움직임이다. -/
theorem «R01-R7» : ∀ (mu : ℝ) (el : Elements ℝ), 0 < mu → el.IsHyperbola →
    FreeFall mu (el.hyperbolaAt mu) :=
  fun _ _ hmu h => h.freeFall hmu

/-- `R01-R9`: 기체가 속한 천체는 기체를 영향권 안에 둔 자식만 따라 내려가 닿고, 기체를 영향권 안에 둔 자식이 더
없는 천체다. -/
theorem «R01-R9» : ∀ (top : BodyTree) (p : V3 ℝ), BodyTree.Reaches p top (top.dominant p) ∧
    ∀ child ∈ (top.dominant p).children, ¬ child.Contains p :=
  BodyTree.dominant_innermost

/-- `R01-R10`: 기준 천체를 자식으로 바꾸거나 모천체로 바꿔도 모천체에서 본 위치와 속도는 그대로다. -/
theorem «R01-R10» : ∀ s child : State ℝ,
    (s.toChild child).toParent child = s ∧ (s.toParent child).toChild child = s :=
  fun s child => ⟨s.toParent_toChild child, s.toChild_toParent child⟩

/-- `R01-R12`: 게임이 낸 최근접 거리가 어느 시각의 실제 거리이면, 만남으로 판정한 기체는 천체와의 거리가 영향권
반지름보다 작은 시각이 있다. -/
theorem «R01-R12» : ∀ (a : Approach) (vessel body : ℝ → State ℝ),
    (∀ d ∈ a.closest, ∃ t, d = ((vessel t).r - (body t).r).norm) → a.IsEncounter →
    ∃ t, ((vessel t).r - (body t).r).norm < a.soi :=
  fun _ vessel body closest h => h.enters_soi vessel body closest

/-- `R01-R13`: 만남이 없는 구간의 끝을 탈출로 판정하는 것은, 기준 천체의 영향권 반지름보다 먼 곳을 지나는 시각이
궤도에 있을 때이고 그때뿐이다. 영향권에 끝이 없는 천체에서는 탈출로 판정하지 않는다. -/
theorem «R01-R13» : ∀ (mu : ℝ) (el : Elements ℝ) (hit : Prop), 0 < mu → ¬ hit →
    (∀ soi : ℝ,
      (el.IsEllipse →
        (patchEnd hit (some soi) el = .escape ↔ ∃ t, soi < (el.ellipseAt mu t).r.norm)) ∧
      (el.IsHyperbola →
        (patchEnd hit (some soi) el = .escape ↔ ∃ t, soi < (el.hyperbolaAt mu t).r.norm))) ∧
    patchEnd hit none el = .final :=
  fun _ _ _ hmu noHit =>
    ⟨fun soi => ⟨fun h => patchEnd_escape_iff_ellipse h hmu noHit soi,
      fun h => patchEnd_escape_iff_hyperbola h hmu noHit soi⟩, by simp [patchEnd, noHit]⟩

/-- `R01-R14`: 목표가 전이 위상각만큼 앞서 있을 때 떠나면, 반 타원을 가는 동안 목표가 돈 각을 더해 π가 된다. -/
theorem «R01-R14» : ∀ mu r1 r2 : ℝ, 0 < mu → 0 < r1 → 0 < r2 →
    transferPhaseAngle r1 r2 + meanMotion mu r2 * transferTime mu r1 r2 = Real.pi :=
  fun _ _ _ => transfer_meets_target

/-- `R01-R15`: 원 궤도 반지름에서 탈출 속력을 가진 기체의 에너지는, 영향권 경계에서 정한 속력을 가진 기체의
에너지와 같다. -/
theorem «R01-R15» : ∀ mu r0 soi boundarySpeed : ℝ, 0 < mu → 0 < r0 → r0 ≤ soi →
    ejectionSpeed mu (Real.sqrt (mu / r0)) soi boundarySpeed ^ 2 / 2 - mu / r0 =
      boundarySpeed ^ 2 / 2 - mu / soi :=
  fun _ _ _ boundarySpeed hmu h0 hs => ejection_energy hmu h0 hs boundarySpeed

/-- `R01-R16`: 노드는 위치를 그대로 두고 속도에 Δv를 더하며, 에너지를 `v·Δv + Δv²/2`만큼 바꾼다. -/
theorem «R01-R16» : ∀ (mu : ℝ) (s : State ℝ) (dv : V3 ℝ),
    (s.impulse dv).r = s.r ∧ (s.impulse dv).v = s.v + dv ∧
      energy mu (s.impulse dv) - energy mu s = s.v.dot dv + dv.dot dv / 2 :=
  fun mu s dv => ⟨rfl, rfl, impulse_energy mu s dv⟩

/-- `R01-R17`: 균일 중력에서 일정한 가속도로 낸 연소는 끝난 뒤 속도가 노드와 같고, 위치는 노드 시각에서 연소
가운데 시각을 뺀 시간에 Δv를 곱한 만큼 다르다. -/
theorem «R01-R17» : ∀ (g : V3 ℝ) (s : State ℝ) (t0 node start duration : ℝ) (dv : V3 ℝ) (t : ℝ),
    0 < duration →
    (burnPath g s t0 start duration dv t).v = (nodePath g s t0 node dv t).v ∧
    (burnPath g s t0 start duration dv t).r - (nodePath g s t0 node dv t).r =
      (node - (start + duration / 2)) • dv :=
  fun g s t0 node start _ dv t hd => burn_offset g s t0 node start hd dv t

/-- `R01-R26`: 끝이 있는 시간 범위에서 두 물체가 모두 중력만 받으면 그 범위에 실제 최근접 시각이 있다. -/
theorem «R01-R26» : ∀ (mu start stop : ℝ) (a b : ℝ → State ℝ), start ≤ stop →
    FreeFallOn mu (Set.Icc start stop) a → FreeFallOn mu (Set.Icc start stop) b →
    ∃ t, IsClosestTime a b start stop t :=
  fun _ _ _ _ _ h ha hb => exists_isClosestTime h ha hb

/-- `R01-R27`: 실제 최근접 시각이 시간 범위의 양 끝이 아니면 그 시각의 상대 위치와 상대 속도의 내적은 0이다. -/
theorem «R01-R27» : ∀ (mu start stop t : ℝ) (a b : ℝ → State ℝ),
    FreeFallOn mu (Set.Icc start stop) a → FreeFallOn mu (Set.Icc start stop) b →
    IsClosestTime a b start stop t → t ≠ start → t ≠ stop →
    ((a t).r - (b t).r).dot ((a t).v - (b t).v) = 0 :=
  fun _ _ _ _ _ _ ha hb h h1 h2 =>
    h.dot_eq_zero ha hb (lt_of_le_of_ne h.1.1 (Ne.symm h1)) (lt_of_le_of_ne h.1.2 h2)

/-- `R01-R29`: 두 기체가 게임이 표시에 쓰는 궤도를 그대로 가면, 게임이 기체 목표에 보이는 거리는, 보이는 시각을 담은 어느
시간 범위에서도 두 기체의 실제 최근접 거리보다 작지 않다. -/
theorem «R01-R29» : ∀ (m : TargetMarker) (start stop t : ℝ), m.shownTime ∈ Set.Icc start stop →
    IsClosestTime m.vesselPath m.targetPath start stop t →
    separation m.vesselPath m.targetPath t ≤ m.shownDistance :=
  fun m _ _ _ inRange h => m.closest_le_shownDistance inRange h

/-- `R01-R31`: 주기가 다른 두 타원 궤도에서 회합 주기가 지나면 두 평균 근점 이각의 차이가 꼭 2π 바뀐다. -/
theorem «R01-R31» : ∀ (mu : ℝ) (first second : Elements ℝ), 0 < mu → first.IsEllipse →
    second.IsEllipse → first.period mu ≠ second.period mu →
    ∃ T, synodicPeriod mu first second = some T ∧ ∀ t,
      (first.meanAnomalyAt mu (t + T) - second.meanAnomalyAt mu (t + T)) -
        (first.meanAnomalyAt mu t - second.meanAnomalyAt mu t) = 2 * Real.pi :=
  fun _ _ _ hmu h1 h2 hne => synodicPeriod_turns hmu h1 h2 hne

/-- `R01-R33`: 게임의 천체 최근접 탐색이 낸 거리는 어느 시각의 실제 거리이고, 그 시각을 담은 어느 시간 범위에서도 실제
최근접 거리보다 작지 않다. -/
theorem «R01-R33» : ∀ (q : ClosestSearch) (vessel body : ℝ → State ℝ) (s : SearchState)
    (reason : SearchEnd), ∀ d ∈ q.closest vessel body s reason,
    ∃ t, d = separation vessel body t ∧ ∀ start stop, t ∈ Set.Icc start stop →
      ∀ u, IsClosestTime vessel body start stop u → separation vessel body u ≤ d :=
  fun q vessel body s reason _ h => q.closest_spec vessel body s reason h

/-- `R01-R35`: 두 위치가 천체 중심을 지나는 한 직선 위에 있지 않으면, 게임의 람베르트 풀이가 낸 두 끝의 위치와 속도는
단위 질량의 궤도 에너지와 각운동량이 같다. `x`가 시간 식을 채우는지와 상관없으므로, 떠난 기체가 정한 시간에 닿는다는
뜻이 아니다. -/
theorem «R01-R35» : ∀ (p : Lambert ℝ) (x : ℝ), 0 ≤ p.mu →
    (p.departure.cross p.arrival).norm ≠ 0 →
    energy p.mu ⟨p.departure, p.departureVelocity x⟩ =
        energy p.mu ⟨p.arrival, p.arrivalVelocity x⟩ ∧
      p.departure.cross (p.departureVelocity x) = p.arrival.cross (p.arrivalVelocity x) :=
  fun p x hmu h => p.conserves hmu h x
