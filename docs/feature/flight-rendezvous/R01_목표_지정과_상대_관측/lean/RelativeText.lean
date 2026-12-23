/-
`R01-R14`·`R01-R15` 오라클의 줄 형식에 쓰는 십진수 읽기·쓰기와 입력 낱말 묶음. Lean 기본 라이브러리만 쓴다.

* 수: 부호(`-` 또는 없음), 숫자, 선택으로 `.`과 숫자, 선택으로 `E`(또는 `e`)와 부호 있는 지수.
  C#의 `double.ToString("R", CultureInfo.InvariantCulture)`가 내는 모양(`1E-05`, `-12.5`, `3`)을 읽는다.
* 벡터: 수 셋(x y z).
* 자기 기준: `port <노드 위치> <노드 앞 방향> <조종 기준 위치> <조종 기준 up>` 또는
  `ref <조종 기준 위치> <조종 기준 up>`.
-/
import Relative

namespace Relative

def digitsNat (cs : List Char) : Option Nat :=
  if cs.isEmpty || !cs.all Char.isDigit then none
  else some (cs.foldl (fun n c => 10 * n + (c.toNat - '0'.toNat)) 0)

def pow10 (e : Int) : Rat :=
  if e ≥ 0 then ((10 ^ e.toNat : Nat) : Rat) else 1 / ((10 ^ (-e).toNat : Nat) : Rat)

def parseDec (s : String) : Option Rat :=
  let (neg, cs) : Bool × List Char :=
    match s.toList with
    | '-' :: r => (true, r)
    | r => (false, r)
  let (mant, expPart) := cs.span (fun c => c != 'e' && c != 'E')
  let ex : Option Int :=
    match expPart with
    | [] => some 0
    | _ :: '-' :: d => (digitsNat d).map (fun n => -(n : Int))
    | _ :: '+' :: d => (digitsNat d).map (fun n => (n : Int))
    | _ :: d => (digitsNat d).map (fun n => (n : Int))
  let (ip, rest) := mant.span (· != '.')
  let fp := rest.drop 1
  let okShape := !ip.isEmpty && (rest.isEmpty || !fp.isEmpty)
  match ex, digitsNat (ip ++ fp) with
  | some e, some n =>
    if !okShape then none
    else
      let q : Rat := (n : Rat) * pow10 (e - fp.length)
      some (if neg then -q else q)
  | _, _ => none

/-- 분모가 10^k(k ≤ 12)를 나누면 정확한 십진수로, 아니면 `toString`으로 쓴다(생성기는 앞의 경우만 낸다). -/
def showDec (q : Rat) : String :=
  match (List.range 13).find? (fun k => (q * ((10 ^ k : Nat) : Rat)).den == 1) with
  | some k =>
    let n := (q * ((10 ^ k : Nat) : Rat)).num
    let ds := (toString n.natAbs).toList
    let ds := List.replicate (k + 1 - ds.length) '0' ++ ds
    let body :=
      if k == 0 then String.ofList ds
      else String.ofList (ds.take (ds.length - k)) ++ "." ++ String.ofList (ds.drop (ds.length - k))
    (if n < 0 then "-" else "") ++ body
  | none => toString q

def showV (v : V3) : String := " ".intercalate [showDec v.x, showDec v.y, showDec v.z]

def showSelf (s : Self) : String :=
  match s.port with
  | some (p, f) => " ".intercalate ["port", showV p, showV f, showV s.refPos, showV s.refUp]
  | none => " ".intercalate ["ref", showV s.refPos, showV s.refUp]

/-- 낱말 목록 앞에서 벡터 하나를 읽고 남은 낱말을 돌려준다. -/
def takeV : List String → Option (V3 × List String)
  | a :: b :: c :: rest =>
    match parseDec a, parseDec b, parseDec c with
    | some x, some y, some z => some (⟨x, y, z⟩, rest)
    | _, _, _ => none
  | _ => none

def takeSelf : List String → Option (Self × List String)
  | "port" :: rest => do
    let (p, rest) ← takeV rest
    let (f, rest) ← takeV rest
    let (rp, rest) ← takeV rest
    let (ru, rest) ← takeV rest
    return ({ port := some (p, f), refPos := rp, refUp := ru }, rest)
  | "ref" :: rest => do
    let (rp, rest) ← takeV rest
    let (ru, rest) ← takeV rest
    return ({ port := none, refPos := rp, refUp := ru }, rest)
  | _ => none

def words (line : String) : List String := line.splitOn " "

end Relative
