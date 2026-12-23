/-
`R03-R9`의 오라클 실행 파일 `oracle-R03-R9`의 진입점.

줄 형식(입력 파일과 출력 파일의 한 줄이 단계 `dock` 하나의 시작이다. 낱말은 빈칸 하나로 나눈다):
* 입력: `<active_surface> <uncontrollable> <axial> <control> <target>`.
  - `<active_surface>`는 활성 기체가 지상 상황이면 `1`, `<uncontrollable>`은 조종 불가이면 `1`이다(그 밖은 `0`).
  - `<axial>`은 제어 포트를 자기 기준점으로 본 축 방향 거리(m)를 십진수로 쓴 것이다(`-`, 숫자, 있으면 `.`과 숫자.
    예: `-1.5`, `0.00`, `90`). 제어 포트와 불러온 기체의 목표 포트가 함께 있을 때만 쓰인다.
  - `<control>`은 단계 입력이 가리킨 것이 활성 기체의 도킹 포트 모듈이 아니면 `-`, 맞으면 그 포트의 값이다.
  - `<target>`은 목표가 없으면 `none`, 천체이면 `body`, 기체이면 `vessel`, 불러오지 않은 기체의 포트이면 `unloaded`,
    불러온 기체의 포트이면 `port <same_body> <port>`다. `<same_body>`는 목표 기체의 지금 궤도의 천체가 활성 기체의
    지금 궤도의 천체와 같으면 `1`이다.
  - 포트의 값은 `<ready>:<node_types>:<gendered>:<gender_female>:<snap_rotation>:<snap_offset>`이다.
    `<ready>`는 상태가 `Ready`이면 `1`, `<node_types>`는 크기 종류를 `+`로 이은 것(없으면 빈 문자열),
    `<gendered>`·`<gender_female>`·`<snap_rotation>`은 `1`·`0`, `<snap_offset>`은 십진수다.
* 출력: `<result> <changed>`. `<result>`는 단계가 시작될 때 실패로 끝났으면 `failed`, 아니면 `started`,
  `<changed>`는 조종 기준 부품·SAS·RCS 그룹·자세 유지가 모두 그대로이면 `unchanged`, 하나라도 바뀌었으면
  `changed`다.
-/
import DockStart
import Conformance.Oracle

open DockStart

def showBool (b : Bool) : String := if b then "1" else "0"

def parseBool : String → Option Bool
  | "1" => some true
  | "0" => some false
  | _ => none

def showDec (d : Dec) : String :=
  let sign := if d.m < 0 then "-" else ""
  let digits := (toString d.m.natAbs).toList
  if d.e == 0 then sign ++ String.ofList digits
  else
    let padded := List.replicate (d.e + 1 - digits.length) '0' ++ digits
    let k := padded.length - d.e
    sign ++ String.ofList (padded.take k) ++ "." ++ String.ofList (padded.drop k)

def parseDec (s : String) : Option Dec :=
  let neg := s.startsWith "-"
  let body := if neg then String.ofList (s.toList.drop 1) else s
  let signed (n : Nat) : Int := if neg then -(n : Int) else (n : Int)
  match body.splitOn "." with
  | [w] => (Conformance.parseNatArg w).map fun n => { m := signed n, e := 0 }
  | [w, f] =>
    match Conformance.parseNatArg w, Conformance.parseNatArg f with
    | some a, some b => some { m := signed (a * 10 ^ f.length + b), e := f.length }
    | _, _ => none
  | _ => none

def showPort (p : Port) : String :=
  ":".intercalate [showBool p.ready, "+".intercalate p.nodeTypes, showBool p.gendered,
    showBool p.genderFemale, showBool p.snapRotation, showDec p.snapOffset]

def parseTypes (s : String) : List String :=
  if s.isEmpty then [] else s.splitOn "+"

def parsePort (s : String) : Option Port :=
  match s.splitOn ":" with
  | [r, t, g, f, sr, so] =>
    match parseBool r, parseBool g, parseBool f, parseBool sr, parseDec so with
    | some r, some g, some f, some sr, some so =>
      some { ready := r, nodeTypes := parseTypes t, gendered := g, genderFemale := f,
             snapRotation := sr, snapOffset := so }
    | _, _, _, _, _ => none
  | _ => none

def showTgt : Tgt → String
  | .none => "none"
  | .body => "body"
  | .vessel => "vessel"
  | .portUnloaded => "unloaded"
  | .port s p => s!"port {showBool s} {showPort p}"

def showControl : Option Port → String
  | .none => "-"
  | .some p => showPort p

def showInput (x : Input) : String :=
  s!"{showBool x.activeSurface} {showBool x.uncontrollable} {showDec x.axial} {showControl x.control} {showTgt x.target}"

def parseControl (s : String) : Option (Option Port) :=
  if s == "-" then some .none else (parsePort s).map .some

def parseInput (line : String) : Option Input :=
  let mk (a u ax c : String) (t : Option Tgt) : Option Input :=
    match parseBool a, parseBool u, parseDec ax, parseControl c, t with
    | some a, some u, some ax, some c, some t =>
      some { target := t, control := c, activeSurface := a, uncontrollable := u, axial := ax }
    | _, _, _, _, _ => none
  match line.splitOn " " with
  | [a, u, ax, c, "none"] => mk a u ax c (some .none)
  | [a, u, ax, c, "body"] => mk a u ax c (some .body)
  | [a, u, ax, c, "vessel"] => mk a u ax c (some .vessel)
  | [a, u, ax, c, "unloaded"] => mk a u ax c (some .portUnloaded)
  | [a, u, ax, c, "port", s, p] =>
    match parseBool s, parsePort p with
    | some s, some p => mk a u ax c (some (.port s p))
    | _, _ => none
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

def main : List String → IO UInt32 := Conformance.oracleMain codec DockStart.gen DockStart.rel
