/-
`R01-R17`의 오라클 실행 파일 `oracle-R01-R17`의 진입점.

줄 형식(입력 파일과 출력 파일의 한 줄이 목표가 있을 때 부른 `get_target` 하나다. 낱말은 빈칸 하나로 나눈다):
* 입력: `body`(목표 종류 `body`), 또는
  `<kind> <ref> <same_body> <active_surface> <target_surface>`.
  `<kind>`는 `vessel`·`port`, `<ref>`는 기준 궤도가 없으면 `none`, 닫힌 궤도이면 `closed`, 열린 궤도이면 `open`,
  `<same_body>`는 목표 기체의 지금 궤도의 천체가 기준 궤도의 천체와 같으면 `1`(기준 궤도가 없으면 쓰이지 않는다),
  `<active_surface>`·`<target_surface>`는 활성 기체·목표 기체가 지상 상황이면 `1`이다. 그 밖은 `0`.
* 출력: `<closest> <closest_unavailable>`. `<closest>`는 응답의 `closest`가 null이면 `null`, 아니면 `present`,
  `<closest_unavailable>`은 그 값(`body_target`, `no_orbit`, `other_body`, `open_orbit`, `surface`) 또는 `null`.
-/
import Closest
import Conformance.Oracle

open Closest

def showBool (b : Bool) : String := if b then "1" else "0"

def parseBool : String → Option Bool
  | "1" => some true
  | "0" => some false
  | _ => none

def showKind : Kind → String
  | .vessel => "vessel"
  | .port => "port"

def parseKind : String → Option Kind
  | "vessel" => some .vessel
  | "port" => some .port
  | _ => none

def showRef : Ref → String
  | .none => "none"
  | .closed => "closed"
  | .opened => "open"

def parseRef : String → Option Ref
  | "none" => some .none
  | "closed" => some .closed
  | "open" => some .opened
  | _ => none

def showTarget : Target → String
  | .body => "body"
  | .craft k ref same as ts =>
    " ".intercalate [showKind k, showRef ref, showBool same, showBool as, showBool ts]

def parseTarget (line : String) : Option Target :=
  match line.splitOn " " with
  | ["body"] => some .body
  | [k, r, s, a, t] =>
    match parseKind k, parseRef r, parseBool s, parseBool a, parseBool t with
    | some k, some r, some s, some a, some t => some (.craft k r s a t)
    | _, _, _, _, _ => none
  | _ => none

def parseCode : String → Option (Option Code)
  | "body_target" => some (some .bodyTarget)
  | "no_orbit" => some (some .noOrbit)
  | "other_body" => some (some .otherBody)
  | "open_orbit" => some (some .openOrbit)
  | "surface" => some (some .surface)
  | "null" => some none
  | _ => none

def parseOut (line : String) : Option Out :=
  match line.splitOn " " with
  | [c, u] =>
    let present : Option Bool :=
      match c with
      | "null" => some false
      | "present" => some true
      | _ => none
    match present, parseCode u with
    | some p, some u => some { closestPresent := p, code := u }
    | _, _ => none
  | _ => none

def codec : Conformance.Codec Target Out :=
  { showInput := showTarget, parseInput := parseTarget, parseOutput := parseOut }

def main : List String → IO UInt32 := Conformance.oracleMain codec Closest.gen Closest.rel
