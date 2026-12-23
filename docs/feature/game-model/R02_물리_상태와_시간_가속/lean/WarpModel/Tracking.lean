namespace WarpModel

/-- 기체를 움직이는 방식. -/
inductive Mode where
  /-- 궤도 요소에서 위치와 속도를 낸다. -/
  | rails
  /-- 물리 엔진이 낸 위치와 속도에서 궤도 요소를 낸다. -/
  | physics
  deriving DecidableEq, Repr

/-- 기체 하나의 궤도 요소와 위치·속도. -/
structure Tracked (Elements Motion : Type) where
  elements : Elements
  motion : Motion

section
variable {Elements Motion Time : Type}

/-- 시각 `t`의 갱신 한 번. `evaluate`는 요소에서 위치·속도를, `fit`은 위치·속도에서 요소를 구하고, `simulated`는
물리 엔진이 낸 위치·속도다. 착륙·착수한 기체와 천체가 바뀌는 갱신은 다루지 않는다. -/
def Tracked.update (evaluate : Elements → Time → Motion) (fit : Motion → Time → Elements)
    (mode : Mode) (simulated : Motion) (t : Time) (s : Tracked Elements Motion) :
    Tracked Elements Motion :=
  match mode with
  | .rails => ⟨s.elements, evaluate s.elements t⟩
  | .physics => ⟨fit simulated t, simulated⟩

/-- `times`의 시각마다 차례로 레일에서 갱신한 결과. -/
def Tracked.coast (evaluate : Elements → Time → Motion) (times : List Time)
    (s : Tracked Elements Motion) : Tracked Elements Motion :=
  times.foldl (fun s t => ⟨s.elements, evaluate s.elements t⟩) s

end

end WarpModel
