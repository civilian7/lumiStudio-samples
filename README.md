# lumiStudio-samples

[lumiStudio](https://github.com/civilian7/lumiStudio)로 만든 샘플 프로젝트입니다.

| 샘플 | 내용 |
|---|---|
| [lumiZip](#lumizip) | 압축 프로그램. ZIP, 7Z, TAR, ISO 등을 만들고 ALZ, EGG, RAR 등을 풉니다. |

## lumiZip

Windows 10 이상(64비트)에서 쓰는 무료 압축 프로그램입니다.

[내려받기](https://github.com/civilian7/lumiStudio-samples/releases/latest) · [사용 설명서](lumiZip/docs/manual.md) · [개발 문서](lumiZip/docs/lumizip.md)

![lumiZip 첫 화면](lumiZip/docs/images/start.png)

- **첫 화면**: 카드, 위치와 목록, 탐색기 중에서 고릅니다. 최근에 연 파일은 여기서 바로 열거나 풉니다.
- **미리 보기**: 그림, 소스 코드, CSV와 엑셀 표, 압축 파일 속 압축 파일을 풀지 않고 봅니다.
- **탐색기 메뉴**: 고른 파일에 맞는 메뉴가 나옵니다. 여러 파일도 한 번에 풀거나 압축합니다.
- **폴더 보관**: 폴더를 ZIP 하나로 모읍니다. 다시 보관할 때는 바뀐 파일만 넣습니다.
- **암호와 복구**: AES-256으로 암호를 걸고 손상된 ZIP을 복구합니다.
- **업데이트**: 새 버전이 나오면 제목 막대에 표시합니다. 누르면 바뀐 내용을 보고 설치할 수 있습니다.
- **명령줄**: 창에서 하는 압축과 풀기를 명령으로도 실행합니다.

![압축 파일을 연 화면](lumiZip/docs/images/main.png)

릴리스 페이지의 `LumiZip-setup-버전.exe`는 설치 파일입니다. 설치하지 않고 쓰려면 `LumiZip-버전.zip`을 받아 원하는 폴더에 풉니다. 아직 코드 서명을 하지 않아 처음 실행할 때 Windows가 경고할 수 있습니다.

### 반디집과의 속도 비교

ZIP(Deflate, 기본 압축 수준)으로 압축하고 푸는 데 걸린 시간입니다. 단위는 초이고 굵은 글씨가 더 빠른 쪽입니다.

| 자료 | 작업 | lumiZip 0.1.1 | 반디집 8.02 베타 |
|---|---|---:|---:|
| 큰 파일 1개, 1.06GB | 압축 | **0.85** | 2.93 |
| | 풀기 | **0.42** | 2.10 |
| | 상대가 만든 ZIP 풀기 | **1.49** | 2.06 |
| 여러 종류의 파일 12개, 212MB | 압축 | **0.23** | 0.68 |
| | 풀기 | **0.19** | 0.24 |
| | 상대가 만든 ZIP 풀기 | **0.15** | 0.23 |
| 소스 파일 4,138개, 98MB | 압축 | **0.35** | 0.75 |
| | 풀기 | 2.34 | 2.39 |
| | 상대가 만든 ZIP 풀기 | 2.36 | 2.44 |

압축한 크기는 세 자료 모두 0.3% 안에서 같습니다. lumiZip은 큰 파일을 여러 코어로 나눠 풀기 때문에 파일이 클수록 차이가 벌어집니다. 작은 파일이 많은 자료를 풀 때는 두 프로그램이 비슷합니다. 파일을 만드는 시간이 대부분이기 때문입니다.

- **시간:** 명령줄로 실행해 끝날 때까지 쟀습니다. 프로그램이 뜨는 시간도 들어 있습니다. lumiZip은 약 0.08초, 반디집의 콘솔 도구 `bz.exe`는 약 0.02초입니다.
- **방법:** 두 프로그램을 번갈아 실행하고 5번 잰 값의 중앙값을 적었습니다. 푼 파일이 원본과 같은지도 확인했습니다.
- **자료:** 12개짜리는 [Silesia 말뭉치](https://sun.aei.polsl.pl/~sdeor/index.php?page=silesia)이고 큰 파일은 이것을 이어 5번 반복한 것입니다. 소스 파일은 [MoonCompiler](https://github.com/civilian7/MoonCompiler)의 `rtl`, `compiler`, `runtime` 폴더입니다.
- **환경:** Ryzen Threadripper PRO 5945WX(12코어), 메모리 128GB, SATA SSD(Samsung 870 EVO), Windows 11, Windows Defender 켬. 2026년 12월 22일에 쟀습니다.

코어 수와 디스크에 따라 결과가 달라집니다.

## 빌드

샘플을 직접 빌드하려면 먼저 lumiStudio를 `lumi`라는 이름으로 이 저장소와 같은 폴더에 받아 빌드합니다. 그다음 두 저장소가 있는 폴더에서 실행합니다.

```
lumi\bin\lumi.exe build lumiStudio-samples\lumiZip
```

lumiZip에서 ZIP 이외의 형식을 쓰려면 `lumiZip\native\build.ps1`로 `lumiarc.dll`도 빌드해야 합니다. 탐색기 메뉴에 쓰는 `lumizipmenu.dll`도 함께 만들어집니다. Visual Studio의 C++ 도구가 필요합니다.

## 라이선스

[MIT](LICENSE)
