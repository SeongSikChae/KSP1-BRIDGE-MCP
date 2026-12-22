/-
`R02-R1`의 오라클 실행 파일 `oracle-R02-R1`의 진입점.

줄 형식(입력 파일과 출력 파일의 한 줄이 우주센터 장면이 한 번 열릴 때다):
* 입력: `<placement> <frames>`. 둘 다 십진수이고 공백 하나로 나눈다(`SpaceCenterReady.Entry`).
* 출력: 0번 프레임부터 차례로 프레임마다 `1`(그 프레임에 처리하는 요청에서 `R02-R1` 때문에 준비됨을 막음) 또는
  `0`(막지 않음)을 쉼표로 이어 쓴다. 보는 프레임이 없으면 빈 줄이다.
-/
import SpaceCenterReady
import Conformance.Oracle

open SpaceCenterReady

def showEntry (e : Entry) : String := toString e.placement ++ " " ++ toString e.frames

def parseEntry (line : String) : Option Entry :=
  match line.splitOn " " with
  | [p, n] =>
    match Conformance.parseNatArg p, Conformance.parseNatArg n with
    | some p, some n => some { placement := p, frames := n }
    | _, _ => none
  | _ => none

def parseFlag : String → Option Bool
  | "1" => some true
  | "0" => some false
  | _ => none

def parseFlags (line : String) : Option (List Bool) :=
  if line.isEmpty then some [] else (line.splitOn ",").mapM parseFlag

def codec : Conformance.Codec Entry (List Bool) :=
  { showInput := showEntry, parseInput := parseEntry, parseOutput := parseFlags }

def main : List String → IO UInt32 := Conformance.oracleMain codec SpaceCenterReady.gen SpaceCenterReady.rel
