module

public import OrbitModel.Conic

/-! 모델의 정의를 `Float`로 계산해 게임에서 읽은 값과 견주는 데 쓴다. 이각을 구하는 반복은 계산용이며 게임의
풀이 과정을 옮긴 것이 아니다. -/

@[expose] public section

namespace OrbitModel

/-- `step`을 `n`번 되풀이한다. -/
def iterate (step : Float → Float) : Nat → Float → Float
  | 0, x => x
  | n + 1, x => iterate step n (step x)

/-- 평균 근점 이각 `m`을 0 이상 2π 미만으로 감은 값의 이심 근점 이각. -/
def solveEllipse (e m : Float) : Float :=
  let turn := 2 * Num.pi
  let wrapped := m - turn * (m / turn).floor
  iterate (fun x => x - (ellipseMeanAnomaly e x - wrapped) / (1 - e * x.cos)) 60 Num.pi

/-- 평균 근점 이각 `m`의 쌍곡선 이각. 시작값은 `sinh H ≥ H + H³/6`에서 나온, 근보다 0에서 먼 값이다. -/
def solveHyperbola (e m : Float) : Float :=
  iterate (fun x => x - (hyperbolaMeanAnomaly e x - m) / (e * x.cosh - 1)) 200 (6 * m / e).cbrt

/-- 시각 `t`의 위치와 속도. -/
def Elements.evaluate (mu : Float) (el : Elements Float) (t : Float) : State Float :=
  let m := el.meanAnomalyAt mu t
  if el.eccentricity < 1 then el.ellipseState mu (solveEllipse el.eccentricity m)
  else el.hyperbolaState mu (solveHyperbola el.eccentricity m)

end OrbitModel
