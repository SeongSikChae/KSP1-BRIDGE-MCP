module

public import Mathlib.Tactic
public import AeroModel.Performance
public import AeroModel.Shield

/-! 다른 증명이 가져다 쓰는 정리. 요구사항 ID 이름의 정리는 `AeroRequirements`에 있다. -/

@[expose] public section

namespace AeroModel

open OrbitModel

/-! ## `ℝ`에서 본 연산 -/

private theorem num_zero : @OfNat.ofNat ℝ 0 (wholeLiteral 0) = (0 : ℝ) := Nat.cast_zero
private theorem num_one : @OfNat.ofNat ℝ 1 (wholeLiteral 1) = (1 : ℝ) := Nat.cast_one

private theorem lt_iff (a b : ℝ) : OrderedNum.lt a b = true ↔ a < b := by simp [OrderedNum.lt]
private theorem not_lt_iff (a b : ℝ) : OrderedNum.lt a b = false ↔ b ≤ a := by
  simp [OrderedNum.lt]
private theorem isSame_iff (a b : ℝ) : isSame a b = true ↔ a = b := by
  unfold isSame
  rw [Bool.and_eq_true, Bool.not_eq_true', Bool.not_eq_true', not_lt_iff, not_lt_iff,
    le_antisymm_iff, and_comm]
private theorem greatest_eq (a b : ℝ) : greatest a b = max a b := by
  unfold greatest
  simp only [lt_iff]
  split_ifs with h
  · exact (max_eq_right h.le).symm
  · exact (max_eq_left (not_lt.1 h)).symm

@[simp] private theorem add_x (a b : V3 ℝ) : (a + b).x = a.x + b.x := rfl
@[simp] private theorem add_y (a b : V3 ℝ) : (a + b).y = a.y + b.y := rfl
@[simp] private theorem add_z (a b : V3 ℝ) : (a + b).z = a.z + b.z := rfl
@[simp] private theorem sub_x (a b : V3 ℝ) : (a - b).x = a.x - b.x := rfl
@[simp] private theorem sub_y (a b : V3 ℝ) : (a - b).y = a.y - b.y := rfl
@[simp] private theorem sub_z (a b : V3 ℝ) : (a - b).z = a.z - b.z := rfl
@[simp] private theorem smul_x (c : ℝ) (b : V3 ℝ) : (c • b).x = c * b.x := rfl
@[simp] private theorem smul_y (c : ℝ) (b : V3 ℝ) : (c • b).y = c * b.y := rfl
@[simp] private theorem smul_z (c : ℝ) (b : V3 ℝ) : (c • b).z = c * b.z := rfl
@[simp] private theorem zero_x : (zeroVector : V3 ℝ).x = 0 := num_zero
@[simp] private theorem zero_y : (zeroVector : V3 ℝ).y = 0 := num_zero
@[simp] private theorem zero_z : (zeroVector : V3 ℝ).z = 0 := num_zero

private theorem dot_eq (a b : V3 ℝ) : a.dot b = a.x * b.x + a.y * b.y + a.z * b.z := rfl

private theorem vec_ext {a b : V3 ℝ} (hx : a.x = b.x) (hy : a.y = b.y) (hz : a.z = b.z) :
    a = b := by
  cases a; cases b; simp_all

private theorem dot_self_nonneg (v : V3 ℝ) : 0 ≤ v.dot v := by
  rw [dot_eq]; nlinarith [mul_self_nonneg v.x, mul_self_nonneg v.y, mul_self_nonneg v.z]

private theorem norm_sq (v : V3 ℝ) : v.norm * v.norm = v.dot v :=
  Real.mul_self_sqrt (dot_self_nonneg v)

private theorem norm_smul {c : ℝ} (hc : 0 ≤ c) (v : V3 ℝ) : (c • v).norm = c * v.norm := by
  show Real.sqrt _ = c * Real.sqrt _
  have e : (c • v).dot (c • v) = c * c * v.dot v := by
    simp only [dot_eq, smul_x, smul_y, smul_z]; ring
  rw [e, Real.sqrt_mul (mul_self_nonneg c), Real.sqrt_mul_self hc]

private theorem unit_scaled {speed : ℝ} (hs : 0 < speed) {direction : V3 ℝ}
    (hd : direction.norm = 1) : unit (speed • direction) = direction := by
  have hn : (speed • direction).norm = speed := by rw [norm_smul hs.le, hd, mul_one]
  unfold unit
  simp only [hn, lt_iff, num_zero, num_one, hs, ite_true]
  apply vec_ext <;> simp <;> field_simp

private theorem unit_self {direction : V3 ℝ} (hd : direction.norm = 1) :
    unit direction = direction := by
  have h := unit_scaled one_pos hd
  have e : (1 : ℝ) • direction = direction := by apply vec_ext <;> simp
  rwa [e] at h

/-! ## 대기 -/

theorem no_air_above_top (a : Atmosphere ℝ) (altitude offset speed : ℝ) (h : a.top ≤ altitude) :
    a.pressure altitude = 0 ∧ a.density altitude offset = 0 ∧
      dynamicPressure (a.density altitude offset) speed = 0 := by
  have hp : a.pressure altitude = 0 := by
    unfold Atmosphere.pressure
    simp only [lt_iff, not_lt.2 h, ite_false]; exact num_zero
  have hd : a.density altitude offset = 0 := by
    unfold Atmosphere.density
    simp [hp, OrderedNum.lt, num_zero]
  refine ⟨hp, hd, ?_⟩
  simp [dynamicPressure, hd]

/-! ## 노드에 붙은 부품의 가림 -/

theorem covered_area (faces : Faces ℝ) (contacts : List (Contact ℝ)) (side : Side) :
    (coverFaces faces contacts side).area = max 0 ((faces side).area - coveredArea contacts side) := by
  unfold coverFaces Face.cover
  simp only [greatest_eq, num_zero, lt_iff]
  split_ifs with h
  · rfl
  · exact le_antisymm (le_max_left _ _) (not_lt.1 h)

private theorem clampUnit_nonneg (x : ℝ) : 0 ≤ clampUnit x := by
  unfold clampUnit; rw [greatest_eq, num_zero]; exact le_max_left _ _

theorem covered_area_nonneg (contacts : List (Contact ℝ)) (side : Side)
    (h : ∀ c ∈ contacts, 0 ≤ c.area) : 0 ≤ coveredArea contacts side := by
  induction contacts with
  | nil => exact num_zero.ge
  | cons c rest ih =>
    have hr := ih fun d hd => h d (List.mem_cons_of_mem _ hd)
    have hc := mul_nonneg (h c List.mem_cons_self) (clampUnit_nonneg (side.component c.direction))
    exact add_nonneg hc hr

theorem covered_area_bounds (faces : Faces ℝ) (contacts : List (Contact ℝ)) (side : Side)
    (hf : 0 ≤ (faces side).area) (hc : ∀ c ∈ contacts, 0 ≤ c.area) :
    0 ≤ (coverFaces faces contacts side).area ∧
      (coverFaces faces contacts side).area ≤ (faces side).area := by
  rw [covered_area]
  exact ⟨le_max_left _ _, max_le hf (sub_le_self _ (covered_area_nonneg contacts side hc))⟩

/-! ## 화물칸·서비스 베이·페어링 -/

/-- 덮개가 닫힌 자리에 멈춰 있고, 덮여야 하는 노드마다 작지 않은 노드가 마주 붙어 있다. -/
def Closure.IsSealed (c : Closure ℝ) : Prop :=
  ∃ door, c.door = some door ∧ door.position = door.closedPosition ∧ door.isMoving = false ∧
    ∀ n ∈ c.endNodes, ∃ size, n.facingSize = some size ∧ n.size ≤ size

/-- 칸 자신이 아닌 부품의 중심과 크기가 칸 안에 들고, 조회 중심과의 사이에 칸 벽이 없다. -/
def CargoBay.Holds (b : CargoBay ℝ) (c : Cargo ℝ) : Prop :=
  c.isBay = false ∧ b.searchRadius ≠ 0 ∧ c.touchesSearchSphere = true ∧
    c.extent.dot c.extent ≤ b.bounds.diagonal.dot b.bounds.diagonal ∧
    (b.bounds.low.x ≤ c.center.x ∧ c.center.x ≤ b.bounds.high.x ∧
      b.bounds.low.y ≤ c.center.y ∧ c.center.y ≤ b.bounds.high.y ∧
      b.bounds.low.z ≤ c.center.z ∧ c.center.z ≤ b.bounds.high.z) ∧
    (b.searchCenter - c.center).norm ≤ b.searchRadius ∧
    (0 < (b.searchCenter - c.center).norm →
      c.isSightBlocked = false ∧ (b.hasSingleWall = true ∨ c.ownsWall = false))

theorem closure_isClosed (c : Closure ℝ) : c.isClosed = true ↔ c.IsSealed := by
  unfold Closure.isClosed Closure.IsSealed
  cases c.door with
  | none => simp
  | some door =>
    simp only [Bool.and_eq_true, isSame_iff, List.all_eq_true, Option.some.injEq, exists_eq_left',
      Bool.not_eq_true', and_assoc]
    refine and_congr_right fun _ => and_congr_right fun _ => forall₂_congr fun n _ => ?_
    unfold EndNode.isCapped
    cases n.facingSize <;> simp

theorem bay_encloses (b : CargoBay ℝ) (c : Cargo ℝ) : b.encloses c = true ↔ b.Holds c := by
  unfold CargoBay.encloses CargoBay.Holds Box.contains
  have hr : isSame b.searchRadius 0 = false ↔ b.searchRadius ≠ 0 := by
    rw [← Bool.not_eq_true, isSame_iff]
  simp only [Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true', not_lt_iff, num_zero, hr,
    and_assoc]
  refine and_congr_right fun _ => and_congr_right fun _ => and_congr_right fun _ => ?_
  refine and_congr_right fun _ => and_congr_right fun _ => and_congr_right fun _ => ?_
  refine and_congr_right fun _ => and_congr_right fun _ => and_congr_right fun _ => ?_
  refine and_congr_right fun _ => and_congr_right fun _ => ?_
  rw [← not_lt, imp_iff_not_or]

theorem shielded_iff (bays : List (CargoBay ℝ × Cargo ℝ)) :
    isShielded bays = true ↔ ∃ entry ∈ bays, entry.2.isSameVessel = true ∧
      entry.1.closure.IsSealed ∧ (∀ c ∈ entry.1.connected, c.IsSealed) ∧
      entry.1.Holds entry.2 := by
  simp only [isShielded, List.any_eq_true, Bool.and_eq_true, CargoBay.isClosed, List.all_eq_true,
    closure_isClosed, bay_encloses, and_assoc]

private theorem zero_add_vector (v : V3 ℝ) : (zeroVector : V3 ℝ) + v = v := by
  apply vec_ext <;> simp

theorem shielded_force (part : VesselPart ℝ) (air : Air ℝ) (velocity : V3 ℝ)
    (h : part.isShielded = true) : part.force air velocity = zeroVector := by
  apply vec_ext <;>
    simp [VesselPart.force, VesselPart.faceDrag, VesselPart.surfaceForce, VesselPart.bodyForce,
      VesselPart.exposedDragArea, h, num_zero]

/-! ## 몸통 양력 -/

theorem bodyLift_isActive {α : Type} (body : BodyLift α) : body.isActive = true ↔
    (∀ disables ∈ body.disablingModules, disables = false) ∧
      ¬(body.yieldsToAttached = true ∧ body.isAttachedLifting = true) := by
  simp only [BodyLift.isActive, Bool.and_eq_true, Bool.not_eq_true', List.any_eq_false,
    Bool.and_eq_false_iff, id, Bool.not_eq_true, not_and_or]

theorem no_bodyLift (curves : LiftCurves ℝ) (pressure mach : ℝ) (body : BodyLift ℝ)
    (faces : Faces ℝ) (flow : V3 ℝ) (h : body.isActive = false) :
    bodyLiftForce curves pressure mach body faces flow = zeroVector := by
  simp [bodyLiftForce, h]

/-! ## 기체 전체로 합치기 -/

theorem face_drag_together (air : Air ℝ) (parts : List (VesselPart ℝ)) (velocity : V3 ℝ) :
    vesselFaceDrag air (parts.map fun part => (part, velocity)) =
      (-(dynamicPressure air.density velocity.norm * air.densitySpeedFactor * dragScale *
        (parts.map fun part => part.exposedDragArea air.mach velocity).sum)) • unit velocity := by
  unfold vesselFaceDrag sumVectors
  induction parts with
  | nil => apply vec_ext <;> simp
  | cons part rest ih =>
    simp only [List.map_cons, List.foldr_cons, List.sum_cons] at ih ⊢
    rw [ih]
    apply vec_ext <;> simp [VesselPart.faceDrag] <;> ring

private theorem dynamicPressure_eq (density speed : ℝ) :
    dynamicPressure density speed = 5 / 10000 * density * (speed * speed) := by
  have half : (@OfScientific.ofScientific ℝ decimalLiteral 5 true 4 : ℝ) = 5 / 10000 := by
    show ((5 : ℕ) : ℝ) / ((10 ^ 4 : ℕ) : ℝ) = _
    norm_num
  unfold dynamicPressure
  rw [show (@OfScientific.ofScientific ℝ decimalLiteral 0005 true 4 : ℝ) = 5 / 10000 from half]

theorem velocity_without_spin (velocity offset : V3 ℝ) :
    velocityAt velocity ⟨0, 0, 0⟩ offset = velocity := by
  unfold velocityAt V3.cross
  apply vec_ext <;> simp

theorem pressure_with_spin (density : ℝ) (velocity spin offset : V3 ℝ) :
    dynamicPressure density (velocityAt velocity spin offset).norm =
      dynamicPressure density velocity.norm + 5 / 10000 * density *
        (2 * velocity.dot (spin.cross offset) +
          (spin.cross offset).dot (spin.cross offset)) := by
  unfold velocityAt
  rw [dynamicPressure_eq, dynamicPressure_eq, norm_sq, norm_sq]
  simp only [dot_eq, add_x, add_y, add_z]
  ring

private theorem sumVectors_smul (q : ℝ) (forces : List (V3 ℝ)) :
    sumVectors (forces.map fun f => q • f) = q • sumVectors forces := by
  unfold sumVectors
  induction forces with
  | nil => apply vec_ext <;> simp
  | cons f rest ih =>
    simp only [List.map_cons, List.foldr_cons]
    rw [ih]
    apply vec_ext <;> simp <;> ring

private theorem perpendicular_smul (q : ℝ) (force flow : V3 ℝ) :
    perpendicular (q • force) flow = q • perpendicular force flow := by
  unfold perpendicular
  apply vec_ext <;> simp [dot_eq] <;> ring

private theorem liftAt_smul (s : LiftingSurface ℝ) (v w normal : V3 ℝ) (q mach input : ℝ)
    (h : unit v = unit w) :
    s.liftAt ⟨v, q, mach⟩ normal input = q • s.liftAt ⟨w, 1, mach⟩ normal input := by
  unfold LiftingSurface.liftAt
  simp only [h]
  split_ifs <;>
    first
    | (apply vec_ext <;> simp; done)
    | (rw [← perpendicular_smul]; congr 1; apply vec_ext <;> simp <;> ring)
    | (apply vec_ext <;> simp <;> ring)

private theorem dragAt_smul (s : LiftingSurface ℝ) (v w : V3 ℝ) (q mach input : ℝ)
    (h : unit v = unit w) :
    s.dragAt ⟨v, q, mach⟩ input = q • s.dragAt ⟨w, 1, mach⟩ input := by
  unfold LiftingSurface.dragAt
  simp only [h]
  split_ifs
  · apply vec_ext <;> simp
  · apply vec_ext <;> simp <;> ring

private theorem controlSurface_smul (s : ControlSurface ℝ) (v w : V3 ℝ) (q mach : ℝ)
    (h : unit v = unit w) :
    s.force ⟨v, q, mach⟩ = q • s.force ⟨w, 1, mach⟩ := by
  have base : s.surface.force ⟨v, q, mach⟩ = q • s.surface.force ⟨w, 1, mach⟩ := by
    unfold LiftingSurface.force
    simp only [h]
    rw [liftAt_smul s.surface v w _ q mach _ h, dragAt_smul s.surface v w q mach _ h]
    apply vec_ext <;> simp <;> ring
  have moved : s.deflectedForce ⟨v, q, mach⟩ = q • s.deflectedForce ⟨w, 1, mach⟩ := by
    unfold ControlSurface.deflectedForce
    split_ifs
    · exact base
    · simp only [h]
      rw [liftAt_smul s.surface v w _ q mach _ h, dragAt_smul s.surface v w q mach _ h]
      apply vec_ext <;> simp <;> ring
  unfold ControlSurface.force
  rw [base, moved]
  apply vec_ext <;> simp <;> ring

private theorem bodyLift_smul (curves : LiftCurves ℝ) (q mach : ℝ) (body : BodyLift ℝ)
    (faces : Faces ℝ) (flow : V3 ℝ) :
    bodyLiftForce curves q mach body faces flow =
      q • bodyLiftForce curves 1 mach body faces flow := by
  have scaled : ∀ (a b c : ℝ) (sum : V3 ℝ), perpendicular ((q * a * b * c) • sum) flow =
      q • perpendicular ((1 * a * b * c) • sum) flow := by
    intro a b c sum
    rw [← perpendicular_smul]
    congr 1
    apply vec_ext <;> simp <;> ring
  unfold bodyLiftForce
  split_ifs
  · exact scaled _ _ _ _
  · apply vec_ext <;> simp

private theorem toVessel_smul (axes : Axes ℝ) (q : ℝ) (v : V3 ℝ) :
    axes.toVessel (q • v) = q • axes.toVessel v := by
  unfold Axes.toVessel
  apply vec_ext <;> simp <;> ring

private theorem part_smul (air : Air ℝ) (part : VesselPart ℝ) (direction : V3 ℝ) (speed : ℝ)
    (hd : direction.norm = 1) (hs : 0 < speed) :
    part.force air (speed • direction) = dynamicPressure air.density speed •
      part.force { air with density := Num.ofNat 2000 } direction := by
  have hu := unit_scaled hs hd
  have hu' := unit_self hd
  have same : unit (speed • direction) = unit direction := hu.trans hu'.symm
  have hn : (speed • direction).norm = speed := by rw [norm_smul hs.le, hd, mul_one]
  have one : dynamicPressure (Num.ofNat 2000 : ℝ) direction.norm = 1 := by
    rw [dynamicPressure_eq, hd]
    show 5 / 10000 * ((2000 : ℕ) : ℝ) * (1 * 1) = 1
    norm_num
  have face : part.faceDrag air (speed • direction) = dynamicPressure air.density speed •
      part.faceDrag { air with density := Num.ofNat 2000 } direction := by
    have area : part.exposedDragArea air.mach (speed • direction) =
        part.exposedDragArea air.mach direction := by
      unfold VesselPart.exposedDragArea
      rw [same]
    unfold VesselPart.faceDrag
    simp only [area, same, hn, one]
    apply vec_ext <;> simp <;> ring
  have wings : part.surfaceForce air (speed • direction) = dynamicPressure air.density speed •
      part.surfaceForce { air with density := Num.ofNat 2000 } direction := by
    unfold VesselPart.surfaceForce
    simp only [hn, one]
    split_ifs
    · apply vec_ext <;> simp
    · rw [← sumVectors_smul, List.map_map]
      congr 1
      exact List.map_congr_left fun s _ => controlSurface_smul s _ _ _ _ same
  have body : part.bodyForce air (speed • direction) = dynamicPressure air.density speed •
      part.bodyForce { air with density := Num.ofNat 2000 } direction := by
    unfold VesselPart.bodyForce
    simp only [same, hn, one]
    split_ifs
    · apply vec_ext <;> simp
    · rw [bodyLift_smul, toVessel_smul]
  unfold VesselPart.force
  rw [face, wings, body]
  apply vec_ext <;> simp <;> ring

theorem force_scales_with_pressure (air : Air ℝ) (parts : List (VesselPart ℝ)) (direction : V3 ℝ)
    (speed : ℝ) (hd : direction.norm = 1) (hs : 0 < speed) :
    forceTogether air parts (speed • direction) =
      dynamicPressure air.density speed • forcePerPressure air parts direction := by
  unfold forcePerPressure forceTogether vesselForce
  rw [← sumVectors_smul, List.map_map, List.map_map, List.map_map]
  congr 1
  exact List.map_congr_left fun part _ => part_smul air part direction speed hd hs

/-! ## 비행 성능 -/

private theorem liftOf_smul {q : ℝ} (hq : 0 ≤ q) {force v w : V3 ℝ} (h : unit v = unit w) :
    liftOf (q • force) v = q * liftOf force w := by
  unfold liftOf
  rw [h, perpendicular_smul, norm_smul hq]

private theorem liftInFixedAir_eq (air : Air ℝ) (parts : List (VesselPart ℝ)) (heading : ℝ → V3 ℝ)
    (angle speed : ℝ) (hh : (heading angle).norm = 1) (hd : 0 < air.density) (hs : 0 < speed) :
    liftInFixedAir air parts heading angle speed =
      5 / 10000 * air.density * (speed * speed) * liftPerPressure air parts heading angle := by
  unfold liftInFixedAir liftPerPressure
  rw [force_scales_with_pressure air parts _ speed hh hs, dynamicPressure_eq]
  exact liftOf_smul (by positivity) ((unit_scaled hs hh).trans (unit_self hh).symm)

private theorem speedCarrying_pos {density weight lift : ℝ} (hd : 0 < density) (hw : 0 < weight)
    (hl : 0 < lift) : 0 < speedCarrying density weight lift :=
  Real.sqrt_pos.2 (by positivity)

private theorem speedCarrying_sq {density weight lift : ℝ} (hd : 0 < density) (hw : 0 < weight)
    (hl : 0 < lift) :
    5 / 10000 * density * (speedCarrying density weight lift * speedCarrying density weight lift) *
      lift = weight := by
  unfold speedCarrying
  rw [Real.mul_self_sqrt (by positivity)]
  field_simp

theorem level_speed (air : Air ℝ) (parts : List (VesselPart ℝ)) (heading : ℝ → V3 ℝ)
    (weight angle speed : ℝ) (hh : (heading angle).norm = 1) (hd : 0 < air.density)
    (hw : 0 < weight) (hl : 0 < liftPerPressure air parts heading angle) :
    IsLevelSpeed (liftInFixedAir air parts heading) weight angle speed ↔
      speed = speedCarrying air.density weight (liftPerPressure air parts heading angle) := by
  have hp := speedCarrying_pos hd hw hl
  have hsq := speedCarrying_sq hd hw hl
  constructor
  · rintro ⟨hs, he⟩
    rw [liftInFixedAir_eq air parts heading angle speed hh hd hs, ← hsq] at he
    have hk : 0 < 5 / 10000 * air.density := by positivity
    exact (mul_self_inj hs.le hp.le).1 (mul_left_cancel₀ hk.ne' (mul_right_cancel₀ hl.ne' he))
  · rintro rfl
    exact ⟨hp, by rw [liftInFixedAir_eq air parts heading angle _ hh hd hp]; exact hsq⟩

theorem stall_speed (air : Air ℝ) (parts : List (VesselPart ℝ)) (heading : ℝ → V3 ℝ)
    (weight : ℝ) (angles : Set ℝ) (best : ℝ) (hh : ∀ angle ∈ angles, (heading angle).norm = 1)
    (hd : 0 < air.density) (hw : 0 < weight) (hb : best ∈ angles)
    (hl : 0 < liftPerPressure air parts heading best)
    (hmax : ∀ angle ∈ angles,
      liftPerPressure air parts heading angle ≤ liftPerPressure air parts heading best) :
    IsStallSpeed (liftInFixedAir air parts heading) weight angles
      (speedCarrying air.density weight (liftPerPressure air parts heading best)) := by
  have hp := speedCarrying_pos hd hw hl
  have hsq := speedCarrying_sq hd hw hl
  have hk : 0 < 5 / 10000 * air.density := by positivity
  refine ⟨⟨hp, best, hb, ?_⟩, ?_⟩
  · rw [liftInFixedAir_eq air parts heading best _ (hh best hb) hd hp]
    exact hsq.ge
  · rintro v ⟨hv, angle, ha, he⟩
    rw [liftInFixedAir_eq air parts heading angle v (hh angle ha) hd hv] at he
    have enough : weight ≤ 5 / 10000 * air.density * (v * v) *
        liftPerPressure air parts heading best :=
      he.trans (mul_le_mul_of_nonneg_left (hmax angle ha) (by positivity))
    rw [← hsq] at enough
    exact (mul_self_le_mul_self_iff hp.le hv.le).2
      (le_of_mul_le_mul_left (le_of_mul_le_mul_right enough hl) hk)

theorem glide_distance (force velocity : V3 ℝ) (weight : ℝ) (hw : 0 < weight)
    (balance : force = ⟨0, 0, weight⟩) (descending : velocity.z < 0) :
    horizontalSpeed velocity / -velocity.z = glideRatio force velocity := by
  have hsum : velocity.dot velocity =
      velocity.x * velocity.x + velocity.y * velocity.y + velocity.z * velocity.z := rfl
  have hn : 0 < velocity.norm := Real.sqrt_pos.2 (by
    show 0 < velocity.dot velocity
    rw [hsum]
    nlinarith [mul_self_nonneg velocity.x, mul_self_nonneg velocity.y,
      mul_pos_of_neg_of_neg descending descending])
  have hsq := norm_sq velocity
  rw [hsum] at hsq
  have hu : unit velocity = (1 / velocity.norm) • velocity := by
    unfold unit
    simp only [lt_iff, num_zero, num_one, hn, ite_true]
  have drag : dragOf force velocity = weight * -velocity.z / velocity.norm := by
    unfold dragOf
    rw [hu, balance, dot_eq]
    simp only [smul_x, smul_y, smul_z]
    ring
  have hh : 0 ≤ horizontalSpeed velocity := Real.sqrt_nonneg _
  have lift : liftOf force velocity = weight * horizontalSpeed velocity / velocity.norm := by
    unfold liftOf
    have flat : horizontalSpeed velocity * horizontalSpeed velocity =
        velocity.x * velocity.x + velocity.y * velocity.y :=
      Real.mul_self_sqrt (add_nonneg (mul_self_nonneg _) (mul_self_nonneg _))
    rw [← Real.sqrt_mul_self (show 0 ≤ weight * horizontalSpeed velocity / velocity.norm by
      positivity)]
    show Real.sqrt _ = Real.sqrt _
    congr 1
    rw [hu, balance]
    simp only [perpendicular, dot_eq, sub_x, sub_y, sub_z, smul_x, smul_y, smul_z]
    rw [show ∀ h n : ℝ, weight * h / n * (weight * h / n) = weight * weight * (h * h) / (n * n) from
      fun h n => by ring, flat]
    set n := velocity.norm
    field_simp
    rw [show n ^ 2 = n * n by ring, hsq]
    ring
  unfold glideRatio
  rw [lift, drag]
  have hz : -velocity.z ≠ 0 := by linarith
  field_simp

end AeroModel
