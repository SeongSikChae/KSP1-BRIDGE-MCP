import SituationModel.Judge

/-! 상황 판정에 관한 정리. -/

namespace SituationModel

open OrbitModel WarpModel

section
variable (x : Reading ℝ) (previous : Situation)

theorem hasMoved_iff :
    x.hasMoved = true ↔ 5 / 2 < x.surfaceSpeed ∧ x.isEasing = false ∧ x.isSpawning = false := by
  have h : (decimal 25 1 : ℝ) = 5 / 2 := by
    change ((25 : ℕ) : ℝ) / ((10 ^ 1 : ℕ) : ℝ) = 5 / 2
    norm_num
  simp [Reading.hasMoved, h, and_assoc]

theorem staysInside_iff :
    x.staysInside = true ↔ x.eccentricity < 1 ∧ ∀ soi ∈ x.soi, x.apoapsisRadius < soi := by
  have h : (Num.ofNat 1 : ℝ) = 1 := Nat.cast_one
  cases hs : x.soi <;> simp [Reading.staysInside, h, hs]

/-- 기체가 접지도 착수도 아니고 기압이 0보다 크지 않다. -/
def Reading.IsAirless : Prop :=
  x.contact.landed = false ∧ x.contact.splashed = false ∧ x.pressure ≤ 0

/-- 상황마다의 조건. -/
def Reading.Holds : Situation → Prop
  | .prelaunch => x.contact.landed = true ∧ previous = .prelaunch ∧
      ¬(5 / 2 < x.surfaceSpeed ∧ x.isEasing = false ∧ x.isSpawning = false)
  | .landed => x.contact.landed = true ∧ (previous = .prelaunch →
      5 / 2 < x.surfaceSpeed ∧ x.isEasing = false ∧ x.isSpawning = false)
  | .splashed => x.contact.landed = false ∧ x.contact.splashed = true
  | .flying => x.contact.landed = false ∧ x.contact.splashed = false ∧ 0 < x.pressure
  | .subOrbital => x.IsAirless ∧ x.eccentricity < 1 ∧ (∀ soi ∈ x.soi, x.apoapsisRadius < soi) ∧
      x.periapsisAltitude < x.airTop.getD 0
  | .orbiting => x.IsAirless ∧ x.eccentricity < 1 ∧ (∀ soi ∈ x.soi, x.apoapsisRadius < soi) ∧
      x.airTop.getD 0 ≤ x.periapsisAltitude
  | .escaping => x.IsAirless ∧ (1 ≤ x.eccentricity ∨ ∃ soi ∈ x.soi, soi ≤ x.apoapsisRadius)

theorem judge_eq_iff (s : Situation) : x.judge previous = s ↔ x.Holds previous s := by
  have h0 : (Num.ofNat 0 : ℝ) = 0 := Nat.cast_zero
  have hm := hasMoved_iff x
  have hi := staysInside_iff x
  have hout : x.staysInside = false ↔
      1 ≤ x.eccentricity ∨ ∃ soi ∈ x.soi, soi ≤ x.apoapsisRadius := by
    rw [← Bool.not_eq_true, hi]
    push Not
    constructor
    · intro h
      by_cases he : x.eccentricity < 1
      · exact Or.inr (h he)
      · exact Or.inl (not_lt.mp he)
    · rintro (h | h) he
      · exact absurd he (not_lt.mpr h)
      · exact h
  unfold Reading.judge
  rw [h0]
  have hf : x.orbitFloor = x.airTop.getD 0 := by rw [← h0]; rfl
  rw [hf]
  cases hl : x.contact.landed
  · cases hs : x.contact.splashed
    · by_cases hp : 0 < x.pressure
      · have hp' := not_le.mpr hp
        cases s <;> simp [Reading.Holds, Reading.IsAirless, hl, hs, hp]
      · have hp' := not_lt.mp hp
        have hpre : ¬x.Holds previous .prelaunch := fun h => by simp [Reading.Holds, hl] at h
        have hland : ¬x.Holds previous .landed := fun h => by simp [Reading.Holds, hl] at h
        have hspl : ¬x.Holds previous .splashed := fun h => by simp [Reading.Holds, hs] at h
        have hfly : ¬x.Holds previous .flying := fun h => hp h.2.2
        cases hin : x.staysInside
        · have ho := hout.mp hin
          have hn : ¬(x.eccentricity < 1 ∧ ∀ soi ∈ x.soi, x.apoapsisRadius < soi) :=
            fun h => by simp [hi.mpr h] at hin
          have hsub : ¬x.Holds previous .subOrbital := fun h => hn ⟨h.2.1, h.2.2.1⟩
          have horb : ¬x.Holds previous .orbiting := fun h => hn ⟨h.2.1, h.2.2.1⟩
          have hesc : x.Holds previous .escaping := ⟨⟨hl, hs, hp'⟩, ho⟩
          cases s <;> simp [hp, hpre, hland, hspl, hfly, hsub, horb, hesc]
        · have ⟨he, ha⟩ := hi.mp hin
          have hesc : ¬x.Holds previous .escaping := fun h => by
            simp [hout.mpr h.2] at hin
          by_cases hq : x.periapsisAltitude < x.airTop.getD 0
          · have hsub : x.Holds previous .subOrbital := ⟨⟨hl, hs, hp'⟩, he, ha, hq⟩
            have horb : ¬x.Holds previous .orbiting := fun h => not_lt.mpr h.2.2.2 hq
            cases s <;> simp [hp, hq, hpre, hland, hspl, hfly, hsub, horb, hesc]
          · have hsub : ¬x.Holds previous .subOrbital := fun h => hq h.2.2.2
            have horb : x.Holds previous .orbiting := ⟨⟨hl, hs, hp'⟩, he, ha, not_lt.mp hq⟩
            cases s <;> simp [hp, hq, hpre, hland, hspl, hfly, hsub, horb, hesc]
    · cases s <;> simp [Reading.Holds, Reading.IsAirless, hl, hs]
  · by_cases hprev : previous = .prelaunch
    · cases hmv : x.hasMoved
      · have hno : ¬(5 / 2 < x.surfaceSpeed ∧ x.isEasing = false ∧ x.isSpawning = false) :=
          fun h => by simp [hm.mpr h] at hmv
        cases s <;> simp only [Reading.Holds, Reading.IsAirless, hl, hprev] <;> simp [hno]
      · have hyes := hm.mp hmv
        cases s <;> simp only [Reading.Holds, Reading.IsAirless, hl, hprev] <;> simp [hyes]
    · cases s <;> simp [Reading.Holds, Reading.IsAirless, hl, hprev]

end

/-- 사다리에 매달리지 않은 기체는 발사 전이 아니게 되면 다시 발사 전이 되지 않는다. -/
theorem foldl_judge_ne_prelaunch (readings : List (Reading ℝ)) {previous : Situation}
    (h : previous ≠ .prelaunch) :
    readings.foldl (fun s x => x.judge s) previous ≠ .prelaunch := by
  induction readings generalizing previous with
  | nil => exact h
  | cons x rest ih =>
    exact ih fun hx => h ((judge_eq_iff x previous .prelaunch).mp hx).2.1

/-- 접지도 착수도 아니고 기압이 0보다 크지 않은 기체가 탈출인 것과, 만남이 없을 때 궤도 구간이 탈출로 끝나는 것은
원점이 영향권 경계에 있을 때만 다르다. -/
theorem judge_withOrbit_escaping_iff (x : Reading ℝ) (previous : Situation) (radius soi : ℝ)
    (el : Elements ℝ) (hair : x.IsAirless) (hsoi : x.soi = some soi) :
    (x.withOrbit radius el).judge previous = .escaping ↔
      patchEnd False (some soi) el = .escape ∨ el.apoapsisRadius = soi := by
  rw [judge_eq_iff]
  have ha : (x.withOrbit radius el).apoapsisRadius = el.apoapsisRadius := by
    change (((1 : ℕ) : ℝ) + _) * _ = (1 + _) * _
    norm_num
  have hs : (x.withOrbit radius el).soi = some soi := hsoi
  have hair' : (x.withOrbit radius el).IsAirless := hair
  simp only [Reading.Holds, hair', true_and, ha, hs, Option.mem_def, Option.some.injEq,
    exists_eq_left']
  change 1 ≤ el.eccentricity ∨ _ ↔ _
  have hp : patchEnd False (some soi) el = .escape ↔
      soi < el.apoapsisRadius ∨ 1 ≤ el.eccentricity := by
    by_cases h : soi < el.apoapsisRadius ∨ 1 ≤ el.eccentricity <;> simp [patchEnd, h]
  rw [hp, le_iff_lt_or_eq (a := soi)]
  tauto

/-- 물에 잠긴 부품이 있는, 불러온 기체의 착수를 다시 정하면, 지면에도 닿아 있어도 접지하지 않고 착수한 것이다. -/
theorem recheckSplashed_water (parts : List PartContact) (c : Contact)
    (h : ∃ p ∈ parts, p.water = true) : c.recheckSplashed true parts = ⟨false, true⟩ := by
  have hw : (parts.any fun p => p.water) = true := List.any_eq_true.mpr h
  simp [Contact.recheckSplashed, hw]

end SituationModel
