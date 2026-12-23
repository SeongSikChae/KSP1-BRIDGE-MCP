/-
`R01-R14`의 오라클 실행 파일 `oracle-R01-R14`의 진입점.

줄 형식(낱말은 빈칸 하나로 나눈다. 수와 자기 기준의 모양은 `RelativeText.lean` 머리말):
* 입력: 목표가 없으면 `none`. 있으면 `<자기 기준> <목표 위치> <활성 기체 절대 속도> <목표 절대 속도>`.
* 출력: 목표가 없을 때의 응답이면 `null null null`, 아니면 `<distance_m> <relative_speed_mps> <closing_speed_mps>`.
-/
import Relative
import RelativeText
import Conformance.Oracle

open Relative

def showIn14 : In14 → String
  | none => "none"
  | some x => " ".intercalate [showSelf x.self, showV x.targetPos, showV x.activeVel, showV x.targetVel]

def parseIn14 (line : String) : Option In14 :=
  match words line with
  | ["none"] => some none
  | ws => do
    let (s, ws) ← takeSelf ws
    let (tp, ws) ← takeV ws
    let (va, ws) ← takeV ws
    let (vt, ws) ← takeV ws
    if ws.isEmpty then some (some { self := s, targetPos := tp, activeVel := va, targetVel := vt }) else none

def parseOut14 (line : String) : Option Out14 :=
  match words line with
  | ["null", "null", "null"] => some none
  | [d, s, c] =>
    match parseDec d, parseDec s, parseDec c with
    | some d, some s, some c => some (some { dist := d, speed := s, closing := c })
    | _, _, _ => none
  | _ => none

def codec : Conformance.Codec In14 Out14 :=
  { showInput := showIn14, parseInput := parseIn14, parseOutput := parseOut14 }

def main : List String → IO UInt32 := Conformance.oracleMain codec Relative.gen14 Relative.rel14
