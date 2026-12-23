/-
`R02-R9`의 오라클 실행 파일 `oracle-R02-R9`의 진입점.

줄 형식(입력 파일과 출력 파일의 한 줄이 `goal`이 `intercept`나 `closest`인 `create_node` 요청 하나다.
낱말은 빈칸 하나로 나눈다):
* 입력: `<goal> <ref> <target>`.
  `<goal>`은 `intercept`·`closest`, `<ref>`는 기준 궤도가 없으면 `none`, 닫힌 궤도이면 `closed`, 열린 궤도이면 `open`,
  `<target>`은 목표가 없으면 `none`, 천체이면 `body`, 기체·포트이면 `craft <same_body> <surface>`다.
  `<same_body>`는 목표 기체의 지금 궤도의 천체가 기준 궤도의 천체와 같으면 `1`, `<surface>`는 목표 기체가
  지상 상황이면 `1`이다. 그 밖은 `0`.
* 출력: 응답이 `bad_request`이면 `bad_request <reason> <changed>`, 아니면 `other`.
  `<reason>`은 오류 메시지가 알리는 이유로 `no_target`(목표가 없음), `body_target`(목표 종류가 `body`),
  `other_body`(같은 영향권이 아님), `open_orbit`(기준 궤도가 열린 궤도), `target_surface`(목표 기체가 지상 상황),
  알 수 없으면 `-`다. `<changed>`는 노드 목록이 그대로이면 `unchanged`, 바뀌었으면 `changed`다.
-/
import Refusal
import Conformance.Oracle

open Refusal

def showBool (b : Bool) : String := if b then "1" else "0"

def parseBool : String → Option Bool
  | "1" => some true
  | "0" => some false
  | _ => none

def showGoal : Goal → String
  | .intercept => "intercept"
  | .closest => "closest"

def parseGoal : String → Option Goal
  | "intercept" => some .intercept
  | "closest" => some .closest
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

def showTgt : Tgt → String
  | .none => "none"
  | .body => "body"
  | .craft s t => s!"craft {showBool s} {showBool t}"

def showInput (x : Input) : String :=
  s!"{showGoal x.goal} {showRef x.ref} {showTgt x.target}"

def parseInput (line : String) : Option Input :=
  let mk (g r : String) (t : Option Tgt) : Option Input :=
    match parseGoal g, parseRef r, t with
    | some g, some r, some t => some { goal := g, target := t, ref := r }
    | _, _, _ => none
  match line.splitOn " " with
  | [g, r, "none"] => mk g r (some .none)
  | [g, r, "body"] => mk g r (some .body)
  | [g, r, "craft", s, t] =>
    match parseBool s, parseBool t with
    | some s, some t => mk g r (some (.craft s t))
    | _, _ => none
  | _ => none

def parseReason : String → Option (Option Reason)
  | "no_target" => some (some .noTarget)
  | "body_target" => some (some .bodyTarget)
  | "other_body" => some (some .otherBody)
  | "open_orbit" => some (some .openOrbit)
  | "target_surface" => some (some .targetSurface)
  | "-" => some none
  | _ => none

def parseChanged : String → Option Bool
  | "unchanged" => some false
  | "changed" => some true
  | _ => none

def parseOut (line : String) : Option Out :=
  match line.splitOn " " with
  | ["bad_request", r, c] =>
    match parseReason r, parseChanged c with
    | some r, some c => some (.badRequest r c)
    | _, _ => none
  | ["other"] => some .other
  | _ => none

def codec : Conformance.Codec Input Out :=
  { showInput := showInput, parseInput := parseInput, parseOutput := parseOut }

def main : List String → IO UInt32 := Conformance.oracleMain codec Refusal.gen Refusal.rel
