# lumiStudio-samples

[lumiStudio](https://github.com/civilian7/lumiStudio)로 만든 샘플 프로젝트입니다.

| 샘플 | 내용 |
|---|---|
| [lumiZip](lumiZip/docs/lumizip.md) | 압축 프로그램. ZIP, 7Z, TAR, ISO 등을 만들고 ALZ, EGG, RAR 등을 풉니다. [사용 설명서](lumiZip/docs/manual.md) · [내려받기](https://github.com/civilian7/lumiStudio-samples/releases) |

## 빌드

lumiStudio를 `lumi`라는 이름으로 이 저장소와 같은 폴더에 받아 빌드한 뒤 실행합니다.

```
lumi\bin\lumi.exe build lumiStudio-samples\lumiZip
```

lumiZip에서 ZIP 이외의 형식을 쓰려면 `lumiZip\native\build.ps1`로 `lumiarc.dll`도 빌드해야 합니다. Visual Studio의 C++ 도구가 필요합니다.

## 라이선스

[MIT](LICENSE)
