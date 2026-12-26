# 한글 시계

지금 시각을 한글로 보여 주는 시계입니다. 글자판 25자 가운데 시각에 맞는 글자에만 네온 불이 들어옵니다. 아래 화면은 두 시 삼십오 분입니다.

![검은 바탕에 "두 시 삼십오 분"만 연노랑으로 빛나는 시계](docs/clock.png)

[lumistudio.dev](https://lumistudio.dev/samples/koreanclock/)에서 내려받아 압축을 풀고 `KoreanClock.exe`를 실행하면 됩니다.

## 쓰는 법

- 시계 아무 곳이나 끌면 창이 움직입니다.
- 오른쪽 단추를 누르면 메뉴가 나옵니다. 설정을 열거나, 항상 위에 둘지 고르거나, 시계를 닫습니다.
- 설정에서는 글꼴, 배경색, 켜진 글자색, 꺼진 글자색을 바꿉니다. 고르는 대로 왼쪽 시계에 바로 보이고 확인을 눌러야 적용됩니다.

![왼쪽에 미리보기 시계, 오른쪽에 글꼴과 색 팔레트가 있는 설정 창](docs/settings.png)

설정은 `%APPDATA%\한글 시계`에, 창의 위치와 크기는 `%LOCALAPPDATA%\한글 시계`에 저장됩니다.

## 소스

| 파일 | 내용 |
|---|---|
| `src/KoreanClockComponent.pas` | 시각을 글자로 바꾸고 빛나게 그리는 컨트롤 |
| `src/MainForm.pas` | 제목 표시줄 없는 창, 메뉴, 끌어서 옮기기 |
| `src/SettingsDialog.pas` | 미리보기가 있는 설정 창 |
| `src/ClockSettings.pas` | 저장하는 설정 |

빌드 방법은 [저장소 안내](../README.md#빌드)와 같고 폴더 이름만 `KoreanClock`으로 바꾸면 됩니다.
