/-
`R01-R15`의 오라클 실행 파일 `oracle-R01-R15`의 진입점.

줄 형식(낱말은 빈칸 하나로 나눈다. 수와 자기 기준의 모양은 `RelativeText.lean` 머리말):
* 입력: `<kind> <자기 기준> <목표 위치> <목표 축>`. `<kind>`는 `vessel`·`port`·`body`(목표 축은 `port`일 때만 쓰인다).
* 출력: `port`가 null이면 `null`, 아니면 `<axial_distance_m> <lateral_offset_m> <axis_angle_deg>`.
-/
import Relative
import RelativeText
import Conformance.Oracle

open Relative

def showKind : Kind → String
  | .vessel => "vessel"
  | .port => "port"
  | .body => "body"

def parseKind : String → Option Kind
  | "vessel" => some .vessel
  | "port" => some .port
  | "body" => some .body
  | _ => none

def showIn15 (x : In15) : String :=
  " ".intercalate [showKind x.kind, showSelf x.self, showV x.targetPos, showV x.targetAxis]

def parseIn15 (line : String) : Option In15 :=
  match words line with
  | k :: ws => do
    let kind ← parseKind k
    let (s, ws) ← takeSelf ws
    let (tp, ws) ← takeV ws
    let (ax, ws) ← takeV ws
    if ws.isEmpty then some { kind := kind, self := s, targetPos := tp, targetAxis := ax } else none
  | [] => none

def parseOut15 (line : String) : Option Out15 :=
  match words line with
  | ["null"] => some none
  | [a, l, g] =>
    match parseDec a, parseDec l, parseDec g with
    | some a, some l, some g => some (some { axial := a, lateral := l, angle := g })
    | _, _, _ => none
  | _ => none

def codec : Conformance.Codec In15 Out15 :=
  { showInput := showIn15, parseInput := parseIn15, parseOutput := parseOut15 }

def main : List String → IO UInt32 := Conformance.oracleMain codec Relative.gen15 Relative.rel15
