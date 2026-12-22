# cpu-ram-widget

PC의 CPU와 RAM 사용률을 Windows 작업표시줄에 두 줄로 보여 주는 작은 위젯입니다.

![CPU와 RAM 사용률 막대](docs/strip.png)

- 1초마다 갱신합니다.
- 75%부터 주황색, 90%부터 빨간색으로 바뀝니다.
- 작업표시줄의 밝은 색·어두운 색과 화면 배율(100% 이상)에 맞춰 표시합니다.
- 인터넷에 연결하지 않고, 관리자 권한도 필요 없습니다.

## 필요한 것

- Windows 11 (Windows 10은 시험하지 않았습니다)
- Windows PowerShell 5.1 (기본 설치)

## 설치

1. 이 저장소를 받습니다. `Code` → `Download ZIP`으로 받아 원하는 폴더에 풀어도 됩니다. 설치 뒤에는 폴더를 옮기지 마세요.
2. 그 폴더에서 PowerShell을 열고 실행합니다.

   ```powershell
   Get-ChildItem *.ps1 | Unblock-File
   .\install.ps1
   ```

   스크립트 실행이 막혀 있다는 오류가 나오면 `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`를 한 번 실행한 뒤 다시 하세요.
3. 바탕화면의 **CPU RAM Widget**을 실행합니다. 시작 프로그램에도 등록되어 다음 로그인부터 자동으로 켜집니다.

## 쓰는 법

| 동작 | 결과 |
|---|---|
| 막대 끌기 | 자리 옮기기(기억함). 다른 화면에 놓으면 그 화면의 작업표시줄로 이동 |
| 오른쪽 클릭 | 작업표시줄 옮기기 · 막대 위치 초기화 · 종료 |

## 제거

막대를 오른쪽 클릭해 종료한 뒤 `.\install.ps1 -Uninstall`을 실행하고 폴더를 지웁니다.

## 한계

- 작업표시줄 앱 아이콘은 피하지 않습니다. 아이콘 위에 놓으면 겹칩니다.
- [codex-usage-widget](https://github.com/kindsusu/codex-usage-widget)·claude-usage-widget 막대는 피하지만, [ci-status-widget](https://github.com/kindsusu/ci-status-widget) 막대는 피하지 않습니다. 겹치면 끌어서 옮기세요.
- 터미널이나 AI 도구 안에서 스크립트를 직접 실행하면 그 프로그램이 닫힐 때 위젯도 꺼질 수 있습니다. 바로가기로 실행하세요.

## 만든 방식

[ci-status-widget](https://github.com/kindsusu/ci-status-widget)의 작업표시줄 막대에서 CPU·RAM 표시만 떼어 만들었습니다. 막대를 작업표시줄에 붙이는 원리는 그 저장소의 설명에 있습니다.

## 라이선스

MIT
