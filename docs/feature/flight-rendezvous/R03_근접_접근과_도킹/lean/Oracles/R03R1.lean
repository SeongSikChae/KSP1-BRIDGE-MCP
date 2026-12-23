/-
`R03-R1`의 오라클 실행 파일 `oracle-R03-R1`의 진입점.

줄 형식(입력 파일과 출력 파일의 한 줄이 단계 `approach` 하나의 시작이다. 낱말은 빈칸 하나로 나눈다):
* 입력: `<active_surface> <uncontrollable> <engine_on> <target>`.
  `<active_surface>`는 활성 기체가 지상 상황이면 `1`, `<uncontrollable>`은 조종 불가이면 `1`, `<engine_on>`은
  켜진 엔진이 있으면 `1`이다. `<target>`은 목표가 없으면 `none`, 천체이면 `body`, 기체·포트이면
  `craft <loaded> <same_body> <surface>`다(`<loaded>`는 목표 기체가 불러온 기체이면 `1`, `<same_body>`는 목표 기체의
  지금 궤도의 천체가 활성 기체의 지금 궤도의 천체와 같으면 `1`, `<surface>`는 목표 기체가 지상 상황이면 `1`).
  그 밖은 `0`.
* 출력: `<result> <changed>`. `<result>`는 단계가 시작될 때 실패로 끝났으면 `failed`, 아니면 `started`,
  `<changed>`는 스로틀·SAS·자세 유지가 모두 그대로이면 `unchanged`, 하나라도 바뀌었으면 `changed`다.
-/
import ApproachStart
import Conformance.Oracle

open ApproachStart

def showBool (b : Bool) : String := if b then "1" else "0"

def parseBool : String → Option Bool
  | "1" => some true
  | "0" => some false
  | _ => none

def showTgt : Tgt → String
  | .none => "none"
  | .body => "body"
  | .craft l s t => s!"craft {showBool l} {showBool s} {showBool t}"

def showInput (x : Input) : String :=
  s!"{showBool x.activeSurface} {showBool x.uncontrollable} {showBool x.engineOn} {showTgt x.target}"

def parseInput (line : String) : Option Input :=
  let mk (a u e : String) (t : Option Tgt) : Option Input :=
    match parseBool a, parseBool u, parseBool e, t with
    | some a, some u, some e, some t =>
      some { target := t, activeSurface := a, uncontrollable := u, engineOn := e }
    | _, _, _, _ => none
  match line.splitOn " " with
  | [a, u, e, "none"] => mk a u e (some .none)
  | [a, u, e, "body"] => mk a u e (some .body)
  | [a, u, e, "craft", l, s, t] =>
    match parseBool l, parseBool s, parseBool t with
    | some l, some s, some t => mk a u e (some (.craft l s t))
    | _, _, _ => none
  | _ => none

def parseOut (line : String) : Option Out :=
  match line.splitOn " " with
  | [r, c] =>
    let failed : Option Bool :=
      match r with
      | "failed" => some true
      | "started" => some false
      | _ => none
    let changed : Option Bool :=
      match c with
      | "unchanged" => some false
      | "changed" => some true
      | _ => none
    match failed, changed with
    | some f, some c => some { failed := f, changed := c }
    | _, _ => none
  | _ => none

def codec : Conformance.Codec Input Out :=
  { showInput := showInput, parseInput := parseInput, parseOutput := parseOut }

def main : List String → IO UInt32 := Conformance.oracleMain codec ApproachStart.gen ApproachStart.rel
