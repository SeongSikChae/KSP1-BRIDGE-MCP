/-
R10 결합과 분리 — 요구사항 ID 이름의 정리.

이 정리들이 증명하는 것은 `CouplingModel`에 Lean으로 쓴 게임 모델의 성질이다. 게임이 그 모델대로 움직인다는
것은 증명하지 않는다.

다른 스펙은 이 모듈을 import하지 않는다. 영역이 달라도 요구사항 ID가 같을 수 있어 이름이 겹친다. 여기의 정리는 `CouplingModel`에
요구사항 ID가 아닌 이름으로 있는 정리에서 증명한다.
-/
import CouplingModel

open OrbitModel AeroModel PropulsionModel AttitudeModel CouplingModel

/-- `R10-R6`: 도킹 포트, 보통 분리기, 떨어질 부품이 있는 방사형 분리기, 모든 방향 분리기가 주는 힘의 합은 0이고, 힘을 받기
앞뒤의 총운동량이 같다. -/
theorem «R10-R6» : ∀ s : Separation ℝ,
    ((∃ ejection forward own other, s = portRelease ejection forward own other) ∨
      (∃ (d : Decoupler ℝ) (own : _) (other : _), s = d.release own other) ∨
      (∃ (d : Decoupler ℝ) (own : _), s = d.radialRelease own true) ∨
      ∃ (d : Decoupler ℝ) (own : _) (children : _) (parent : _),
        s = d.omniRelease own children parent) →
    s.ownForce + s.otherForce = zeroVector ∧
      ∀ (dt : ℝ) (own : Side ℝ) (others : List (Side ℝ)), own.mass ≠ 0 →
        (∀ side ∈ others, side.mass ≠ 0) → others.length = s.others.length →
        totalMomentum (s.apply dt own others) = totalMomentum (own, others) := by
  intro s h
  have hs : s.IsBalanced := by
    rcases h with ⟨_, _, _, _, rfl⟩ | ⟨_, _, _, rfl⟩ | ⟨_, _, rfl⟩ | ⟨_, _, _, _, rfl⟩
    · exact portRelease_balanced _ _ _ _
    · exact release_balanced _ _ _
    · exact radialRelease_balanced _ _
    · exact omniRelease_balanced _ _ _ _
  exact ⟨hs, fun dt _ _ hown hothers hlength => momentum_apply hs dt hown hothers hlength⟩

/-- `R10-R7`: 한 쌍을 떼면 떼는 쪽에서 상대를 뺀 상대 속도가 떼는 쪽이 밀리는 방향으로, 한쪽이 받는 힘 × 프레임 시간 ×
질량 역수의 합만큼 늘어난다. -/
theorem «R10-R7» :
    (∀ (ejection dt : ℝ) (forward : V3 ℝ) (own other : PartPlace ℝ) (a b : Side ℝ),
      ∃ a' b', (portRelease ejection forward own other).apply dt a [b] = (a', [b']) ∧
        a'.velocity - b'.velocity = a.velocity - b.velocity +
          (ejection / 2 * dt * (1 / a.mass + 1 / b.mass)) • ((-1 : ℝ) • forward)) ∧
    (∀ (d : Decoupler ℝ) (dt : ℝ) (own other : PartPlace ℝ) (a b : Side ℝ),
      ∃ a' b', (d.release own (some other)).apply dt a [b] = (a', [b']) ∧
        a'.velocity - b'.velocity = a.velocity - b.velocity +
          (d.strength / 2 * dt * (1 / a.mass + 1 / b.mass)) • d.away own other) ∧
    ∀ (d : Decoupler ℝ) (dt : ℝ) (own : PartPlace ℝ) (a b : Side ℝ),
      ∃ a' b', (d.radialRelease own true).apply dt a [b] = (a', [b']) ∧
        a'.velocity - b'.velocity = a.velocity - b.velocity +
          (d.strength / 2 * dt * (1 / a.mass + 1 / b.mass)) • ((-1 : ℝ) • d.direction) := by
  have h (force dt a b : ℝ) :
      force * dt * (1 / a + 1 / b) = separationSpeed force dt a b := by
    rw [separationSpeed, num_nat 1, Nat.cast_one]
  simp only [h]
  exact ⟨portRelease_relative, release_relative, radialRelease_relative⟩

/-- `R10-R8`: 벌어지는 속도는 4 × 한쪽이 받는 힘 × 프레임 시간 / 질량의 합 이상이다. -/
theorem «R10-R8» : ∀ force dt mass₁ mass₂ : ℝ, 0 ≤ force → 0 ≤ dt → 0 < mass₁ → 0 < mass₂ →
    4 * force * dt / (mass₁ + mass₂) ≤ separationSpeed force dt mass₁ mass₂ :=
  fun _ _ _ _ hf ht h₁ h₂ => separationSpeed_ge hf ht h₁ h₂

/-- `R10-R9`: 어느 쪽의 질량이 커져도 벌어지는 속도는 늘지 않는다. -/
theorem «R10-R9» : ∀ force dt mass₁ mass₂ mass₁' mass₂' : ℝ, 0 ≤ force → 0 ≤ dt →
    0 < mass₁ → 0 < mass₂ → mass₁ ≤ mass₁' → mass₂ ≤ mass₂' →
    separationSpeed force dt mass₁' mass₂' ≤ separationSpeed force dt mass₁ mass₂ :=
  fun _ _ _ _ _ _ hf ht h₁ h₂ h₁' h₂' => separationSpeed_antitone hf ht h₁ h₂ h₁' h₂'

/-- `R10-R11`: 끄는 힘은 `acquireForce` × `acquireForceTweak`(%) / 200 / √0.05를 넘지 않는다. -/
theorem «R10-R11» : ∀ (s : PullSetting ℝ) (own other : NodeFrame ℝ),
    0 ≤ s.force → 0 ≤ s.percent →
    (pullToward s own other).push.force.norm ≤ s.force * (s.percent / 200) / √(1 / 20) :=
  fun s own other hf hp => share_eq s ▸ pull_force_le hf hp own other

/-- `R10-R12`: 두 포트의 끄는 세기가 모두 같으면 두 부품이 받는 힘의 합과, 어느 점 둘레로 보아도 회전력의 합이 0이다. -/
theorem «R10-R12» : ∀ (s : PullSetting ℝ) (own other : NodeFrame ℝ) (center : V3 ℝ),
    (pullToward s own other).push.force + (pullToward s other own).push.force = zeroVector ∧
      (pullToward s own other).torque center + (pullToward s other own).torque center =
        zeroVector :=
  pull_balanced

/-- `R10-R13`: 두 포트의 `acquireForce` × `acquireForceTweak`가 다르고 노드가 떨어져 있으면 두 부품이 받는 힘의 합은 0이
아니다. -/
theorem «R10-R13» : ∀ (s t : PullSetting ℝ) (own other : NodeFrame ℝ),
    s.force * s.percent ≠ t.force * t.percent → other.place - own.place ≠ zeroVector →
    (pullToward s own other).push.force + (pullToward t other own).push.force ≠ zeroVector :=
  fun _ _ _ _ hs hgap => pull_unbalanced hs hgap

/-- `R10-R16`: 회전의 한계가 −1보다 작으면 두 노드가 닿았는지는 거리와 앞쪽 방향으로만 정해진다. -/
theorem «R10-R16» : ∀ (limit : ContactLimit ℝ) (snapStep : Option ℝ) (own other : NodeFrame ℝ),
    limit.rollDot < -1 → own.up.dot own.up = 1 → other.up.dot other.up = 1 →
    (isContact limit snapStep own other = true ↔
      (own.place - other.place).dot (own.place - other.place) < limit.range * limit.range ∧
        limit.forwardDot < own.forward.dot ((-1 : ℝ) • other.forward)) :=
  fun _ snapStep _ _ h hown hother => isContact_of_rollDot_lt h snapStep hown hother

/-- `R10-R17`: 뗀 두 포트는 두 노드의 거리가 어느 한 포트의 다시 붙을 수 있는 거리를 한 번도 넘지 않은 동안 서로 끌기를
시작하지도 붙지도 않는다. -/
theorem «R10-R17» : ∀ (own other : ℕ → DockingPort ℝ) (ownStays otherStays : ℕ → Bool),
    (own 0).phase = .disengaged → (other 0).phase = .disengaged →
    (∀ n, (own (n + 1)).phase = (own n).nextPhase (other n) (ownStays n)) →
    (∀ n, (other (n + 1)).phase = (other n).nextPhase (own n) (otherStays n)) →
    ∀ n, (∀ k < n, ((other k).node.place - (own k).node.place).dot
        ((other k).node.place - (own k).node.place) ≤
          (own k).reengageDistance * (own k).reengageDistance) →
      ((own n).startsPull (other n) = false ∧ (other n).startsPull (own n) = false) ∧
        ∀ isSameVessel, (own n).captures (other n) isSameVessel = false ∧
          (other n).captures (own n) isSameVessel = false :=
  fun _ _ _ _ hown hother ownNext otherNext _ h =>
    no_pull_before_reengage hown hother ownNext otherNext h

/-- `R10-R18`: 거리 `gap`에서 곧게 일정한 속도로 벌어지는 두 노드는 (다시 붙을 수 있는 거리 − `gap`) / 속도가 지난 뒤에,
그리고 그때만 그 거리를 넘는다. -/
theorem «R10-R18» : ∀ (limit gap speed time : ℝ) (direction : V3 ℝ),
    0 ≤ limit → 0 ≤ gap → 0 < speed → 0 ≤ time → direction.dot direction = 1 →
    (isBeyond limit ((gap + speed * time) • direction) = true ↔ (limit - gap) / speed < time) :=
  fun _ _ _ _ _ hl hg hs ht hd => isBeyond_iff_reengageTime hl hg hs ht hd

/-- `R10-R20`: 붙기 앞뒤의 총운동량이 같다. -/
theorem «R10-R20» : ∀ a b : Side ℝ, 0 < a.mass → 0 < b.mass →
    (merged a b).momentum = a.momentum + b.momentum :=
  fun _ _ ha hb => merged_momentum (add_pos ha hb).ne'

/-- `R10-R21`: 붙으며 줄어드는 운동 에너지는 ½ × 환산 질량 × 상대 속도의 제곱이다. -/
theorem «R10-R21» : ∀ a b : Side ℝ, 0 < a.mass → 0 < b.mass →
    a.kineticEnergy + b.kineticEnergy - (merged a b).kineticEnergy =
      a.mass * b.mass / (a.mass + b.mass) *
        (a.velocity - b.velocity).dot (a.velocity - b.velocity) / 2 :=
  fun _ _ ha hb => merged_energy (add_pos ha hb).ne'

/-- `R10-R22`: 붙은 뒤의 속도는 두 속도를 잇는 선분 위, 두 끝 사이에 있다. -/
theorem «R10-R22» : ∀ a b : Side ℝ, 0 < a.mass → 0 < b.mass →
    ∃ t : ℝ, 0 < t ∧ t < 1 ∧
      (merged a b).velocity = a.velocity + t • (b.velocity - a.velocity) :=
  fun _ _ ha hb => merged_between ha hb

/-- `R10-R28`: 떨어진 페어링 조각의 질량의 합은 부품이 잃는 질량과 같고, 한 바퀴를 나눈 조각이면 나누지 않은 옆면의 질량과도
같다. -/
theorem «R10-R28» : ∀ (f : Fairing ℝ) (m : FairingMotion ℝ),
    ((f.jettison m).map (·.mass)).sum = f.shellMass ∧
      ∀ startRadius endRadius height : ℝ,
        (∀ p ∈ f.panels, p.startRadius = startRadius ∧ p.endRadius = endRadius ∧
          p.height = height) → (f.panels.map (·.sweep)).sum = 360 →
        f.shellMass = ringArea startRadius endRadius height * f.unitAreaMass :=
  fun f m => ⟨jettison_mass f m, fun _ _ _ hp hs => panels_mass f hp hs⟩

/-- `R10-R29`: 조개 모양으로 떨어진 조각의 속도 변화는 조각의 질량과 무관하게 `ejectionForce` × 프레임 시간이다. -/
theorem «R10-R29» : ∀ (f : Fairing ℝ) (m : FairingMotion ℝ) (dt : ℝ), f.isClamshell = true →
    ∀ fragment ∈ f.jettison m, fragment.mass ≠ 0 →
      velocityChange dt fragment.mass fragment.push.force =
        (f.ejection * dt) • f.outward fragment.push.place :=
  fun _ m dt hf _ h hm => clamshell_velocityChange hf m dt h hm

/-- `R10-R31`: 떨어진 엔진 덮개와 부품이 받는 힘의 합은 0이다. -/
theorem «R10-R31» : ∀ (s : EngineShroud ℝ) (part : PartPlace ℝ) (m : ShroudMotion ℝ),
    (s.jettison part m).1.push.force + (s.jettison part m).2.force = zeroVector :=
  shroud_balanced

/-- `R10-R32`: 발사 고정대를 놓아도 기체와 고정대의 속도가 놓기 전과 같고, 질량의 합도 같다. -/
theorem «R10-R32» : ∀ (clampMass : ℝ) (whole : Side ℝ),
    (releaseClamp clampMass whole).1.velocity = whole.velocity ∧
      (releaseClamp clampMass whole).2.velocity = whole.velocity ∧
      (releaseClamp clampMass whole).1.mass + (releaseClamp clampMass whole).2.mass =
        whole.mass :=
  releaseClamp_same
