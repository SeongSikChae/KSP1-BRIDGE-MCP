/-
`R01-R5`의 오라클 실행 파일 `oracle-R01-R5`의 진입점.

줄 형식(입력 파일과 출력 파일의 한 줄이 한 계획이다):
* 입력: 기록 판정 프레임의 상황을 차례대로 게임 상황 이름(`LANDED`, `SPLASHED`, `PRELAUNCH`, `FLYING`,
  `SUB_ORBITAL`, `ORBITING`, `ESCAPING`, `DOCKED`)으로 쉼표로 이어 쓴다. 프레임이 없으면 빈 줄이다.
* 출력: 입력의 프레임마다 `<n>:<m>`(n = 그 프레임에 남긴 `touchdown` 가운데 그 계획 번호를 단 것의 개수,
  m = 다른 계획 번호를 달았거나 계획 번호가 없는 것의 개수, 십진수)를 쉼표로 이어 쓴다. 프레임이 없으면 빈 줄이다.
-/
import Touchdown
import Conformance.Oracle

open Touchdown

def situationName : Situation → String
  | .landed => "LANDED"
  | .splashed => "SPLASHED"
  | .prelaunch => "PRELAUNCH"
  | .flying => "FLYING"
  | .subOrbital => "SUB_ORBITAL"
  | .orbiting => "ORBITING"
  | .escaping => "ESCAPING"
  | .docked => "DOCKED"

def parseSituation : String → Option Situation
  | "LANDED" => some .landed
  | "SPLASHED" => some .splashed
  | "PRELAUNCH" => some .prelaunch
  | "FLYING" => some .flying
  | "SUB_ORBITAL" => some .subOrbital
  | "ORBITING" => some .orbiting
  | "ESCAPING" => some .escaping
  | "DOCKED" => some .docked
  | _ => none

def showFrames (fs : List Situation) : String := ",".intercalate (fs.map situationName)

def parseFrames (line : String) : Option (List Situation) :=
  if line.isEmpty then some [] else (line.splitOn ",").mapM parseSituation

def parseCounts (part : String) : Option (Nat × Nat) :=
  match part.splitOn ":" with
  | [n, m] =>
    match Conformance.parseNatArg n, Conformance.parseNatArg m with
    | some n, some m => some (n, m)
    | _, _ => none
  | _ => none

def parseOutputLine (line : String) : Option (List (Nat × Nat)) :=
  if line.isEmpty then some [] else (line.splitOn ",").mapM parseCounts

def codec : Conformance.Codec (List Situation) (List (Nat × Nat)) :=
  { showInput := showFrames, parseInput := parseFrames, parseOutput := parseOutputLine }

def main : List String → IO UInt32 := Conformance.oracleMain codec Touchdown.gen Touchdown.rel
