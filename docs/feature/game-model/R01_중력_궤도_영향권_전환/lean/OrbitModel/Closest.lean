module

public import OrbitModel.Sphere

/-! 같은 천체를 도는 두 물체의 최근접: 실제 최근접, 게임이 기체 목표에 보이는 거리, 회합 주기, 게임이 천체와의 최근접
시각을 찾는 탐색이 끝나는 조건. -/

@[expose] public section

namespace OrbitModel

/-! ## 실제 최근접 -/

/-- 시각 `t`의 두 물체 사이 거리. -/
noncomputable def separation (a b : ℝ → State ℝ) (t : ℝ) : ℝ := ((a t).r - (b t).r).norm

/-- `t`가 시각 `start`부터 `stop`까지의 실제 최근접 시각이다: 그 범위의 어느 시각에도 두 물체가 `t`에서보다 가깝지
않다. 그런 시각은 여럿일 수 있다. -/
def IsClosestTime (a b : ℝ → State ℝ) (start stop t : ℝ) : Prop :=
  t ∈ Set.Icc start stop ∧ ∀ u ∈ Set.Icc start stop, separation a b t ≤ separation a b u

/-! ## 기체 목표에 보이는 거리 -/

/-- 지도 화면이 기체 목표와 가까운 곳 하나를 보일지와 무엇을 보일지 정하는 값. 게임이 가까운 곳을 하나도 찾지 못한 때는
이 정의로 말하지 않는다.

`vessel`과 `target`은 게임이 표시에 쓰려고 고른 두 궤도다. 지금 궤도가 아닐 수 있고, 고르는 과정은 정의하지 않았다. -/
structure TargetMarker where
  /-- 내 기체에서 고른 궤도. 기동 노드가 있으면 노드 뒤의 궤도일 수 있다. -/
  vessel : Elements ℝ
  /-- 목표 기체에서 고른 궤도. 목표가 `point.time`에 실제로 가는 궤도가 아닐 수 있다. -/
  target : Elements ℝ
  /-- 내 기체가 `vessel`을 그대로 갈 때 시각마다의 위치와 속도. -/
  vesselPath : ℝ → State ℝ
  /-- 목표 기체가 `target`을 그대로 갈 때 시각마다의 위치와 속도. -/
  targetPath : ℝ → State ℝ
  /-- 추적소가 앞으로의 궤도 구간을 보이는 기능을 열었다. -/
  patchedConicsUnlocked : Prop
  /-- 두 궤도가 같은 천체를 돈다. -/
  sameParent : Prop
  /-- 지도 화면이 켜져 있다. -/
  mapOpen : Prop
  /-- 내 기체가 땅이나 물에 닿아 있다. -/
  landedOrSplashed : Prop
  /-- 게임이 찾은, 두 궤도 곡선이 가까운 곳 하나. 게임은 많아야 둘을 찾고, 간격이 작은 차례로 고르지 않는다. -/
  point : NearPoint
  /-- 그곳이 내 기체의 궤도 구간 안이다. -/
  withinVesselPatch : Prop
  /-- 게임이 목표 기체에 계산해 둔 궤도 구간 가운데 `point.time`을 담은 것이 있다. 탈출이나 만남으로 끝나지 않는 구간은
  시작한 뒤의 모든 시각을 담는다. 그 구간이 `target`이 아니어도 된다. -/
  targetPatchExists : Prop

/-- 지도 화면이 그곳을 보인다. -/
def TargetMarker.IsShown (m : TargetMarker) : Prop :=
  m.patchedConicsUnlocked ∧ m.mapOpen ∧ ¬ m.landedOrSplashed ∧ m.sameParent ∧
    RadiiOverlap m.vessel m.target 10000 ∧ m.withinVesselPatch ∧ m.targetPatchExists

/-- 게임이 그곳에 보이는 시각: 내 기체가 그곳을 지나는 시각. -/
def TargetMarker.shownTime (m : TargetMarker) : ℝ := m.point.time

/-- 게임이 그곳에 보이는 거리(m): 두 기체가 `vessel`과 `target`을 그대로 갈 때 `shownTime`의 거리이고, 화면에 맞춰
반올림하기 전의 값이다. 두 곡선의 간격 `point.gap`도, 두 기체의 최근접 거리도 아니다. -/
noncomputable def TargetMarker.shownDistance (m : TargetMarker) : ℝ :=
  separation m.vesselPath m.targetPath m.shownTime

/-! ## 회합 주기 -/

/-- 타원 궤도의 주기(s). -/
noncomputable def Elements.period (mu : ℝ) (el : Elements ℝ) : ℝ :=
  2 * Real.pi / meanMotion mu el.semiMajorAxis

open Classical in
/-- 게임이 두 궤도의 회합 주기로 쓰는 값(s). 첫 궤도의 주기가 더 길면 음수다. 두 주기가 같을 때(게임은 0으로 나눈다)와
두 궤도가 모두 이심률 1 이상일 때(게임은 숫자가 아닌 값을 낸다)는 `none`이다.

도는 방향은 보지 않는다. 그래서 서로 반대로 도는 두 궤도에서는 두 물체가 다시 같은 쪽에 늘어서는 데 걸리는 시간이
아니다. -/
noncomputable def synodicPeriod (mu : ℝ) (first second : Elements ℝ) : Option ℝ :=
  if first.eccentricity < 1 then
    if second.eccentricity < 1 then
      if first.period mu = second.period mu then none
      else some (second.period mu * first.period mu / (second.period mu - first.period mu))
    else some (first.period mu)
  else if second.eccentricity < 1 then some (-second.period mu)
  else none

/-! ## 천체와의 최근접 탐색 -/

/-- 게임이 천체와의 최근접 시각을 찾는 탐색에 주는 값. -/
structure ClosestSearch where
  /-- 탐색을 시작하는 시각. -/
  start : ℝ
  /-- 찾는 시간 범위의 처음. -/
  rangeStart : ℝ
  /-- 찾는 시간 범위의 끝. 두 주기가 같아 게임의 범위에 끝이 없는 때는 이 정의로 말하지 않는다. -/
  rangeEnd : ℝ
  /-- 범위 앞으로 벗어난 첫 걸음을 뒤로 미는 폭. 게임은 범위를 정할 때 쓴 시간(두 궤도 가운데 하나라도 이심률이 1보다
  작으면 회합 주기)의 크기를 쓴다. -/
  span : ℝ
  /-- 두 궤도 가운데 이심률이 1보다 작은 것이 있다. -/
  someClosed : Prop
  /-- 두 물체의 상태를 계산하는 횟수의 한도. 게임의 기본값은 50이다. -/
  maxEvaluations : ℕ

/-- 탐색의 단계. -/
inductive SearchPhase where
  /-- 상대 위치와 상대 속도의 내적이 늘어나는 시각으로 옮기는 중이다. 이 단계의 시각은 찾는 범위를 벗어날 수 있다. -/
  | approach
  /-- 그 시각에 닿아 첫 걸음을 정했다. -/
  | firstStep
  /-- 걸음을 되풀이하는 중이다. -/
  | refine

/-- 탐색이 두 물체의 상태를 마지막으로 계산한 때. -/
structure SearchState where
  phase : SearchPhase
  /-- 상태를 계산한 시각. -/
  time : ℝ
  /-- 그때까지 상태를 계산한 횟수. -/
  evaluations : ℕ
  /-- 그 시각의 상태로 정한 다음 걸음. -/
  step : ℝ

/-- 탐색이 끝난 까닭. -/
inductive SearchEnd where
  /-- 시작 시각이 찾는 범위 밖이라 시작하지 못했다. -/
  | notStarted
  /-- 횟수의 한도에 닿았다. -/
  | limit
  /-- 다음 걸음이 허용 오차 이하다. -/
  | smallStep
  /-- 첫 걸음이 찾는 범위의 처음보다 앞으로 간다. -/
  | rangeStart
  /-- 첫 걸음이 찾는 범위의 끝을 넘는다. -/
  | rangeEnd

/-- 범위 앞으로 벗어난 첫 걸음을 `span`만큼 뒤로 민다. -/
def ClosestSearch.Shifts (q : ClosestSearch) : Prop :=
  q.span ≤ q.rangeEnd - q.rangeStart ∧ q.someClosed

open Classical in
/-- 상태 `s`에서 탐색이 끝난 까닭. 아직 끝나지 않았으면 `none`. 걸음을 정하는 식은 옮기지 않았다. -/
noncomputable def ClosestSearch.stop (q : ClosestSearch) (s : SearchState) : Option SearchEnd :=
  if q.start < q.rangeStart ∨ q.rangeEnd < q.start then some .notStarted
  else if q.maxEvaluations ≤ s.evaluations then some .limit
  else
    match s.phase with
    | .approach => none
    | .firstStep =>
      if s.time + s.step < q.rangeStart then
        if q.Shifts then if |s.step + q.span| ≤ 1 / 10000 then some .smallStep else none
        else some .rangeStart
      else if q.rangeEnd < s.time + s.step then some .rangeEnd
      else if |s.step| ≤ 1 / 10000 then some .smallStep else none
    | .refine => if |s.step| ≤ 1 / 10000 then some .smallStep else none

/-- 탐색이 상태 `s`에서 `reason`으로 끝났을 때 게임이 최근접 거리로 내는 값. 시작하지 못했으면(게임은 −1을 낸다) `none`.
`Approach.closest`에 넣는 값이다.

한도에 닿아 끝나도 같은 모양의 거리를 내므로, 값만으로는 최근접을 찾았는지 알 수 없다. -/
noncomputable def ClosestSearch.closest (q : ClosestSearch) (vessel body : ℝ → State ℝ)
    (s : SearchState) (reason : SearchEnd) : Option ℝ :=
  match reason with
  | .notStarted => none
  | .limit | .smallStep => some (separation vessel body s.time)
  | .rangeStart => some (separation vessel body q.rangeStart)
  | .rangeEnd => some (separation vessel body q.rangeEnd)

end OrbitModel
