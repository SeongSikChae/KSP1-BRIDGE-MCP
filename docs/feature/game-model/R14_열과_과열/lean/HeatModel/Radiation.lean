module

public import HeatModel.Convection

/-! 복사로 내보내는 열과 태양·천체에서 받는 열. 넓이는 m², 태양과 천체의 열의 세기는 W/m², 부품이 주고받는 열은 kW다. -/

@[expose] public section

namespace HeatModel

open OrbitModel AeroModel DescentModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 두 표면이 받거나 내보내는 열. -/
structure SkinHeat (α : Type) where
  exposed : α
  shaded : α

def fourthPower (x : α) : α :=
  let square := x * x
  square * square

/-! ## 배경과 방출 -/

/-- 배경이 우주로 보이는 비율. 짙은 공기일수록 0에 가깝다. -/
def Stream.spaceShare (s : Stream α) (rules : HeatRules α) : α :=
  let square := s.mach * s.mach
  let density := if OrderedNum.lt 1 s.mach then
    (rules.adiabaticIndex + 1) * square / (2 + (rules.adiabaticIndex - 1) * square) * s.density
  else s.density
  if OrderedNum.lt density 0.0625 then 1 - Num.sqrt (Num.sqrt density)
  else if OrderedNum.lt density 0.25 then 0.75 - Num.sqrt density
  else 0.0625 / density

/-- 두 표면이 보는 배경의 온도. -/
def Stream.background (s : Stream α) (rules : HeatRules α) (cover : ShockCover α) : SkinHeat α :=
  let behind (temperature : α) := blend temperature spaceTemperature (s.spaceShare rules)
  let still := behind s.ambientTemperature
  ⟨blend still (behind (s.airflow rules).externalTemperature) cover.temperature, still⟩

/-- 온도 `temperature`인 표면이 온도 `background`인 배경으로 내보내는 열. -/
def HeatPart.emission (p : HeatPart α) (area temperature background : α) : α :=
  (fourthPower temperature - fourthPower background) * stefanBoltzmann *
    (p.emissivity * 0.001) * area

/-! ## 태양과 천체 -/

/-- 태양이 내는 빛의 세기(W). `homeOrbit`은 Kerbin 궤도의 긴반지름(m)이다. -/
def solarLuminosity (homeOrbit : α) : α := homeOrbit * homeOrbit * 4 * Num.pi * 1360

/-- 태양에서 `distance`(m) 떨어진 곳의 햇빛. -/
def solarFlux (luminosity distance : α) : α := luminosity / (Num.pi * 4 * distance * distance)

/-- 공기를 지난 햇빛의 비율. `seaDensity`는 Kerbin 해면의 밀도, `airDepth`는 천체의 `radiusAtmoFactor`,
`sunHeight`는 태양의 방향과 위쪽 방향이 이루는 각의 코사인이다. -/
def sunlightShare (seaDensity airDepth sunHeight density : α) : α :=
  let rise := airDepth * sunHeight
  let airMass := if OrderedNum.lt rise 0 then Num.sqrt (2 * airDepth + 1)
    else Num.sqrt (rise * rise + 2 * airDepth + 1) - rise
  let clear := (1 - 0.15) * seaDensity
  clear / (clear + density * airMass * 0.15)

/-- 공기를 지난 햇빛. 게임은 햇빛을 화면을 그릴 때 새로 구하고, 공기를 지난 비율 `share`는 물리 프레임마다 그 값에 거듭
곱한다. `frames`는 마지막으로 화면을 그린 뒤 지난 물리 프레임의 수다(1부터). -/
def airLight (light share : α) : Nat → α
  | 0 => light
  | frames + 1 => airLight light share frames * share

/-- 기체를 데우는 천체. -/
structure WarmBody (α : Type) where
  /-- 기체에서 보이는 표면의 온도. -/
  temperature : α
  emissivity : α
  /-- 햇빛을 되비추는 비율. -/
  albedo : α
  /-- m. -/
  radius : α

/-- 고도 `altitude`(m)에서 천체가 내보내고 되비추는 열의 세기. `sunlight`는 천체의 중심에 오는 햇빛이다. -/
def WarmBody.flux (b : WarmBody α) (sunlight sunHeight altitude : α) : α :=
  let distance := b.radius + altitude
  let spread := least (b.radius * b.radius / (distance * distance)) 1
  stefanBoltzmann * b.emissivity * fourthPower b.temperature * spread +
    sunlight * 0.5 * (sunHeight + 1) * b.albedo * spread

/-- 한 방향에서 부품에 오는 열. -/
structure Light (α : Type) where
  /-- W/m². -/
  flux : α
  /-- 그 방향에서 보이는 부품의 넓이. 가린 부품의 몫은 뺀 것이다. -/
  area : α
  /-- 그 방향과 진행 방향이 이루는 각의 코사인. -/
  heading : α

/-- 부품이 한 방향의 열을 두 표면에 나누어 받은 것. -/
def HeatPart.receive (p : HeatPart α) (radiating : α) (share : Option α) (light : Light α) :
    SkinHeat α :=
  let strength := p.absorptivity * 0.001 * light.flux
  match share with
  | none => ⟨strength * light.area, 0⟩
  | some f =>
    let toward := (light.heading + 1) * 0.5
    let exposed := least light.area (f * surfaceArea radiating * toward)
    let shaded := least (light.area - exposed) (radiating * (1 - f) * (1 - toward))
    ⟨strength * exposed, strength * shaded⟩

/-- 태양과 천체에서 받는 열. `sun`의 세기는 공기를 지난 햇빛(`airLight`)이고, `body`의 세기는 공기에 막히기 전의 것이다. -/
def HeatPart.absorbed (p : HeatPart α) (isShielded : Bool) (radiating spaceShare : α)
    (share : Option α) (sun body : Light α) : SkinHeat α :=
  if isShielded then ⟨0, 0⟩
  else
    let fromSun := p.receive radiating share sun
    let fromBody := p.receive radiating share { body with flux := blend 0 body.flux spaceShare }
    ⟨fromSun.exposed + fromBody.exposed, fromSun.shaded + fromBody.shaded⟩

end HeatModel
