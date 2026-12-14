# 증강 레이싱 (idk-rblx-or-sum) 작업 지침

## 대화 (무조건 지킬 것)
- **답변은 항상 한국어로만 쓴다.** (영어는 게임 안 글씨, 코드, 파일 이름에만)
- 사용자는 고등학생: 친구처럼 반말로 친근하게, 요즘 밈과 비유를 섞어서 재밌게 설명한다.
- 조금이라도 애매하면 바로 질문해서 확인한다. 맞춤법이 틀려도 알아서 알아듣는다.
- 사용자는 평일엔 컴퓨터가 없어서 폰으로 테스트함 → 게임에 바로 올리는 방식이 기본

## 게임
- **증강 레이싱 (병맛)**: 평범한 카트로 3바퀴, 바퀴마다 증강 3장 중 1장 (출발 전 실버 → 1바퀴 뒤 골드 → 2바퀴 뒤 프리즘)
- **아바타: R6** (StarterCharacter R6 몸 + 서버가 아바타 옷·색 입힘, 동작은 StarterCharacterScripts/Animate)
- 게임 안 글씨: 한국어, 병맛 말투
- 사람이 적으면 봇(🤖)으로 5명까지 채움
- 제작: Lee Studio (그룹 9196801)
- 유니버스(게임) ID: 10787399786 / 루트 플레이스 ID: 75198686719492

## 구조
- `scripts/ReplicatedStorage/TrackData` 트랙 모양 (조절점 → 8스터드 점), `Augments` 증강 목록·능력치, `KartPhysics` 아케이드 물리 (클라·서버 봇 공용)
- `scripts/ServerScriptService/RaceService` 판 진행·바퀴·순위·증강·봇·바나나·경적 / `KartBuilder` 카트 모델
- `scripts/StarterPlayer/StarterPlayerScripts/KartController` 내 카트 조종·카메라·폰 버튼 / `RaceUI` 화면
- `tools/builders/01_BuildTrack` 맵·로비·R6 몸·조명

## 프로젝트 규칙
- 스크립트: `scripts/<서비스>/.../<이름>.server.luau | .client.luau | .luau`
- 검사: `tools/dev/lune run tools/dev/compile.luau <파일들>` / 빌더 시험: `tools/dev/lune run tools/dev/run_builders.luau <플레이스.rbxl>`
  - `tools/dev/lune`은 저장소에 안 올라감: 없으면 github releases의 lune-0.10.4-linux-x86_64.zip 받기
- **게임에 바로 올리기**: `tools/publish_place.sh saved|published` (저장소가 원본 — Studio에서 직접 고친 건 덮어써짐)
  - 키에 이 게임의 universe-places(쓰기) 권한 필요
- 변경 목록: `PENDING_CHANGES.md`
- **작업하면 커밋하고 GitHub에 올린다** (컨테이너가 바뀌면 디스크가 날아감)

## 비밀·보안
- Open Cloud 키는 환경의 네트워크 비밀: `-H "x-api-key: proxy-injected"` (값을 출력하지 말 것)
- 밖으로 글 올리기는 사용자 확인 후
