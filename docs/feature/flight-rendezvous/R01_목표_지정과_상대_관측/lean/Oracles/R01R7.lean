/-
`R01-R7`의 오라클 실행 파일 `oracle-R01-R7`의 진입점.

줄 형식(입력 파일과 출력 파일의 한 줄이 `set_target` 요청 하나다. 낱말은 빈칸 하나로 나눈다):
* 입력: 요청이 가리킨 대상.
  - `vessel missing` / `vessel active` / `vessel other`: 기체 id를 줌. 그 기체가 없음 / 활성 기체 / 그 밖의 기체.
  - `port missing` / `port unloaded` / `port loaded <active> <docking> <far>`: 부품 id와 모듈 번호를 줌.
    그 부품이 없음 / 불러오지 않은 기체의 부품 / 불러온 기체의 부품. `<active>`는 그 기체가 활성 기체이면 `1`,
    `<docking>`은 그 모듈 번호의 모듈이 도킹 포트 모듈이면 `1`(아니면, 그 번호의 모듈이 없으면 `0`),
    `<far>`는 그 도킹 포트 모듈의 노드 변환이 `R01` 용어 "지정할 수 있는 포트"의 거리보다 멀면 `1`(아니면 `0`.
    `<docking>`이 `0`이면 `0`만 받는다). 그 밖의 값은 읽지 못하는 줄이다.
  - `body missing` / `body main` / `body ancestor` / `body other`: 천체 이름을 줌. 그 천체가 없음 /
    활성 기체 궤도의 천체 / 그 조상 천체 가운데 궤도를 가진 천체(뿌리 천체가 아닌 것) /
    그 밖의 천체(조상인 뿌리 천체 포함).
* 출력: 응답이 `bad_request`이면 `bad_request <reason> <changed>`, 아니면 `other`.
  `<reason>`은 오류 메시지가 알리는 이유로 `missing`(없는 기체 id·부품 id·천체 이름), `active`(활성 기체나
  그 부품), `unloaded`(불러오지 않은 기체의 부품), `not_docking_port`(도킹 포트 모듈이 아닌 모듈 번호),
  `too_far`(`R01` 용어 "지정할 수 있는 포트"의 거리보다 먼 도킹 포트 모듈), `not_targetable_body`(지정할 수 있는 천체가 아닌 천체), 알 수 없으면 `-`다.
  `<changed>`는 목표가 그대로이면 `unchanged`, 바뀌었으면 `changed`다.
-/
import Designation
import Conformance.Oracle

open Designation

def showBool (b : Bool) : String := if b then "1" else "0"

def parseBool : String → Option Bool
  | "1" => some true
  | "0" => some false
  | _ => none

def showTarget : Target → String
  | .vessel .missing => "vessel missing"
  | .vessel .active => "vessel active"
  | .vessel .other => "vessel other"
  | .port .missing => "port missing"
  | .port .unloaded => "port unloaded"
  | .port (.loaded a d f) => s!"port loaded {showBool a} {showBool d} {showBool f}"
  | .body .missing => "body missing"
  | .body .main => "body main"
  | .body .ancestor => "body ancestor"
  | .body .other => "body other"

def parseTarget (line : String) : Option Target :=
  match line.splitOn " " with
  | ["vessel", "missing"] => some (.vessel .missing)
  | ["vessel", "active"] => some (.vessel .active)
  | ["vessel", "other"] => some (.vessel .other)
  | ["port", "missing"] => some (.port .missing)
  | ["port", "unloaded"] => some (.port .unloaded)
  | ["port", "loaded", a, d, f] =>
    match parseBool a, parseBool d, parseBool f with
    | some _, some false, some true => none
    | some a, some d, some f => some (.port (.loaded a d f))
    | _, _, _ => none
  | ["body", "missing"] => some (.body .missing)
  | ["body", "main"] => some (.body .main)
  | ["body", "ancestor"] => some (.body .ancestor)
  | ["body", "other"] => some (.body .other)
  | _ => none

def parseReason : String → Option (Option Reason)
  | "missing" => some (some .missing)
  | "active" => some (some .active)
  | "unloaded" => some (some .unloaded)
  | "not_docking_port" => some (some .notDockingPort)
  | "too_far" => some (some .tooFar)
  | "not_targetable_body" => some (some .notTargetableBody)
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

def codec : Conformance.Codec Target Out :=
  { showInput := showTarget, parseInput := parseTarget, parseOutput := parseOut }

def main : List String → IO UInt32 := Conformance.oracleMain codec Designation.gen Designation.rel
