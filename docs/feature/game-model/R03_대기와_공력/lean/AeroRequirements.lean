/-
R03 대기와 공력 — 요구사항 ID 이름의 정리.

이 정리들이 증명하는 것은 `AeroModel`에 Lean으로 쓴 게임 모델의 성질이다. 게임이 그 모델대로 움직인다는 것은
증명하지 않는다.

다른 스펙은 이 모듈을 import하지 않는다. 영역이 달라도 요구사항 ID가 같을 수 있어 이름이 겹친다. 같은 정리가
`AeroModel`에 요구사항 ID가 아닌 이름으로 있다.
-/
import AeroModel

open OrbitModel AeroModel

/-- `R03-R3`: 고도가 대기 상한 이상이면 기압, 밀도, 동압이 0이다. -/
theorem «R03-R3» : ∀ (a : Atmosphere ℝ) (altitude offset speed : ℝ), a.top ≤ altitude →
    a.pressure altitude = 0 ∧ a.density altitude offset = 0 ∧
      dynamicPressure (a.density altitude offset) speed = 0 :=
  no_air_above_top

/-- `R03-R7`: 노드에 붙은 부품들이 가린 뒤 면마다 남는 넓이는 원래 넓이에서 가리는 넓이를 뺀 값과 0 가운데 큰
것이고, 원래 넓이보다 크지 않다. -/
theorem «R03-R7» : ∀ (faces : Faces ℝ) (contacts : List (Contact ℝ)) (side : Side),
    (coverFaces faces contacts side).area = max 0 ((faces side).area - coveredArea contacts side) ∧
      (0 ≤ (faces side).area → (∀ c ∈ contacts, 0 ≤ c.area) →
        0 ≤ (coverFaces faces contacts side).area ∧
          (coverFaces faces contacts side).area ≤ (faces side).area) :=
  fun faces contacts side => ⟨covered_area faces contacts side, covered_area_bounds faces contacts side⟩

/-- `R03-R8`: 부품은, 같은 기체의 어떤 화물칸이 자신과 이어진 칸까지 모두 닫혀 있고 그 부품을 안에 담을 때만
가려진다. -/
theorem «R03-R8» : ∀ bays : List (CargoBay ℝ × Cargo ℝ),
    isShielded bays = true ↔ ∃ entry ∈ bays, entry.2.isSameVessel = true ∧
      entry.1.closure.IsSealed ∧ (∀ c ∈ entry.1.connected, c.IsSealed) ∧
      entry.1.Holds entry.2 :=
  shielded_iff

/-- `R03-R9`: 가려진 부품은 공기에서 힘을 받지 않는다. -/
theorem «R03-R9» : ∀ (part : VesselPart ℝ) (air : Air ℝ) (velocity : V3 ℝ),
    part.isShielded = true → part.force air velocity = zeroVector :=
  shielded_force

/-- `R03-R13`: 몸통 양력은 그것을 끄는 양력 모듈이 없고, 지정한 노드에 붙은 부품에 양보하는 부품이면 그 붙은 부품이
양력을 내지 않을 때만 생긴다. -/
theorem «R03-R13» : ∀ body : BodyLift ℝ,
    (body.isActive = true ↔ (∀ disables ∈ body.disablingModules, disables = false) ∧
      ¬(body.yieldsToAttached = true ∧ body.isAttachedLifting = true)) ∧
    (body.isActive = false → ∀ (curves : LiftCurves ℝ) (pressure mach : ℝ) (faces : Faces ℝ)
      (flow : V3 ℝ), bodyLiftForce curves pressure mach body faces flow = zeroVector) :=
  fun body => ⟨bodyLift_isActive body,
    fun h curves pressure mach faces flow => no_bodyLift curves pressure mach body faces flow h⟩

/-- `R03-R16`: 모든 부품이 같은 속도로 움직이면 여섯 면 항력의 합은 동압, 밀도·속도 보정, 공통 배수, 항력 면적의 합을
곱한 크기이고 진행 방향의 반대쪽이다. -/
theorem «R03-R16» : ∀ (air : Air ℝ) (parts : List (VesselPart ℝ)) (velocity : V3 ℝ),
    vesselFaceDrag air (parts.map fun part => (part, velocity)) =
      (-(dynamicPressure air.density velocity.norm * air.densitySpeedFactor * dragScale *
        (parts.map fun part => part.exposedDragArea air.mach velocity).sum)) • unit velocity :=
  face_drag_together

/-- `R03-R17`: 돌지 않는 기체의 모든 부품은 질량 중심과 같은 속도로 움직이고, 도는 기체에서 부품의 동압이 질량 중심
속도의 동압과 다른 만큼은 회전이 더하는 속도로 정해진다. -/
theorem «R03-R17» : ∀ (density : ℝ) (velocity spin offset : V3 ℝ),
    velocityAt velocity ⟨0, 0, 0⟩ offset = velocity ∧
    dynamicPressure density (velocityAt velocity spin offset).norm =
      dynamicPressure density velocity.norm + 5 / 10000 * density *
        (2 * velocity.dot (spin.cross offset) + (spin.cross offset).dot (spin.cross offset)) :=
  fun density velocity spin offset =>
    ⟨velocity_without_spin velocity offset, pressure_with_spin density velocity spin offset⟩

/-- `R03-R19`: 마하수와 밀도·속도 보정이 속력에 따라 바뀌지 않으면, 수평 비행 속도는 무게를 밀도의 절반과 동압당
양력으로 나눈 값의 제곱근 하나뿐이다. -/
theorem «R03-R19» : ∀ (air : Air ℝ) (parts : List (VesselPart ℝ)) (heading : ℝ → V3 ℝ)
    (weight angle speed : ℝ), (heading angle).norm = 1 → 0 < air.density → 0 < weight →
    0 < liftPerPressure air parts heading angle →
    (IsLevelSpeed (liftInFixedAir air parts heading) weight angle speed ↔
      speed = Real.sqrt (weight /
        (5 / 10000 * air.density * liftPerPressure air parts heading angle))) :=
  level_speed

/-- `R03-R20`: 마하수와 밀도·속도 보정이 속력에 따라 바뀌지 않으면, 실속 속도는 받음각 범위 안에서 동압당 양력이 가장
큰 받음각의 수평 비행 속도다. -/
theorem «R03-R20» : ∀ (air : Air ℝ) (parts : List (VesselPart ℝ)) (heading : ℝ → V3 ℝ)
    (weight : ℝ) (angles : Set ℝ) (best : ℝ), (∀ angle ∈ angles, (heading angle).norm = 1) →
    0 < air.density → 0 < weight → best ∈ angles → 0 < liftPerPressure air parts heading best →
    (∀ angle ∈ angles,
      liftPerPressure air parts heading angle ≤ liftPerPressure air parts heading best) →
    IsStallSpeed (liftInFixedAir air parts heading) weight angles
      (Real.sqrt (weight / (5 / 10000 * air.density * liftPerPressure air parts heading best))) :=
  stall_speed

/-- `R03-R21`: 공기의 힘이 무게를 그대로 받치며 내려가는 기체가 내려간 거리마다 나아간 거리는 활공비다. -/
theorem «R03-R21» : ∀ (force velocity : V3 ℝ) (weight : ℝ), 0 < weight →
    force = ⟨0, 0, weight⟩ → velocity.z < 0 →
    horizontalSpeed velocity / -velocity.z = glideRatio force velocity :=
  glide_distance
