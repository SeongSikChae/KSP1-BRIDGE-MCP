/-
`R01-R6`의 오라클 실행 파일 `oracle-R01-R6`의 진입점.

줄 형식(입력 파일과 출력 파일의 한 줄이 `set_target` 요청 하나다. 낱말은 빈칸 하나로 나눈다):
* 입력: `<vessel_id> <part_id> <module_index> <body> <unknown>`.
  앞의 넷은 그 입력에 준 값이다: `-`(주지 않음 또는 JSON `null`), 십진 정수(음수는 앞에 `-`. 정수인 JSON 수),
  `frac`(정수가 아닌 JSON 수), `str`(JSON 문자열), `other`(참·거짓, 객체, 배열).
  `<unknown>`은 네 이름 밖의 입력 이름이 있으면 `1`, 없으면 `0`이다.
* 출력: 응답이 `bad_request`이면 `bad_request unchanged`(목표가 그대로) 또는 `bad_request changed`(목표가 바뀜),
  `bad_request`가 아닌 응답(성공, `not_ready`)이면 `other`.
-/
import Request
import Conformance.Oracle

open Request

def showInt (n : Int) : String :=
  if n < 0 then "-" ++ toString n.natAbs else toString n.natAbs

def parseInt (s : String) : Option Int :=
  if s.startsWith "-" then
    (Conformance.parseNatArg (String.ofList (s.toList.drop 1))).map fun n => -(n : Int)
  else
    (Conformance.parseNatArg s).map fun n => (n : Int)

def showVal : Val → String
  | .absent => "-"
  | .int n => showInt n
  | .frac => "frac"
  | .str => "str"
  | .other => "other"

def parseVal : String → Option Val
  | "-" => some .absent
  | "frac" => some .frac
  | "str" => some .str
  | "other" => some .other
  | s => (parseInt s).map .int

def showBool (b : Bool) : String := if b then "1" else "0"

def parseBool : String → Option Bool
  | "1" => some true
  | "0" => some false
  | _ => none

def showReq (r : Req) : String :=
  " ".intercalate [showVal r.vesselId, showVal r.partId, showVal r.moduleIndex, showVal r.body,
    showBool r.unknown]

def parseReq (line : String) : Option Req :=
  match line.splitOn " " with
  | [a, b, c, d, e] =>
    match parseVal a, parseVal b, parseVal c, parseVal d, parseBool e with
    | some a, some b, some c, some d, some e =>
      some { vesselId := a, partId := b, moduleIndex := c, body := d, unknown := e }
    | _, _, _, _, _ => none
  | _ => none

def parseOut : String → Option Out
  | "bad_request unchanged" => some (.badRequest false)
  | "bad_request changed" => some (.badRequest true)
  | "other" => some .other
  | _ => none

def codec : Conformance.Codec Req Out :=
  { showInput := showReq, parseInput := parseReq, parseOutput := parseOut }

def main : List String → IO UInt32 := Conformance.oracleMain codec Request.gen Request.rel
