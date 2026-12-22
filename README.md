# cpu-ram-widget

**PC의 CPU와 RAM 사용률을 Windows 작업표시줄에서 바로 확인하는 작은 위젯입니다. Windows 전용입니다.**

![작업표시줄 시계 왼쪽에 CPU와 RAM 사용률이 두 줄로 표시된 화면](docs/taskbar.png)

[최신 버전 받기](https://github.com/kindsusu/cpu-ram-widget/releases/latest) · [AI에게 설치 맡기기](#ai에게-설치-맡기기)

- 창을 열지 않아도 CPU와 RAM이 1초마다 갱신됩니다.
- 사용률이 높아지면 색이 바뀝니다.
- 인터넷에 연결하지 않고, 관리자 권한도 필요 없습니다.

## 색으로 보는 상태

![평소, 75% 이상, 90% 이상일 때의 표시 예. 밝은 작업표시줄과 어두운 작업표시줄](docs/states.png)

작업표시줄의 밝은 색·어두운 색에 맞춰 글자색이 정해집니다. 위 그림은 위젯의 그리기 코드로 만든 표시 예입니다.

## 설치

1. [최신 릴리스](https://github.com/kindsusu/cpu-ram-widget/releases/latest)에서 `cpu-ram-widget.zip`을 받습니다.
2. 계속 둘 폴더에 압축을 풉니다. 설치한 뒤에는 폴더를 옮기지 마세요.
3. `install.cmd`를 더블클릭합니다. Windows가 경고하면 내용을 확인한 뒤 `추가 정보` → `실행`을 누릅니다.

작업표시줄 시계 왼쪽에 위젯이 나타납니다. 바탕화면에 **CPU RAM Widget** 바로가기가 생기고, 다음 로그인부터 자동으로 켜집니다.

### AI에게 설치 맡기기

Claude Code, Codex처럼 PC에서 명령을 실행할 수 있는 AI에게 아래 문장을 붙여 넣으세요.

```text
https://github.com/kindsusu/cpu-ram-widget/blob/main/INSTALL.md 를 읽고 이 PC에 위젯을 설치해 줘.
```

## 쓰는 법

![오른쪽 클릭 메뉴: 작업표시줄 옮기기, 막대 위치 초기화, 종료](docs/menu.png)

| 동작 | 결과 |
|---|---|
| 막대 끌기 | 자리를 옮기고 기억합니다. 다른 화면에 놓으면 그 화면의 작업표시줄로 갑니다. |
| 오른쪽 클릭 | 작업표시줄 옮기기 · 막대 위치 초기화 · 종료 |
| 바탕화면 `CPU RAM Widget` 실행 | 종료한 위젯을 다시 켭니다. |

## 업데이트와 제거

- **업데이트**: 새 ZIP을 같은 폴더에 덮어쓰고 `install.cmd`를 다시 실행합니다.
- **제거**: 폴더에서 `.\install.cmd -Uninstall`을 실행한 뒤 폴더를 지웁니다.

## 필요한 것

- Windows 11. Windows 10은 시험하지 않았고, macOS와 Linux에서는 동작하지 않습니다.
- Windows PowerShell 5.1(Windows에 기본 포함)

## 한계

- 작업표시줄 앱 아이콘은 피하지 않습니다. 겹치면 끌어서 옮기세요.
- [codex-usage-widget](https://github.com/kindsusu/codex-usage-widget)·claude-usage-widget 막대는 피하지만, [ci-status-widget](https://github.com/kindsusu/ci-status-widget) 막대는 피하지 않습니다.
- 회사 정책으로 PowerShell 스크립트가 막힌 PC에서는 동작하지 않을 수 있습니다.

## 만든 방식

[ci-status-widget](https://github.com/kindsusu/ci-status-widget)의 작업표시줄 막대에서 CPU·RAM 표시만 떼어 만들었습니다. 막대를 작업표시줄에 붙이는 원리는 그 저장소의 설명에 있습니다.

## 라이선스

MIT
