---
출처: R04-R15, R04-R16, R04-R18, D04_01, C04-I4
상태: 끝남
태스크 검토: 끝남(6회차, 2026-12-13)
구현 후 검토: 끝남(2회차, 2026-12-13)
---

# T04_03 `debug_launch`의 에디터 배치 이어받기

이 태스크가 하는 일: 에디터 장면에서 `debug_launch`를 부르면 에디터 배치(`T04_01`의 `editor_assign_crew`로 정한 것)를 발사하는 기체에 태운다. 발사하는 craft의 부품 가운데 지금 에디터 기체에 부품 id와 부품 이름이 함께 같은 부품은 에디터 배치의 그 부품 자리대로 태우고 빈자리는 빈 채로 둔다(`R04-R15`). 그렇지 않은 부품(같은 id의 부품이 없거나 이름이 다름)에만 craft의 부품 순서대로 게임 기본 채우기로 태우되, 에디터 배치에 든 승무원은 고르지 않고 조종사 우선 없이 명단 순서로 고르며 자동 고용은 게임 설정과 게임의 모자람 계산을 따른다(`R04-R16`). `debug_launch` 도구 설명에는 에디터 장면에서 부르면 에디터 배치를 이어받고 그 밖의 장면에서는 게임 기본 채우기로 태운다는 것을 적는다(`R04-R18`). 입력·출력·오류는 바뀌지 않는다(`C04-I4`). 에디터가 아닌 장면의 `debug_launch`는 지금과 같다. 이 태스크가 끝나면 `editor_save` → `debug_launch`로 에디터에서 정한 승무원 그대로 발사한다. 앉히기·내리기 도구(`T04_01`)와 편집 뒤 배치 유지(`T04_02`)는 이 태스크에서 하지 않는다. 자동 고용으로 몇 명을 고용하는지는 승인 문서가 정하지 않았으므로 이 태스크는 값을 정하지 않는다(위험 5).

## 읽을 것

- 요구사항: `R04-R15`, `R04-R16`, `R04-R18`(`R04-R22`는 폐기)
- 수용 기준: `R04-A16`, `R04-A18`, `R04-A19`, `R04-A20`, `R04-A21`, `R04-A23`, `R04-A32`(`R04-A29`·`R04-A31`은 폐기)
- 결정: `D04_01`(결정 절 전체와 전제 1~5·9~10·13~15)
- 계약: `C04-I4`(이어받는 것: `C04-E1`의 `parts`의 부품 `id`·`name`과 `seats`의 `seat`·`crew`)
- `T04_01`의 "고칠 파일"(`CrewLayout`, 에디터 배치를 읽는 것)과 "게임 확인 순서" 2~3단계(1단계의 명단 자료 R은 이 문서 0단계가 기준 세이브로 정한다)
- 작업 문서 `.git/sdd/assembly-reinforce/exec-check-r6.md`(실행 확인: 발사한 기체를 `debug_save`로 저장한 세이브 파일에서 부품의 `name`·`cid`·`crew`와 명단 `KERBAL`의 `idx`를 읽은 방법, 발사대에 남은 시험 기체)
- 기존 코드(이 문서를 쓰며 읽음): `src/KspBridge.Mod.Modules.Debug/DebugModule.cs` `Launch` 140~164(`FromConfigNode(node)`로 빈 배치를 만들고 `DefaultCrewForVessel(node, manifest)`를 부른 결과를 `FlightDriver.StartWithNewLaunch`에 넘김), `FindCraft` 406~420. `src/KspBridge.Server.Modules.Debug/DebugTools.cs` 22~23행 `debug_launch` 설명("... to the launch site with default crew. Loads the flight scene; then call wait_ready; ..."), `debug_save` 설명(비행 장면에서만, 102~106행), `debug_load` 설명(비행 세이브만, 117~122행)
- 게임 코드(`ilspycmd -p` 디컴파일 형식별 파일. 이 문서를 쓰며 읽음. 줄 번호는 `D04_01` 전제 표와 같다)
  - `KerbalRoster.cs` `DefaultCrewForVessel(vesselNode, previous, autohire, usePreviousVCMToFill)` 1369~1976: 넘긴 노드의 `PART`만 읽어 만든다(`D04_01` 전제 9). 부품을 노드 순서로 보다가 채울 대상(조종 부품이면서 자리가 있는 부품, 또는 `KerbalSeat` 모듈이 있는 자리 있는 외부 좌석 부품)을 처음 만나면 그 부품만 채우고 끝낸다(전제 5). `previous`를 주면 조종사 우선이 없고 `previous`에 든 사람과 `inactive`인 사람은 고르지 않는다(전제 5)
  - `VesselCrewManifest.cs`: `FromConfigNode` 31~55(모든 `PART`에 대해 자리가 빈 배치를 만든다), `CloneOf(original, blank)` 82, `GetPartCrewManifest(id)` 1055, `PartManifests` 16. `PartCrewManifest.cs`: `partCrew`(자리 수 길이의 `string[]`) 10, `PartID` 16, `PartInfo` 14
  - `KSP.UI/BaseCrewAssignmentDialog.cs` `GetManifest(createClone)` 883~(`listIsValid`가 거짓이면 `listManifest` 자체를 복제 없이 돌려줌), `KSP.UI/CrewAssignmentDialog.cs` 9행 `Instance`
  - `ShipConstruction.cs` 238 `ShipManifest`, `FlightDriver.cs` 846·`VesselCrewManifest.cs` `AssignCrewToVessel` 1477~1546(발사 때 배치의 부품마다 `craftID`가 같은 부품을 찾아 자리 번호대로 앉힘)
- 진단용으로 돌린 컴파일(이 문서를 쓰며): `src/KspBridge.Mod.Modules.Debug`에 `KSP.UI.CrewAssignmentDialog.Instance.GetManifest()`, `VesselCrewManifest.CloneOf`, `GetPartCrewManifest`, `PartCrewManifest.PartID`·`PartInfo.name`을 쓰는 임시 파일을 더해 `dotnet build src/KspBridge.Mod.Modules.Debug`를 했더니 `UnityEngine.UI` 참조를 더하지 않아도 경고 0·오류 0으로 빌드됐다. 임시 파일은 지웠고 `git status`는 시작 때와 같다. 에디터 모듈을 참조하지 않고 게임 형식만으로 에디터 배치를 읽을 수 있다
- 세이브 파일 읽는 법(작업 문서의 실행 확인 결과와 `exec-check-crew-01.sfs`를 이 문서를 쓰며 읽음. 이 세이브는 `VESSEL`이 둘이었다: 소행성류 `SpaceObject`(`ORBITING`, `cid = 0`)와 발사한 `Ship`(`PRELAUNCH`). `FLIGHTSTATE/activeVessel = 1`이 발사한 기체였다): `FLIGHTSTATE/activeVessel`이 가리키는 `VESSEL` 노드 안 `PART` 노드의 `name`(부품 이름)·`cid`(부품 id)·`crew = <이름>` 줄들, 명단 `ROSTER`의 `KERBAL` 노드의 `name`·`idx`(앉은 자리 번호로 읽힘, 위험 3)·`state`

## 고칠 파일

- `src/KspBridge.Mod.Modules.Debug/LaunchCrew.cs`(새 파일): 게임 형식을 쓰지 않는 순수 계산. 이름·모양은 예다. `Split(editorParts, craftParts)`: 에디터 기체의 부품 목록(id·이름. 에디터 배치를 읽지 못하면 빈 목록)과 craft의 부품 목록(craft 순서의 id·이름)을 받아, 각 craft 부품이 "맞는 부품"(id와 이름이 함께 같음, `R04-R15`)인지 "맞지 않는 부품"(`R04-R16`: id가 없거나 이름이 다름)인지 craft 순서를 지킨 채 돌려준다.
- `src/KspBridge.Mod.Modules.Debug/DebugModule.cs`: `Launch`에서 장면이 에디터일 때만 아래를 한다(다른 장면은 지금과 같다).
  1. 에디터 배치를 읽는다: `CrewAssignmentDialog.Instance`가 null이거나 `GetManifest()`가 null이면 에디터 배치가 없는 것으로 본다(모든 부품이 맞지 않는 부품이 되어 지금과 같은 결과가 된다. `R04-R16`의 "같은 부품 id의 부품이 없거나"). `GetManifest()`가 복제 없이 `listManifest` 자체를 줄 수 있으므로 읽기만 하고 바꾸지 않으며, 아래 `previous`에는 `VesselCrewManifest.CloneOf(읽은 배치, blank: false)`로 복제한 것을 쓴다.
  2. craft의 빈 배치(`FromConfigNode(node)`)의 부품마다 `Split`으로 맞는지 가른다.
  3. 맞는 부품은 에디터 배치의 같은 id 부품의 자리 이름을 그대로 자리 번호대로 넣는다. 빈자리는 빈 채로 둔다(`R04-R15`). 에디터 장면에서 `AddCrewToSeat`를 부르면 호출마다 `GameEvents.onEditorShipCrewModified`가 에디터 배치와 무관한 배치로 쏘아지므로(`PartCrewManifest.cs` `AddCrewToSeat`) 자리 이름을 `partCrew`에 직접 넣는 방법을 우선 생각한다. `VesselCrewManifest`가 승무원 이름과 부품을 짝지어 두는 장부(`SetCrewMember`)도 함께 맞춰야 하는지는 구현에서 게임 코드를 읽어 정한다(미확인, 위험 4).
  4. 맞지 않는 부품만 모은 노드(craft의 `PART` 노드를 craft 순서로, 맞지 않는 것만)를 만들어 `DefaultCrewForVessel(그 노드, previous: 위 복제본, autohire: true)`를 부른다. 맞지 않는 부품이 없으면 부르지 않는다. 결과 배치의 자리 이름을 부품 id로 짝지어 최종 배치에 넣는다. 에디터 배치가 없으면 `previous`는 지금처럼 `FromConfigNode(node)`의 빈 배치다.
  5. 최종 배치를 `FlightDriver.StartWithNewLaunch`에 넘긴다.
- `src/KspBridge.Server.Modules.Debug/DebugTools.cs`: `debug_launch` 설명의 "with default crew"를 `R04-R18`의 내용으로 바꾼다(영어). 포함할 내용: in the editor scene it takes over the editor crew assignment (set with `editor_assign_crew`): a part of the launched craft whose id and name both match a part of the current editor ship gets that part's seats from the assignment, and the other parts get the game's default crew fill; in every other scene the default crew fill is used. 지금 설명의 나머지(`wait_ready` 안내와 `get_status` 확인 문장, `scene-transition/R01-R9`)는 그대로 둔다(`R04` "의존").
- `ReadMe.md`: 도구 표 114행 `debug_launch` 줄의 설명에 에디터 장면에서는 에디터 승무원 배치를 이어받는다는 말을 더한다.
- `tests/KspBridge.Mod.Modules.Debug.Tests/LaunchCrewTests.cs`(새 파일): 단계 1의 시험.
- 검증 뒤 맞출 문서: `R04` 스펙의 "지금 동작"(`debug_launch`가 에디터 배치를 쓰지 않는다는 문장)·수용 기준 "최신 검증"·요구사항 상태·번호 대장(`T04_03` 끝남)·"파일" 절(새 파일 `LaunchCrew.cs`·`LaunchCrewTests.cs`를 더한다. 이 파일들이 실제로 생긴 검증 뒤에 갱신하고, 그때 사용자에게 바뀐 곳을 보인다), `C04_계약.md` `C04-I4`의 "코드"와 항목 상태, `D04_01`의 "코드" 절, 검증 보고서 `V04_03_debug_launch의_에디터_배치_이어받기.html`. 번호 대장의 `T04_03` 줄은 이 태스크를 쓰며 먼저 더했다.

옛 형식 문서(`docs/features/debug-tools.md` R1, `docs/features/editor.md` R9, `docs/specs/조립-편집/spec.md` C14)는 고치지 않는다(`R04` "기존 문서"가 어긋남을 적었다). 에디터가 아닌 장면의 `debug_launch`는 바뀌지 않아야 한다(`D04_01` 결정).

## 할 일

### 단계 1: `LaunchCrew.Split`(`R04-R15`, `R04-R16`)

게임을 쓰지 않는 계산이라 단위 시험으로 확인한다.

1. `Split`을 위 "고칠 파일"대로 쓴다.
2. `LaunchCrewTests`에 시험을 더한다(이름과 확인은 아래 검증 방법 표).

확인: `dotnet test tests/KspBridge.Mod.Modules.Debug.Tests`가 통과한다(새 시험과 기존 시험 모두).

### 단계 2: `Launch`와 도구 설명(`R04-R15`, `R04-R16`, `R04-R18`)

1. `DebugModule.Launch`를 위 "고칠 파일"대로 고친다.
2. `DebugTools`의 `debug_launch` 설명을 바꾸고 `ReadMe.md` 줄을 고친다.

확인: `dotnet build KspBridge.slnx`가 성공한다. 게임 동작과 설명의 실제 문구는 단계 3에서 확인한다.

### 단계 3: 게시와 게임 확인, 문서 맞춤

1. `dotnet build KspBridge.slnx`, `dotnet test KspBridge.slnx`.
2. 저장소 `ReadMe.md`의 절차대로 `dotnet publish src/KspBridge.Mod.Core`(Mod 모듈 전체)와 `dotnet publish src/KspBridge.Server.Modules.Debug`(도구)를 한다. 게시 뒤 `get_status`로 새 Mod 세대·서버 세대와 `ready`를 확인한다.
3. 아래 "게임 확인 순서"를 실제 `mcp__kspbridge__*` 호출로 한다.
4. 도구 설명(`R04-A23`)은 MCP 클라이언트의 도구 목록에서 읽는다(아래 검증 방법 표).
5. 문서를 맞춘다(spec-driven 4절): 위 "고칠 파일"의 문서들.

확인: 검증 보고서 `V04_03`에 수용 기준마다 판정이 있다.

## 위험

1. 이 태스크를 쓰는 동안 게임이 켜져 있어 게임에서 확인하지 못했다. "게임 확인 순서"의 기대 결과는 모두 아직 실행하지 않았다(미확인). 기대와 다르면 응답과 세이브 파일 값 그대로 보고서에 적어 원인을 나눈다(spec-driven 3절 3번).
2. 시험이 승무원을 쓴다. 발사마다 그 기체에 탄 승무원이 `Assigned`가 되어 다음 발사에 쓸 수 없고, 승무원이 탄 기체가 있는 발사대 위에 다시 `debug_launch`하면 그 승무원이 `Missing`이 된다(이 저장소 작업 메모). 이 시험은 발사를 다섯 번 한다(`R04-A16`, `R04-A18`, `R04-A19`, `R04-A20`, `R04-A32`). 그래서 시험마다 시작 상태가 같아야 한다: 대기 중인 `Crew`가 5명 이상이고(`R04-A20`이 에디터 배치에 든 한 명을 빼고 첫 `mk1-3pod`의 자리 3개를 채운 뒤에도 후보가 남는 것을 보려면 5명이다. 게임은 채울 대상 부품 하나만 채우므로(`D04_01` 전제 5) 두 번째 조종 부품을 채울 인원은 필요 없고, 4명이면 후보가 남지 않아 두 번째 조종 부품이 빈 것이 후보 부족 때문인지 가를 수 없다), 발사대가 비어 있는 상태. 이 문서를 쓰며 읽은 세이브 `Test`의 `persistent.sfs`는 승무원 4명 가운데 대기 중이 1명이고 3명은 발사대 시험 기체에 앉은 상태다(`T04_01` 위험 2). 이 상태로는 시험을 시작할 수 없다. 시작 상태로 돌아가는 방법은 비행 세이브 하나를 `debug_load`로 불러오는 것뿐이다(`debug_load`는 비행에서 저장한 세이브만 받는다, 설명 117~122행). 그래서 "게임 확인 순서" 0단계가 첫 발사 전에 기준 세이브를 불러 시작 상태를 만들고, L5가 발사마다 같은 불러오기로 돌아간다. 그 비행 세이브(위 조건의 명단, 발사대에 승무원 기체 없음. 비행 세이브이므로 다른 기체가 하나 이상 있다. 시험은 L4대로 `activeVessel`의 기체만 읽으므로 그 기체가 있다는 것이 세이브 파일 읽기 판정을 바꾸지 않는다)를 만드는 MCP 도구는 없으므로(명단은 게임 안에서 채운다. 고용·해고는 범위 밖) 만드는 것은 사용자가 정한다. 이 문서는 그 세이브의 이름을 정하지 않는다("기준 세이브"). 모자라면 시험을 시작하지 않고 보고한다(미확인).
3. 발사된 기체의 승무원 자리 번호를 세이브 파일로 읽는 방법은 하나만 실행해 보았다. 부품 `PART`의 `crew` 줄 순서는 앉힌 순서일 수 있고, 자리 번호는 명단 `KERBAL`의 `idx`로 읽힌다고 읽었다(`D04_01` 전제 14: 게임 `ProtoCrewMember.cs` 1990 `idx = seatIdx`). 실행 확인에서는 자리가 0·1·2로 차례로 차서 두 가지를 가르지 못했다(`D04_01` 전제 14·15, 미확인). 이 태스크의 `R04-A18`은 한 부품의 2번 자리에만 앉혀 둘을 가르는 시험이다(`crew` 줄 순서로는 0번, `idx`로는 2번). 발사 뒤 `idx`가 앉힌 자리 번호와 다르게 나오면 세이브 파일로는 자리 번호를 판정할 수 없다는 뜻이므로 `R04-A16`·`R04-A18`·`R04-A32`의 자리 판정은 미확인으로 보고하고(누가 어느 부품에 탔는지만 판정), 모드를 고치기 전에 사용자에게 알린다.
4. 에디터 배치를 만들 때 쓰는 게임 호출의 부작용을 확인하지 못했다(미확인): `AddCrewToSeat`가 에디터 장면에서 `onEditorShipCrewModified`를 쏘는 것, `partCrew`에 직접 넣을 때 `VesselCrewManifest`의 승무원-부품 장부(`SetCrewMember`)를 맞춰야 하는지, `FlightDriver`가 발사 때 이 장부를 보는지. 장부를 놓치면 승무원이 탄 기체에서 이름이 빠지거나 두 자리에 나타나 `R04-A16`·`R04-A21`에서 드러난다.
5. `R04-A20`의 기대값은 승인 문서가 값을 직접 정하지 않은 부분이 있다. `R04-R16`은 채우는 방식(맞지 않는 부품만 craft 순서, 에디터 배치에 든 사람은 안 고름, 명단 순서, 조종사 우선 없음)을 정하고, 자동 고용은 "게임 설정(`AutoHireCrews`)과 게임 기본 채우기의 모자람 계산을 따른다"고만 한다. 이 태스크는 자동 고용이 일어나는 경우 몇 명이 고용되는지의 값을 정하지 않는다. 그래서 자동 고용이 일어나지 않는 상태에서만 판정한다: 세이브 `Test`의 `persistent.sfs` `DIFFICULTY`가 `AutoHireCrews = False`이다(84행). 기준 세이브가 `AutoHireCrews = True`이면 `R04-A20`은 고용이 일어나지 않는 입력(후보 수가 자리 수 이상, `D04_01` 전제 10)으로만 판정하고, 고용이 일어나는 입력의 결과는 판정하지 않고 발사 전후 `KERBAL` 수의 차이만 보고서에 적는다.
6. `R04-A20`의 기대값(누가 어느 부품에 앉는지)은 `D04_01` 전제 5·9를 따라 계산한 것이다: 게임 기본 채우기는 맞지 않는 부품만 craft 순서로 보다가 채울 대상(조종 부품이면서 자리가 있는 부품, 또는 자리가 있는 외부 좌석 부품)을 처음 만나면 그 부품만 채우고 끝낸다. 그래서 맞지 않는 조종 부품이 둘이면 첫 부품(U1)만 차고 두 번째(U3)는 후보가 남아 있어도 빈다. 후보는 명단 순서(명단 `KERBAL` 노드 순서로 읽는다. 순서가 세이브 파일 순서와 같은지는 미확인)의 대기 중 `Crew`에서 에디터 배치에 든 사람과 `inactive`인 사람을 뺀 사람들이다. 이 계산은 게임 코드를 읽고 우주센터에서 같은 craft를 발사한 진단 실행으로 확인했다(`D04_01` 전제 5). 조종 부품도 외부 좌석도 아닌 부품(`crewCabin`)은 채울 대상이 아니라서 채우지 않는다(`D04_01` 전제 5, 전제 13의 실행에서 본 것과 같다). 계산과 실제가 다르면 계산 근거와 실제 값을 보고서에 그대로 적고 어느 쪽이 틀렸는지 가른다.
7. 에디터 배치의 부품 id와 세이브 `cid`가 같다는 것은 대칭 없는 기체 하나에서만 보았다(`D04_01` 전제 13·15). 이 태스크의 시험 기체는 모두 대칭이 없다. 대칭·같은 이름의 부품이 여럿인 기체에서 `cid`가 겹치는지는 이 태스크가 시험하지 않는다(미확인).
8. 도구 설명은 서버 모듈 게시와 MCP 클라이언트의 도구 목록 갱신에 기댄다. `T03_02` 위험 8과 같다. 설명이 갱신되지 않으면 미확인으로 두고 멈춰 사용자에게 묻는다.
9. 시험이 만드는 craft는 저장해야 발사할 수 있으므로 세이브 폴더에 시험용 craft 파일이 남고(지우는 MCP 도구가 없다) `debug_save`도 세이브 파일을 남긴다. 시험 뒤 그 파일들을 어떻게 할지는 사용자에게 묻는다. 0단계의 불러오기와 L5의 `debug_space_center`는 세이브 `Test`의 현재 상태를 기준 세이브 상태로 덮어쓴다(이 문서를 쓸 때 `Test`의 발사대에는 시험 기체와 `Assigned` 승무원 3명이 있었다).
10. 에디터 장면의 `debug_launch`는 에디터 기체가 아니라 저장된 craft로 발사한다. 시험은 그래서 craft를 먼저 `editor_save`로 저장한다. 이름이 겹치면 `editor_save`가 거절하므로(`overwrite` 필요) 발사마다 다른 이름을 쓴다.
11. 에디터가 아닌 장면의 `debug_launch` 승무원은 바뀌지 않아야 한다(`D04_01` 결정). 이것을 인게임으로 시험하는 수용 기준은 없다. 코드의 장면 분기로 확인하고 인게임 시험은 하지 않는다.

## 검증 방법

### 게임 확인 순서

모두 실제 `mcp__kspbridge__*` 호출로 한다(직접 HTTP 호출로 대신하지 않는다). 게임 화면을 보거나 사용자에게 키 입력·클릭을 요청하지 않는다. 판정은 응답과 세이브 파일 직접 읽기로만 한다. 장면을 바꾸는 호출(`debug_launch`, `debug_load`, `debug_space_center`, `editor_enter`, `editor_new`) 뒤에는 `get_status`가 `ready=true`와 기대하는 `scene`이 될 때까지 기다린 뒤 다음 호출을 한다(연달아 부르지 않는다). 시간만 보내는 대기를 두지 않는다. 비행 장면 판정은 짧은 게임 시간 창으로 하지 않는다(발사대에서 `debug_save`한 세이브 파일의 값으로 한다).

**한 발사의 공통 절차(L).** 이름 N은 발사마다 다르게 쓴다.
- L1. 에디터 장면에서 기체를 만들고 배치를 정한 뒤 `editor_get_crew` → 발사 전 결과 Cpre(`R04-A32`는 편집 바로 전 결과 Cb도 따로 적는다).
- L2. `editor_save` name=N. 다른 craft를 발사하는 시험(`R04-A20`)은 그 craft를 먼저 저장해 둔 이름을 쓴다.
- L3. `get_status`: 남의 비행이나 실행 중인 계획이 없는지 본다. `debug_launch` craft=N, facility=VAB → `wait_ready`(또는 `get_status`)로 `scene=FLIGHT`, `ready=true`가 될 때까지 기다린다.
- L4. `debug_save` name=N → 성공. 게임 설치 폴더의 `saves/<세이브 폴더>/N.sfs`를 읽는다. 기준 세이브는 비행 세이브라 기체가 하나 이상 있으므로(`SaveFileCheck`는 `FLIGHTSTATE`에 기체가 없는 세이브를 거절한다) 저장된 파일에는 `VESSEL`이 둘 이상일 수 있다. `FLIGHTSTATE/activeVessel`(0부터 센 `VESSEL` 순서)이 가리키는 `VESSEL`, 곧 방금 발사한 기체만 읽고 이하 판정은 모두 그 `VESSEL`에서 한다(다른 `VESSEL`은 읽지 않는다). 부품마다 `name`·`cid`·`crew` 줄들, `ROSTER`의 `KERBAL`마다 `name`·`idx`·`state`를 적는다. 한 승무원의 자리 번호는 `KERBAL`의 `idx`로 읽는다(위험 3).
- L5. 판정. 그다음 0단계의 불러오기(0-3)와 같은 절차로 기준 세이브로 돌아간다(위험 2): `debug_load` name=기준 세이브 → `wait_ready`로 `scene=FLIGHT` → `debug_space_center` → `wait_ready`로 `scene=SPACECENTER` → `editor_enter` VAB → `wait_ready`. 시작 상태로 돌아왔는지 `editor_get_crew`의 `available` 이름 집합이 0단계의 R(기준 세이브의 대기 중 `Crew`·`Tourist`)과 같은지로 본다(방금 연 빈 에디터에서도 `T04_01`의 읽기가 `not_ready` 없이 이 응답을 준다).

**명단 확인과 시작 상태 만들기(0단계).**
0. 아래 0-1~0-3을 차례로 한다. 첫 발사 전에 게임이 기준 세이브 상태여야 하므로(위험 2) 이 단계가 그 상태를 만든다.
   - 0-1. `get_status`: 비행 중이 아니고 실행 중인 계획이 없는지 본다. 남의 비행이 있으면 멈추고 보고한다. 장면이 에디터이고 `editor_get_ship`의 `part_count`가 0보다 크면, 0-3의 불러오기가 에디터 기체를 버리므로 먼저 사용자에게 묻는다(`T04_01` 0단계와 같다).
   - 0-2. 기준 세이브의 `ROSTER`를 읽는다. 대기 중(`state = Available`)이고 `type`이 `Crew`나 `Tourist`인 사람의 이름 집합을 R이라 한다(1단계가 `editor_get_crew`의 `available`과 견주는 R은 이것이다). 그 가운데 대기 중 `Crew`가 5명 이상이어야 하고 `AutoHireCrews`가 무엇인지(`DIFFICULTY`)도 적는다(위험 2, 5). 모자라면 불러오지 않고 멈춰 보고한다. 시험에 쓰는 이름을 X, Y, Z, Q, R5라 한다(대기 중 `Crew`를 명단 순서대로).
   - 0-3. 기준 세이브를 불러온다: `debug_load` name=기준 세이브 → `wait_ready`로 `scene=FLIGHT` → `debug_space_center` → `wait_ready`로 `scene=SPACECENTER`(연달아 부르지 않는다). `debug_load`가 거절하면 멈추고 보고한다.
1. `T04_01`의 "게임 확인 순서" 2~3단계(에디터 진입과 빈 에디터의 `editor_get_crew`). 3단계가 견주는 R은 `T04_01` 1단계의 `persistent.sfs`가 아니라 위 0-2의 R이다(`T04_01` 1단계는 하지 않는다). `available`의 이름 집합이 R과 다르면 `T04_01` 3단계대로 멈추고 보고한다.

**기체 B(`mk1-3pod` P → `crewCabin` K → `fuelTank` T) 만들기.** `editor_place_root` `mk1-3pod` → P, `editor_attach_node` target=P, target_node=`bottom`, part=`crewCabin` → K, `editor_attach_node` target=K, target_node=`bottom`, part=`fuelTank` → T. `editor_get_ship`으로 id를 적는다. (이하 각 시험 첫머리의 "기체 B 만들기"는 이것이다. 구조 편집 때문에 배치가 바뀌었을 수 있으므로 `T04_01`의 6단계처럼 앉은 칸을 모두 내린 뒤 시작한다.)

**`R04-A16`(불러온 craft를 바꾸지 않고 발사).**
2. 기체 B 만들기. `editor_save` name=`r04-t03-a16`. `editor_load` name=`r04-t03-a16`(게임이 불러올 때 만든 배치가 된다. 이 호출 뒤 배치를 바꾸지 않는다). `editor_get_crew` → Cpre. L3~L5를 한다. 판정: 발사된 기체의 부품마다 `cid`가 Cpre의 부품 `id`와, `name`이 Cpre의 `name`과 같고, 그 부품의 `crew` 이름 집합과 `idx`가 Cpre의 그 부품 자리별 `crew`·`seat`와 같다(`R04-A16`).

**`R04-A18`, `R04-A21`(앉히기·내리기로 정한 배치를 저장해 발사).**
3. 기체 B 만들기. 앉은 칸을 모두 내린 뒤 `editor_assign_crew` id=P, crew=X, seat=2. `editor_assign_crew` id=K, crew=Y, seat=0. `editor_assign_crew` id=K, crew=Z, seat=3. `editor_get_crew` → Cpre. `editor_save` name=`r04-t03-a18`. L3~L5. 판정: P의 `crew` 줄이 X 하나이고 X의 `idx`가 2, K의 `crew` 줄이 Y·Z이고 `idx`가 각각 0·3, T에 `crew`가 없다(Cpre와 같다, `R04-A18`). L4가 정한 `VESSEL`(방금 발사한 기체)에서 한 승무원 이름이 두 번 이상 나오지 않는다(`R04-A21`).

**`R04-A19`(조종 부품의 자리를 모두 비움).**
4. 기체 B 만들기. 앉은 칸을 모두 내린 뒤 `editor_assign_crew` id=K, crew=Y, seat=1(P는 비운 채). `editor_get_crew` → Cpre(P의 자리 3칸이 모두 빔). `editor_save` name=`r04-t03-a19`. L3~L5. 판정: P에 `crew` 줄이 없고, K의 `crew` 줄은 Y 하나이고 `idx`가 1이다(`R04-A19`).

**`R04-A20`, `R04-A21`(맞지 않는 부품).**
5. craft U 만들기: `editor_new`. `editor_place_root` `mk1-3pod` → U1(id가 U의 첫 부품). `editor_attach_node` target=U1, target_node=`bottom`, part=`fuelTank` → U2. `editor_attach_node` target=U2, target_node=`bottom`, part=`mk1-3pod` → U3. `editor_get_ship`으로 id를 적는다(빈 에디터에서 만든 기체의 id는 100001, 100002, 100003이다, `D04_01` 전제 7). `editor_save` name=`r04-t03-a20-u`.
6. 에디터 기체 E2 만들기: `editor_new`. `editor_place_root` `fuelTank` → 100001(U1과 id가 같고 이름이 다르다). `editor_attach_node` target=그 탱크, target_node=`bottom`, part=`mk1-3pod` → 100002(U2와 id가 같고 이름이 다르며 탑승 부품이다). 앉은 칸을 모두 내린 뒤 `editor_assign_crew` id=100002, crew=X, seat=0. `editor_get_crew` → Cpre(X가 에디터 배치에 있다). U3(id 100003)은 E2에 같은 id의 부품이 없다.
7. L3의 `debug_launch` craft=`r04-t03-a20-u`부터 L4·L5를 한다(발사하는 craft는 U, 에디터 기체는 E2). 판정: U1(`mk1-3pod`, id가 맞지만 이름이 다름)·U3(`mk1-3pod`, id가 없음)은 맞지 않는 부품이다. 기대값은 위험 6의 계산이다: 후보는 명단 순서의 대기 중 `Crew` 가운데 X(에디터 배치에 있음)를 뺀 Y, Z, Q, R5, …이고, 게임은 처음 만나는 채울 대상인 U1만 채운다. 그래서 U1에 Y·Z·Q가 `idx` 0·1·2로 타고(`crew` 줄 Y·Z·Q), U3은 비어 있고(`crew` 줄 없음), X와 R5(대기 중 `Crew`가 5명보다 많으면 R5 이후의 사람도)는 어느 부품에도 타지 않고 `state`가 `Available`로 남는다. 기대값과 실제 `crew`·`idx`를 표로 적고 같은지 본다(`R04-A20`). L4가 정한 `VESSEL`(방금 발사한 기체)에서 한 승무원 이름이 두 번 이상 나오지 않는다(`R04-A21`).

**`R04-A32`(편집 성공 뒤 저장 말고는 `editor_*`를 부르지 않고 발사).**
8. 기체 B 만들기. 앉은 칸을 모두 내린 뒤 `editor_assign_crew` id=P, crew=X, seat=2, id=K, crew=Y, seat=1. `editor_get_crew` → Cb(편집 바로 전 결과). `editor_attach_surface` target=T, part=`fuelTank`, height 0, angle 270, symmetry 1 → 성공(`R04-R19`의 편집 도구). 그 뒤 `editor_save` name=`r04-t03-a32` 말고 `editor_*` 도구를 부르지 않는다. L3~L5. 판정: 발사된 기체의 부품 가운데 Cb에도 같은 `id`로 있던 부품(P, K, T)마다 `cid`·`name`이 같고 `crew`·`idx`가 Cb의 자리별 `crew`·`seat`와 같다(`R04-A32`). 새 탱크(Cb에 없던 id)는 판정하지 않는다. `T04_02`가 끝나기 전에는 이 단계를 하지 않는다.

**도구 설명(`R04-A23`).**
9. 새 서브에이전트(또는 별도 세션)에서 `ToolSearch select:mcp__kspbridge__debug_launch`로 설명을 읽는다.

### 표

| 수용 기준 | 종류 | 대상 | 전제 | 순서 | 기대 결과 |
| --- | --- | --- | --- | --- | --- |
| `R04-A16` | 직접 호출(MCP, 인게임)과 세이브 파일 직접 읽기를 나눈 순서 | `editor_save`, `editor_load`, `editor_get_crew`, `debug_launch`, `debug_save`(MCP 호출), `saves/<세이브 폴더>/r04-t03-a16.sfs`(파일 읽기) | 단계 3의 게시 뒤, 위 순서 0~1단계. `T04_01`이 끝나 있음 | 위 순서 2단계: ① `editor_get_crew` Cpre(MCP) → ② `debug_launch`·`wait_ready`(MCP) → ③ `debug_save`(MCP) → ④ `.sfs` 읽기(파일) → ⑤ Cpre와 대조 | 발사된 기체의 부품마다 `cid`·`name`이 Cpre의 `id`·`name`과 같고 `crew` 이름과 `idx`(자리 번호)가 Cpre의 부품 자리별 `crew`·`seat`와 같다. `idx` 판정이 안 되면(위험 3) 이름만 판정하고 자리는 미확인 |
| `R04-A18` | 직접 호출(MCP)과 세이브 파일 직접 읽기를 나눈 순서 | `editor_assign_crew`, `editor_get_crew`, `editor_save`, `debug_launch`, `debug_save`(MCP 호출), `r04-t03-a18.sfs`(파일 읽기) | 위 순서 0~1단계 | 위 순서 3단계: ①~③ MCP 호출 ④ 파일 읽기 ⑤ 대조 | P의 `crew`가 X 하나이고 `idx` 2, K의 `crew`가 Y·Z이고 `idx` 각각 0·3, T에 `crew` 없음. Cpre와 같다 |
| `R04-A18` | 단위 테스트 | `LaunchCrewTests#Split_MatchesPartsWithSameIdAndName` | 없음 | `dotnet test tests/KspBridge.Mod.Modules.Debug.Tests` | 에디터 부품과 craft 부품의 id와 이름이 함께 같은 부품이 "맞는 부품"이고 craft 순서가 유지된다 |
| `R04-A19` | 직접 호출(MCP)과 세이브 파일 직접 읽기를 나눈 순서 | 위 `R04-A18`과 같다. 파일은 `r04-t03-a19.sfs` | 위 순서 0~1단계 | 위 순서 4단계 | P에 `crew` 줄이 없다. K의 `crew`는 Y 하나이고 `idx` 1이다. 게임 기본 채우기가 P를 채우지 않았다 |
| `R04-A20` | 직접 호출(MCP)과 세이브 파일 직접 읽기를 나눈 순서 | `editor_new`, `editor_place_root`, `editor_attach_node`, `editor_save`, `editor_assign_crew`, `editor_get_crew`, `debug_launch`, `debug_save`(MCP 호출), `r04-t03-a20.sfs`와 기준 세이브 `ROSTER`(파일 읽기) | 위 순서 0~1단계, `AutoHireCrews = False`(위험 5) | 위 순서 5~7단계: ①~③ MCP 호출 ④ 파일 읽기 ⑤ 위험 6의 계산과 대조 | U1에 Y·Z·Q가 `idx` 0·1·2로 타고, U3에 `crew`가 없고, X와 R5가 어느 부품에도 타지 않고 `Available`이다. `AutoHireCrews = True`이면 고용이 일어나지 않는 입력에서만 판정하고 나머지는 보고만 한다 |
| `R04-A20` | 단위 테스트 | `LaunchCrewTests#Split_SameIdDifferentNameAndMissingIdAreUnmatched` | 없음 | `dotnet test tests/KspBridge.Mod.Modules.Debug.Tests` | 같은 id이고 이름이 다른 부품, 에디터 기체에 id가 없는 부품이 "맞지 않는 부품"이다. 에디터 부품 목록이 비어 있으면 모든 부품이 맞지 않는 부품이다. 맞지 않는 부품 목록이 craft 순서다 |
| `R04-A21` | 직접 호출(MCP)과 세이브 파일 직접 읽기를 나눈 순서 | 위 `R04-A18`·`R04-A20`의 발사에서 읽은 `r04-t03-a18.sfs`, `r04-t03-a20.sfs` | 위 `R04-A18`·`R04-A20`의 순서를 마침 | 위 순서 3·7단계의 판정 | 두 파일 모두 L4가 정한 `VESSEL`(`activeVessel`이 가리키는 방금 발사한 기체)에서 한 승무원 이름이 `crew` 줄에 두 번 이상 나오지 않는다 |
| `R04-A23` | 직접 호출(MCP 클라이언트 도구 목록) | `mcp__kspbridge__debug_launch`의 설명 | `dotnet publish src/KspBridge.Server.Modules.Debug` 뒤 도구 목록 갱신(새 서브에이전트에서 읽는다. 옛 설명이 보이면 별도 세션) | 위 순서 9단계: 1. 설명을 읽는다. 2. 에디터 장면에서는 에디터 승무원 배치를 이어받는다는 문장과 다른 장면에서는 게임 기본 채우기를 쓴다는 문장을 찾는다 | 두 문장이 모두 있고 "with default crew"만 있던 옛 문장이 남아 있지 않다. 갱신되지 않았으면 미확인으로 두고 멈춰 사용자에게 묻는다 |
| `R04-A32` | 직접 호출(MCP)과 세이브 파일 직접 읽기를 나눈 순서 | `editor_assign_crew`, `editor_get_crew`, `editor_attach_surface`, `editor_save`, `debug_launch`, `debug_save`(MCP 호출), `r04-t03-a32.sfs`(파일 읽기) | 위 순서 0~1단계, `T04_02`가 끝남 | 위 순서 8단계: ① `editor_get_crew` Cb(MCP) → ② `editor_attach_surface`(MCP) → ③ `editor_save`만(그 사이 다른 `editor_*` 호출 없음) → ④ `debug_launch`·`debug_save`(MCP) → ⑤ `.sfs` 읽기(파일) → ⑥ Cb와 대조 | Cb에도 같은 id로 있던 P·K·T의 `cid`·`name`·`crew`·`idx`가 Cb의 값과 같다. 편집 뒤 저장 전에 `editor_get_crew`를 부르지 않았다는 것을 순서 기록에 적는다 |

- 위 표에서 "직접 호출(MCP)과 세이브 파일 직접 읽기를 나눈 순서"는 `debug_save`가 세이브 파일을 쓰는 MCP 호출이고, 그 파일의 값을 읽는 것은 MCP 호출이 아니다. 보고서에 두 경로를 따로 적는다(전역 규칙 `mcp-verification.md`).
- 오류 메시지 문구와 `parts`의 줄 순서는 판정하지 않는다. `crew` 이름은 JSON과 세이브 파일에서 글자 그대로 견준다(이름이 한국어다).
- `R04-A16`·`R04-A18`~`R04-A21`·`R04-A32`는 위험 2의 시작 상태가 있어야 하고, 그 상태는 0단계가 만든다. 0단계가 시작 상태를 만들지 못하면(기준 세이브의 대기 중 `Crew`가 모자람, 불러오기가 거절됨, 불러온 뒤 1단계의 `available`이 R과 다름) 시험하지 않고 보고한다(미확인).

## 원칙 점검

- 적용 규칙: Bizadm MCP rule `workflow/spec-driven.md`와 하위 문서(`spec-driven-documents.md`의 태스크·외부 동작 출처·일관성 점검, `spec-driven-templates.md`의 태스크 양식), `workflow/repository-content.md`(저장소 기준 상대 경로와 게임 폴더 안의 상대 경로만 쓴다), `workflow/code-naming.md`(식별자는 영어, 이 문서의 이름은 예), `git/commit-message.md`(커밋 때 `[editor-assembly/T04_03]`), 저장소 `ReadMe.md`의 빌드·게시 절차, 전역 규칙 `mcp-verification.md`(게임과 도구 설명 확인은 실제 `mcp__kspbridge__*` 호출로, 항목마다 검증 경로를 보고서에 적음), 전역 규칙 `explain-need.md`, 메모 규칙(게임 확인은 MCP 응답으로만, 장면 전환 전 `get_status`와 장면 로드 뒤 준비 확인, 짧은 게임 시간 창 판정 금지, 시험 기체 기하와 승무원 명단에 기댄 시험의 전제 명시, 가장 단순한 상태에서 시작)
- 충돌: 없음. `debug` 모듈 코드를 바꾸는 것은 `D04_01`이 승인한 결정이다(옛 형식 문서의 "에디터 기능은 `debug` 모듈을 바꾸지 않음" 문장과 어긋나며 `R04` "기존 문서"에 적혀 있다).
