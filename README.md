# 랜덤 디펜스 (Flutter + Flame)

사각형 길을 끝없이 도는 몬스터를 랜덤으로 뽑은 타워로 막는 모바일 랜덤 디펜스 게임입니다.
iOS·Android 를 하나의 코드로 지원하고(플랫폼 전용 코드 없음), 출시는 iOS 먼저입니다.

- 기획서: https://claude.ai/artifact/CbgJ5QyeqCTuUZVL3Rj6mi (모든 규칙의 기준)

## 개발 환경 (Windows)

1. [Flutter SDK](https://docs.flutter.dev/get-started/install/windows) 최신 stable 설치 (이 저장소는 Flutter 3.50 / Dart 3.14 기준)
2. VS Code + Flutter 확장, 또는 Android Studio / IntelliJ + Flutter 플러그인
3. 저장소에서:

```bash
flutter pub get
flutter test              # 로직 단위 테스트
flutter run -d chrome     # 브라우저로 화면 확인
flutter run -d windows    # Windows 데스크톱으로 확인 (Visual Studio C++ 워크로드 필요)
```

iOS 빌드·시뮬레이터·실기기 설치는 나중에 Mac 에서 같은 저장소를 받아 진행합니다.

## 폴더 구조

| 경로 | 내용 | 비유 (Spring) |
|------|------|---------------|
| `lib/logic/` | 굴림, 전투 공식, 타입 상성, 유틸, 마나, 합성·조합, 경제. **순수 Dart** (Flutter·Flame import 금지) | Service 계층 |
| `lib/data/` | 타워·스킬·조합식 정의 모델과 JSON 파싱 | DTO / Entity |
| `lib/game/` | Flame 컴포넌트 (보드, 몬스터, 타워, 투사체) | - |
| `lib/ui/` | Flutter 화면과 오버레이 | Controller + View |
| `assets/data/towers.json` | 타워·스킬·조합식 밸런스 데이터 | application.yml |
| `assets/data/rounds.json` | 라운드·패배 규칙, 몹 HP 공식 계수 (최대 라운드 확장은 여기만) | application.yml |
| `lib/storage/` | 최고 기록 저장 (shared_preferences) | Repository |
| `test/` | 단위 테스트 (`flutter test`) | JUnit |

`test/logic/purity_test.dart` 가 logic·data 계층에 Flutter·Flame import 가 들어오면 실패시킵니다.

## 진행 상황

- [x] 1단계: 저장소, Flutter 프로젝트 뼈대
- [x] 2단계: logic 계층과 단위 테스트
- [x] 3단계: Flame 보드와 몬스터 이동 (임시 데모 웨이브)
- [x] 4단계: 타워 배치·공격, 드래그 이동/합성/판매, 조합 버튼, UI 오버레이
- [x] 5단계: 라운드, 보스, 카운트다운 패배, 결과 화면·최고 기록, HP 밸런스 시뮬레이션
- [x] 캐릭터 설계 반영: 전설·히든·히어로 로스터, 스킬 부품 조합, 도감
- [x] 등급 공통 강화, 품질 등급 연출, 30라운드 이후 밸런스
- [ ] 6~7단계 (Mac): iOS 빌드, 실기기 확인, TestFlight, 출시

## 밸런스 조정

몹 HP 는 `assets/data/rounds.json` 의 `baseHp`, `hpGrowth`, `bossHpMultiplier` 로 정합니다.
값을 바꾸면 `flutter test test/logic/balance_test.dart` 로 "10·20라운드 목표 보드가 그 구간 몹을 95% 이상 잡는지"를 확인하세요.
