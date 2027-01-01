module

public import PowerModel.Generate
public import ControlModel

/-! 전력을 쓰는 장치가 요구하는 양과 모자랄 때의 변화. -/

@[expose] public section

namespace PowerModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-! ## 프레임마다 쓰는 장치 -/

/-- 1초에 `rate`씩 쓰고, 요구한 양의 `threshold`배보다 적게 받으면 모자란 장치. -/
structure Load (α : Type) where
  rate : α
  threshold : α

/-- 한 프레임에 요구하는 양. `share`는 장치가 요구에 곱하는 배율이다. -/
def Load.request (l : Load α) (share frame : α) : α := l.rate * share * frame

def Load.isShort (l : Load α) (share frame received : α) : Bool :=
  OrderedNum.lt received (l.request share frame * greatest l.threshold 0.001)

/-- 스스로 도는 SAS 장치와 센서. 모자란 프레임에는 일하지 않는다. -/
def instrument (rate : α) : Load α := ⟨rate, 0.9⟩

/-- 조종 장치가 동면하지 않을 때 요구하는 양과 받은 양. 상태는 `CommandPart.report`가 정한다. -/
def commandDraw (rate frame received : α) : ControlModel.ResourceDraw α := ⟨rate * frame, received⟩

/-- 자세 제어 휠이 요구에 곱하는 배율. 세 축의 조작은 -1과 1 사이, `limit`은 휠의 제한(0과 1 사이)이다. -/
def wheelShare (pitch roll yaw limit : α) : α :=
  (Num.abs pitch + Num.abs roll + Num.abs yaw) * limit

/-- 휠이 회전력을 낸다. 조금이라도 받으면 줄이지 않고 낸다. -/
def wheelTurns (received : α) : Bool := OrderedNum.lt 0 received

/-- 조명이 한 프레임에 요구하는 양. `isDark`는 깜빡이는 조명의 꺼진 때다. -/
def lightRequest (isOn isDark : Bool) (rate frame : α) : α :=
  if isOn && !isDark then rate * frame else 0

/-- 조명이 이 프레임 뒤에 켜져 있다. 모자라면 꺼지고, 전력이 돌아와도 켜지지 않는다. -/
def lightAfter (isOn isDark : Bool) (rate frame received : α) : Bool :=
  isOn && (isDark || !(Load.mk rate 0.99).isShort 1 frame received)

/-! ## 안테나 -/

/-- 안테나가 묶음 하나를 보내려 한 결과. -/
inductive PacketResult (α : Type) where
  | sent
  /-- 모은 전력 `charge`를 두고 다음 묶음 간격에 나머지를 요구한다. -/
  | held (charge : α)
  /-- 송신을 그만둔다. -/
  | stopped

/-- 묶음 하나의 전력 `cost` 가운데 `charge`를 모은 안테나가 한 프레임에 요구하는 양. -/
def packetRequest (cost charge : α) : α := cost - charge

/-- 안테나가 `packetRequest`를 요구해 `received`를 받은 결과.
`allowsPartial`은 전력이 모자라도 송신을 이어 가는 설정(게임 `xmitIncomplete`)이다. -/
def sendPacket (allowsPartial : Bool) (cost charge received : α) : PacketResult α :=
  let gathered :=
    if OrderedNum.lt received (packetRequest cost charge * 0.999) then charge + received else cost
  if !OrderedNum.lt gathered (cost * 0.95) then .sent
  else if allowsPartial then .held gathered
  else .stopped

/-! ## 연구실 -/

/-- 전력을 쓰는 변환기가 든 전력을 몇 배로 보는지. 프레임이 2초(100배 레일 가속)보다 길 때만 1보다 크다. -/
def converterScale (frame : α) : α :=
  if OrderedNum.lt (0.02 * 100) frame then frame / 0.02 else 1

/-- 전력을 1초에 `rate`씩 쓰는 변환기(연구실)가 한 프레임에 일하는 시간. `stored`는 배터리에 든 양이다. -/
def converterTime (rate stored frame : α) : α :=
  limitTime frame rate (stored * converterScale frame)

/-- 그 변환기가 한 프레임에 배터리에서 요구하는 양. -/
def converterRequest (rate stored frame : α) : α :=
  rate * converterTime rate stored frame / converterScale frame

/-! ## 저절로 끄고 켜기 -/

/-- 전력이 모자라면 저절로 끄고 차면 다시 켜는 설정. -/
structure AutoSwitch (α : Type) where
  /-- 두 값을 용량에 대한 퍼센트로 본다. 거짓이면 전력의 양으로 본다. -/
  isPercent : Bool
  shutOff : α
  startUp : α
  /-- 저절로 켜기를 쓴다(게임 `startUpHandler`). -/
  startsUp : Bool

def AutoSwitch.level (a : AutoSwitch α) (stored capacity : α) : α :=
  if a.isPercent then stored / capacity * 100 else stored

/-- 끄는 조건. `stored`는 그 프레임에 장치가 쓰기 전에 든 양이다. -/
def AutoSwitch.turnsOff (a : AutoSwitch α) (stored capacity : α) : Bool :=
  !OrderedNum.lt a.shutOff (a.level stored capacity)

/-- 꺼진 장치를 켜는 조건. -/
def AutoSwitch.turnsOn (a : AutoSwitch α) (stored capacity : α) : Bool :=
  a.startsUp && !OrderedNum.lt (a.level stored capacity) a.startUp

end PowerModel
