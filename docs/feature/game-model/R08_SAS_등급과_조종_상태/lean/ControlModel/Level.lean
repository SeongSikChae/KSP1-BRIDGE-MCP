module

/-! 조종 수준, 조종원의 상태, 그 상태에 드는 통신과 승무원. -/

@[expose] public section

namespace ControlModel

/-- 조종 수준(게임 `Vessel.ControlLevel`). -/
inductive ControlLevel where
  | none
  | partialUnmanned
  | partialManned
  | full
  deriving DecidableEq, Repr

/-- 클수록 더 조종할 수 있다. -/
def ControlLevel.rank : ControlLevel → Nat
  | .none => 0
  | .partialUnmanned => 1
  | .partialManned => 2
  | .full => 3

def ControlLevel.higher (a b : ControlLevel) : ControlLevel := if a.rank < b.rank then b else a

def highestLevel (levels : List ControlLevel) : ControlLevel := levels.foldl .higher .none

/-- 조종원의 상태(게임 `CommNet.VesselControlState`). 무인과 유인에 저마다 조종 불가, 일부, 전부가 있다. -/
inductive SourceState where
  | none
  | probe
  | kerbal
  | probePartial
  | kerbalPartial
  | probeFull
  | kerbalFull
  deriving DecidableEq, Repr

/-- 게임이 상태에 붙인 숫자. 비트 2는 무인, 4는 유인, 8은 일부, 16은 전부다. -/
def SourceState.code : SourceState → Nat
  | .none => 0
  | .probe => 2
  | .kerbal => 4
  | .probePartial => 2 + 8
  | .kerbalPartial => 4 + 8
  | .probeFull => 2 + 16
  | .kerbalFull => 4 + 16

/-- 상태의 숫자를 푼 수준. -/
def SourceState.level (s : SourceState) : ControlLevel :=
  if s.code &&& 16 ≠ 0 then .full
  else if s.code &&& 8 = 0 then .none
  else if s.code &&& 4 ≠ 0 then .partialManned
  else .partialUnmanned

def SourceState.higher (a b : SourceState) : SourceState := if a.code < b.code then b else a

def highestState (states : List SourceState) : SourceState := states.foldl .higher .none

/-- 기체의 통신. -/
structure Signal where
  /-- 게임이 통신망을 쓴다(난이도 설정 `EnableCommNet`). -/
  usesNetwork : Bool
  /-- 무인 조종에 신호가 필요하다(난이도 설정 `requireSignalForControl`). -/
  isRequired : Bool
  /-- 기체에 통신 객체가 있다. 깃발, 잔해, 지상 실험 장치 같은 종류의 기체에는 없다. -/
  hasNode : Bool
  /-- 통신 객체가 이어져 있다. -/
  isConnected : Bool

/-- 부품이나 좌석에 탄 사람. -/
structure CrewMember where
  isTourist : Bool
  /-- 기절해 있다. -/
  isInactive : Bool
  /-- 기체를 온전히 조종하는 효과(게임 `FullVesselControlSkill`)가 있다. 순정에서는 조종사다. -/
  isPilot : Bool

end ControlModel
