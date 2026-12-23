import OrbitModel.Sphere
import OrbitModel.Transfer
import OrbitModel.Maneuver

/-! 다른 증명이 가져다 쓰는 정리. 요구사항 ID 이름의 정리는 `OrbitRequirements`에 있다. -/

namespace OrbitModel

theorem gravity_inverse_square (mu : ℝ) (r : V3 ℝ) (hmu : 0 ≤ mu) (hr : r.norm ≠ 0) :
    (gravity mu r).norm = mu / (r.norm * r.norm) ∧ ∃ c : ℝ, 0 ≤ c ∧ gravity mu r = (-c) • r := by
  sorry

theorem FreeFall.on {mu : ℝ} {path : ℝ → State ℝ} (h : FreeFall mu path) (S : Set ℝ) :
    FreeFallOn mu S path := by
  sorry

theorem FreeFallOn.energy_eq {mu : ℝ} {S : Set ℝ} {path : ℝ → State ℝ} (h : FreeFallOn mu S path)
    (hS : S.OrdConnected) (hr : ∀ t ∈ S, (path t).r.norm ≠ 0) {t u : ℝ} (ht : t ∈ S) (hu : u ∈ S) :
    energy mu (path t) = energy mu (path u) := by
  sorry

theorem FreeFallOn.inRotatingFrame {mu : ℝ} {S : Set ℝ} {path : ℝ → State ℝ}
    (h : FreeFallOn mu S path) (w : ℝ) {t : ℝ} (ht : t ∈ S) :
    V3.HasDerivOn S (fun u => ((path u).inRotatingFrame w u).r) ((path t).inRotatingFrame w t).v t ∧
    V3.HasDerivOn S (fun u => ((path u).inRotatingFrame w u).v)
      (rotatingAcceleration mu ⟨0, 0, w⟩ ((path t).inRotatingFrame w t)) t := by
  sorry

theorem Elements.IsEllipse.unique_anomaly {el : Elements ℝ} (h : el.IsEllipse) (mu t : ℝ) :
    ∃ E, ellipseMeanAnomaly el.eccentricity E = el.meanAnomalyAt mu t ∧
      (∀ E', ellipseMeanAnomaly el.eccentricity E' = el.meanAnomalyAt mu t → E' = E) ∧
      el.ellipseAt mu t = el.ellipseState mu E := by
  sorry

theorem Elements.IsHyperbola.unique_anomaly {el : Elements ℝ} (h : el.IsHyperbola) (mu t : ℝ) :
    ∃ H, hyperbolaMeanAnomaly el.eccentricity H = el.meanAnomalyAt mu t ∧
      (∀ H', hyperbolaMeanAnomaly el.eccentricity H' = el.meanAnomalyAt mu t → H' = H) ∧
      el.hyperbolaAt mu t = el.hyperbolaState mu H := by
  sorry

theorem Elements.IsEllipse.freeFall {el : Elements ℝ} (h : el.IsEllipse) {mu : ℝ} (hmu : 0 < mu) :
    FreeFall mu (el.ellipseAt mu) := by
  sorry

theorem Elements.IsHyperbola.freeFall {el : Elements ℝ} (h : el.IsHyperbola) {mu : ℝ}
    (hmu : 0 < mu) : FreeFall mu (el.hyperbolaAt mu) := by
  sorry

theorem BodyTree.dominant_innermost (top : BodyTree) (p : V3 ℝ) :
    BodyTree.Reaches p top (top.dominant p) ∧
      ∀ child ∈ (top.dominant p).children, ¬ child.Contains p := by
  sorry

theorem State.toParent_toChild (s child : State ℝ) : (s.toChild child).toParent child = s := by
  sorry

theorem State.toChild_toParent (s child : State ℝ) : (s.toParent child).toChild child = s := by
  sorry

theorem Approach.IsEncounter.enters_soi {a : Approach} (h : a.IsEncounter)
    (vessel body : ℝ → State ℝ)
    (closest : ∀ d ∈ a.closest, ∃ t, d = ((vessel t).r - (body t).r).norm) :
    ∃ t, ((vessel t).r - (body t).r).norm < a.soi := by
  sorry

theorem patchEnd_escape_iff_ellipse {el : Elements ℝ} (h : el.IsEllipse) {mu : ℝ} (hmu : 0 < mu)
    {hit : Prop} (noHit : ¬ hit) (soi : ℝ) :
    patchEnd hit (some soi) el = .escape ↔ ∃ t, soi < (el.ellipseAt mu t).r.norm := by
  sorry

theorem patchEnd_escape_iff_hyperbola {el : Elements ℝ} (h : el.IsHyperbola) {mu : ℝ}
    (hmu : 0 < mu) {hit : Prop} (noHit : ¬ hit) (soi : ℝ) :
    patchEnd hit (some soi) el = .escape ↔ ∃ t, soi < (el.hyperbolaAt mu t).r.norm := by
  sorry

theorem transfer_meets_target {mu r1 r2 : ℝ} (hmu : 0 < mu) (h1 : 0 < r1) (h2 : 0 < r2) :
    transferPhaseAngle r1 r2 + meanMotion mu r2 * transferTime mu r1 r2 = Real.pi := by
  sorry

theorem ejection_energy {mu r0 soi : ℝ} (hmu : 0 < mu) (h0 : 0 < r0) (hs : r0 ≤ soi)
    (boundarySpeed : ℝ) :
    ejectionSpeed mu (Real.sqrt (mu / r0)) soi boundarySpeed ^ 2 / 2 - mu / r0 =
      boundarySpeed ^ 2 / 2 - mu / soi := by
  sorry

theorem impulse_energy (mu : ℝ) (s : State ℝ) (dv : V3 ℝ) :
    energy mu (s.impulse dv) - energy mu s = s.v.dot dv + dv.dot dv / 2 := by
  sorry

theorem burn_offset (g : V3 ℝ) (s : State ℝ) (t0 node start : ℝ) {duration : ℝ}
    (hd : 0 < duration) (dv : V3 ℝ) (t : ℝ) :
    (burnPath g s t0 start duration dv t).v = (nodePath g s t0 node dv t).v ∧
    (burnPath g s t0 start duration dv t).r - (nodePath g s t0 node dv t).r =
      (node - (start + duration / 2)) • dv := by
  sorry

end OrbitModel
