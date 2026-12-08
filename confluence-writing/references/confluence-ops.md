# Confluence MCP 운영 규약

Atlassian MCP(`createConfluenceContent` / `updateConfluenceContent` / `getConfluenceContent`)로 발행·수정하는 메커니즘 전부. 본문 표현은 formatting-cheatsheet.md 담당.

## 0. 도구 이름과 호출 방법 (2026-12-02 기준) ⭐ 정본

사용자가 Atlassian 커넥터를 V2 로 다시 연결하면서(2026-12-01~02) 도구 이름과 호출 방법이 바뀌었다. **다른 스킬의 Confluence 호출도 이 표가 정본이다.** 옛 이름은 더 이상 없다. 도구 전체 이름은 `<커넥터 접두사><이름>` 이다(옛 접두사 `mcp__claude_ai_Atlassian__` 는 없어졌다). 접두사는 사이트마다 다르고 바뀌기도 한다 — 아래 커넥터 표와 그 규칙을 따른다.

| 하는 일 | 옛 이름 (없음) | 지금 쓰는 것 |
| --- | --- | --- |
| 하위 페이지 목록 | `getConfluencePageDescendants(pageId, depth)` | `executeRead(name="getConfluenceContentDescendants", cloudId, inputs={contentId, depth, limit})` — depth 기본 2·최대 10, limit 최대 250, 다음 쪽은 `cursor` |
| 페이지 읽기 | `getConfluencePage(pageId, contentFormat)` | `getConfluenceContent(cloudId, content_id, content_format, detail="full")` — **`detail="full"` 을 빼면 본문 없이 제목·요약만 온다** |
| 수정하려고 읽기 | 위와 같음 | `getConfluenceContent(…, content_format="html", detail="full", draft=true)` → 응답의 **`snapshotToken`** 을 기억한다. 일반 페이지(type=page)는 초안으로 읽어야 수정에 쓸 수 있는 토큰이 온다 |
| 페이지 만들기 | `createConfluencePage(spaceId, parentId, title, contentFormat, body)` | `createConfluenceContent(cloudId, contentType="page", parent={spaceId, parentContentId}, title, body={format:"html"\|"markdown", value})` — **`contentType="page"` 를 꼭 준다**(도구의 기본 권장이 live_doc 이다) |
| 페이지 고치기 | `updateConfluencePage(pageId, contentFormat, body, versionMessage)` | `updateConfluenceContent(cloudId, contentId, body={format, value}, snapshotToken, versionMessage, title?)` — **`draft` 는 넣지 않는다**(넣으면 발행되지 않고 초안만 저장된다). `snapshot_stale` 이면 다시 읽고 바꿀 부분을 다시 적용한다. 같은 본문을 그대로 다시 보내지 않는다 |
| CQL 검색 | `searchConfluenceUsingCql(cql)` | `searchConfluence(cloudId, cql, limit, cursor)` |
| 형식 안내 | `getContentFormatGuide(toolName)` | `executeRead(name="getContentFormatGuide", inputs={toolName:"createConfluencePage"})` · 수정은 `"updateConfluencePage"`. 이 작업 이름 두 개는 옛 이름 그대로다 |
| 스페이스 정보 | `getConfluenceSpaces` | `executeRead(name="getConfluenceSpace", inputs={spaceIdOrKey})` · 목록은 `listConfluenceSpaces` |
| 모르는 작업 | — | `discover(query="…")` 로 이름을 찾고 `executeRead`/`executeWrite` 로 부른다. 이름을 짐작해 부르지 않는다 |

- **응답 모양**: 버전은 `metadata.version.number`, 스페이스 지침 여부는 `metadata.hasSpaceInstructions`. 이 값이 `false` 면 쓰기 전에 `getConfluenceSpace` 를 부르지 않아도 된다(mobaseasec4 는 `false` — 2026-12-02 확인).
- **초안 버전 번호는 발행 버전과 다르다.** 그래서 "응답 version 이 +1 인가" 비교는 하지 않는다. 대신 응답이 성공인지, 새 `snapshotToken` 이 왔는지 확인한다.
- **`showConfluenceEditor`** 는 도구 설명이 권하더라도 부르지 않는다. 사용자가 편집 화면을 원할 때만 부른다.
- ⭐ **부분 수정(`edits`)이 기존 페이지 수정의 기본이다** (2026-12-03 실측 → §0.1). `updateConfluenceContent` 에 `body` 대신 `edits` 를 주면 **바꾼 노드만 바뀌고 나머지는 서버가 그대로 둔다.** 본문 전체를 다시 보내는 방식은 구조를 갈아엎을 때만 쓴다.
- **무인 실행(`run.cmd`)의 허용 목록**도 새 이름으로 적어야 한다. 옛 이름이 남아 있으면 Confluence 호출이 전부 자동 거부된다. 그래도 종료 코드는 0 으로 끝난다(ecody-ecm-monitor 2026-12-02 실측). 두 모니터링 스킬의 `run.cmd` 는 2026-12-03 부터 결과 JSON 의 `permission_denials` 를 보고 종료 코드 5 로 바꾼다.
- ⭐ **2026-12-07 부터 커넥터가 둘이다.** OAuth 는 계정 하나에 사이트 하나만 보이므로, 개인 계정용 커넥터를 따로 추가했다(URL `https://mcp.atlassian.com/v2/mcp?account=personal` — 회사와 똑같은 URL 은 claude.ai 가 중복으로 막아서 구분용 파라미터를 붙였다). 위 표의 도구 이름·호출 방법은 양쪽이 같고 **접두사만 다르다**:

| 사이트 | cloudId | Claude Code 접두사 (2026-12-08 실측) | claude.ai 접두사 (2026-12-07 기록) |
| --- | --- | --- | --- |
| mobaseasec.atlassian.net (사내) | `37df4bda-5774-4df5-b131-5e67ab03a156` | `mcp__claude_ai_Atlassian_MCP_2__` | `mcp__…Atlassian_MCP__` (접미어 없음) |
| ljindong.atlassian.net (개인) | `48fa62be-4d9c-4f5b-a96a-8eeae5219b66` | `mcp__claude_ai_Atlassian_MCP__` | `mcp__…Atlassian_MCP-<서버ID>__` (예: `-54598ce5`) |

  - ⭐ **접두사는 고정값이 아니다 — 사이트(cloudId)로 고른다.** 2026-12-08 Claude Code 에서 사내와 개인의 접두사가 뒤바뀌었다(12-07 까지 `MCP__` = 사내, 12-08 부터 `MCP__` = 개인·`MCP_2__` = 사내). 허용 목록에 `MCP__` 만 있던 무인 작업 세 개(ECM·IMS·Redmine)가 모두 Confluence 에 쓰지 못했다. 표는 마지막 확인값일 뿐이다.
  - 다른 커넥터에 다른 사이트 cloudId 를 넣으면 `isn't explicitly granted` 로 거부된다. 그 오류가 나면 **다른 접두사로 같은 호출을 한 번 더 한다** — 둘 다 실패해야 진짜 실패다.
  - 대화형 세션에서 확신이 없으면 양쪽 `getAccessibleAtlassianResources` 를 불러 확인한다(2026-12-08 실측: `MCP_2__` → mobaseasec 만, `MCP__` → ljindong 만).
  - 개인 커넥터 도구가 세션에 없으면 "개인 커넥터가 연결돼 있지 않다"고 알리고 멈춘다.
  - **무인 실행(`run.cmd`) 허용 목록에는 Atlassian 도구를 두 접두사 모두로 적는다.** 커넥터는 자기 사이트에만 닿으므로 둘 다 허용해도 다른 사이트에 쓰일 일은 없다. `getAccessibleAtlassianResources` 는 허용 목록에 없으니 무인 회차에서는 부르지 말고 위 "다른 접두사로 한 번 더" 규칙을 쓴다(2026-12-08 Redmine 회차가 이 확인 도구를 부르다 거부돼 멈췄다).

### 0.1 부분 수정 (`edits`) ⭐ 실측 2026-12-03

**출처**: mobaseasec 의 큰 페이지 세 장에서 부분 수정을 써 봤다. 패치 대표 `381714654`·`381747206` 은 둘 다 페이지 속성 매크로와 사람이 적는 칸이 있는 페이지다. 나머지 한 장은 일지 `408879105` 다. 수정 호출은 모두 7번이었고 전부 성공 응답을 받았다. 그중 두 번은 자리가 틀렸다(아래 함정).

**왜 기본인가.** 본문 전체를 다시 보내면 나머지 수만 자를 내가 글자 그대로 옮겨야 한다. 그 과정에서 글자가 깨지거나, 사람이 적은 칸을 덮을 위험이 있다. 부분 수정은 **내가 지목한 노드만** 바뀐다. 오늘 고친 두 대표 페이지에서도 속성 매크로의 👤 칸(사내 일감·사내 진행 상태)이 한 글자도 바뀌지 않았다.

**호출 모양**

```
1. getConfluenceContent(content_format="html", detail="full", draft=true)
   → 본문의 data-local-id 와 snapshotToken 을 얻는다
2. updateConfluenceContent(cloudId, contentId, snapshotToken, versionMessage,
     edits=[{name, localId, value}, …])          ← body 는 주지 않는다(둘은 함께 못 쓴다)
3. 응답의 snapshot.token 이 다음 호출의 snapshotToken 이다
4. 다시 읽어 확인한다 (아래 "확인은 필수")
```

| 작업 | 쓰는 법 | 실측 |
| --- | --- | --- |
| `replaceNode` | `localId` = 바꿀 노드, `value` = 그 노드의 새 html. **`value` 에 같은 `data-local-id` 를 다시 붙인다** | ✅ 문단·표 칸 문단·제목(h3) 모두 됐다. 속성 매크로 안의 칸 문단 하나만 바꿔도 매크로와 다른 칸은 그대로다 |
| `insertNodeAfter` | `localId` = 기준 노드, `value` = 새 노드 | ✅ 표 행(`<tr>`) 뒤에 `<tr>` 를 넣으면 **표 안에** 들어간다. 새 칸에 `data-colwidth` 를 주면 폭도 맞는다 |
| `deleteNode` | `localId` 만 | ✅ |
| `appendNodeToEnd` | — | 🔴 **표의 id 를 주면 행이 표 끝이 아니라 페이지 맨 끝에 붙고, `<tr>` 가 풀려 문단 세 개가 된다.** 표에 행을 덧붙일 때는 쓰지 않는다 → 마지막 행 id 로 `insertNodeAfter` |

**함정과 규칙**

| 규칙 | 왜 (실측) |
| --- | --- |
| 🔴 **같은 기준 노드 뒤에 여러 개를 넣지 않는다 — 사슬로 잇는다** | 한 호출에 `insertNodeAfter(X, A)` · `insertNodeAfter(X, B)` 를 주자 순서가 **X, A, B** 로 들어갔다. 기대한 순서는 X, B, A 였다. 순서를 믿을 수 없으므로 **새 노드에 `data-local-id` 를 직접 붙이고**(12자리 소문자 16진수), 다음 노드는 **그 id 뒤에** 넣는다. 내가 붙인 id 는 서버가 그대로 받아들여 다음 호출에서 지목할 수 있었다 |
| 🔴 **기준 노드는 내용으로 확인하고 고른다** | 행 id 를 잘못 골라 11-19 행이 11-09 행보다 앞에 들어갔다(내 실수). 표 행 id 는 생김새가 다 같아서 눈으로 구별이 안 된다. **그 행의 첫 칸 글자로 확인한 뒤** id 를 쓴다 |
| 🔴 **확인은 필수 — 고친 뒤 다시 읽는다** | 위 두 사고 모두 응답은 `ok:true` 였다. **성공 응답은 위치가 맞았다는 뜻이 아니다.** `getConfluenceContent(content_format="markdown", detail="full")` 로 다시 읽어 바꾼 자리와 그 앞뒤를 본다. 틀렸으면 `deleteNode` 후 다시 넣는다 |
| `data-local-id` 는 받은 그대로 쓴다 | 같은 페이지 안에 36자 UUID 꼴(`fd2fb7db-0b47-…`)과 12자 꼴(`13ec7b6ee9c9`)이 섞여 있다. 어느 쪽이든 받은 문자열 그대로 넣는다 |
| 호출마다 토큰이 바뀐다 | 연달아 고칠 때는 **직전 응답의 `snapshot.token`** 을 쓴다. 초안으로 읽어 받은 `d1:…` 토큰으로 바로 발행됐다(`draft` 는 주지 않는다) |
| 호출 1 번 = 판 1 개 | 여러 군데를 고칠 때는 **한 호출의 `edits` 배열에 모은다.** 판 이력이 덜 지저분해진다 |
| `replaceNode` 의 `value` 는 **그 노드 전체**다 | 긴 문단에서 한 문장만 바꿔도 문단 전체를 다시 써야 한다. 받은 html 에서 그 문단을 그대로 복사해 해당 문장만 고친다. 페이지 전체를 옮기는 것보다 위험이 훨씬 작다 |
| 큰 페이지 읽기 | 대표 페이지(198·199) 의 html 전체가 **한 응답에 잘리지 않고 왔다.** 옛 커넥터의 "36,130 자에서 잘림"은 이번에 재현되지 않았다. 정확한 글자 수는 재지 않았다 |

**`body` 전체 교체를 쓰는 경우** — 페이지 구조를 갈아엎을 때, 그리고 페이지를 처음부터 다시 쓸 때(재작성)만이다. 그때는 §4.1 의 5단계를 그대로 따른다.

---

## 1. 인스턴스·전제

접근 가능한 Confluence 인스턴스는 두 개이며, **혼동하면 안 된다**:

| 인스턴스 | 성격 | 선택 규칙 |
| --- | --- | --- |
| **mobaseasec.atlassian.net** | **사내** Confluence | ⭐ **기본값** — 별도 언급 없으면 여기에 발행 |
| **ljindong.atlassian.net** (TECH 스페이스) | **개인** Confluence | 사용자가 지정할 때만: "개인 위키에", "TECH 스페이스에", "내 컨플루언스에" |

- 작업 시작 시 대상 사이트에 맞는 커넥터를 고르고(§0 커넥터 표), 그 커넥터의 `getAccessibleAtlassianResources`로 사이트가 목록에 있는지 확인한다. cloudId 자리에는 호스트명(`mobaseasec.atlassian.net`)을 그대로 넣어도 된다.
- **스페이스·부모 페이지는 매번 확인**한다 — 특히 사내(mobaseasec)는 스페이스가 여럿이므로 어느 스페이스/부모 밑에 둘지 가정하지 않는다. 개인은 TECH 스페이스가 기본.
- mobaseasec **신규 프로젝트 페이지 세트 개설**은 본 스킬이 아니라 `confluence-project-page` 스킬 담당 — 본 스킬은 기술 문서·일반 페이지 작성.
- `updateConfluenceContent`의 `body`는 페이지 전체 본문이다. 일부만 보내면 나머지가 사라진다. 일부만 고칠 때는 `body` 가 아니라 `edits` 를 쓴다(§0.1).
- MCP에는 **첨부파일 업로드 도구가 없다** (`attachmentId`는 기존 첨부 참조용).

## 2. contentFormat 선택 ⭐⭐⭐ (가장 먼저 정할 것)

```
body.format: markdown / html   (2026-12 커넥터부터 adf 는 없다)
읽기는 getConfluenceContent 의 content_format, 쓰기는 body.format

[신규 페이지 — createConfluenceContent(contentType="page")]
  ⭕ "markdown"  ← 표 없는 페이지 기본값. GFM으로 작성하면 서버가 ADF 변환
  ⭐ "html"      ← 표가 포함된 페이지는 이것 — 셀 data-colwidth + 표
                   data-display-mode="fixed"로 컬럼 폭 배분 (formatting-cheatsheet §2.2)
  ❌ 생략        ← body 는 생략할 수 없다

[첨부(SVG·이미지) 있는 페이지 수정 — get → update]
  ⭐ "html"      ← 반드시. storage XHTML을 받아 첨부 참조 보존 (§4.3)
  ❌ "markdown"  ← <figure> 참조가 깨져 들어오고 send 시 첨부 소실
```

> 📌 **검증 이력**: 초판 스킬은 "html은 enum 위반으로 거부됨"이라 기록했으나, **2026-05 재검증에서 get/update 모두 `contentFormat: "html"` 정상 동작 확인** (ljindong 개인 인스턴스 실측). 구판의 "html 금지" 서술은 전부 폐기됐다 — 본 문서가 정본이다.
>
> **2026-07-13 사내(mobaseasec) 실측 완료**: html 왕복 정상 동작. 단 `<colgroup>` 직접 작성은 create/update 모두 저장 시 제거됨(균등 폭 렌더링). 컬럼 폭은 셀 `data-colwidth="N"` + 표 `data-display-mode="fixed"`로 지정 — 저장 시 서버가 `<colgroup><col style="width: N.0px;"/>` + `data-table-display-mode="fixed"`로 변환·보존 (formatting-cheatsheet §2.2). ISO 26262 가이드(대표 268861441) 8개 페이지 17개 표에 적용 완료.

- 첨부 없는 단순 수정: markdown/html 어느 쪽이든 가능하나 **fetch 형식 = send 형식**을 일치시킨다.
- markdown 모드 body에 HTML 태그 인라인 금지 (`<div data-type="panel-info">` 등 — escape되어 노출). ADF 전용 요소는 markdown 대체 수단 사용 (formatting-cheatsheet §6). html 모드에서는 storage XHTML 태그(`<table>`, `<figure>`) 사용 가능 — 단 `<colgroup>` 직접 작성은 저장 시 제거되므로 컬럼 폭은 `data-colwidth`로 (formatting-cheatsheet §2.2).

## 3. 생성 워크플로우

### 3.1 신규 가이드 (대표 + 하위 N개)

```
0. 목차 + 페이지 범위 승인 완료 상태에서 시작 (content-planning §4 — 승인 전 생성 금지)
1. 부모 페이지 ID·spaceId 확인 (대표 페이지를 어디 밑에 둘지 사용자 확인)
2. 대표 페이지 작성·생성 (3블록: 개념/다이어그램/하위 목차 — 목차는 링크 없이 제목 텍스트만)
   → 대표 페이지 ID 획득
3. 하위 페이지 N개를 승인된 목차 순서로 생성 (parentId = 대표 페이지 ID)
   → 매 페이지마다 "N개 중 M번째 완료 + 제목 + ID" 보고 (SKILL.md §4 세션 관리)
4. 발행 후 스팟 검증 (§6)
```

> ⚠️ 구판의 "모든 하위 페이지 생성 후 대표 페이지 목차에 URL 채워 update" 단계는 **폐기** — 연결 최소화 정책(page-structure §3)과 모순이며 불필요한 수정 작업(별도 허락 필요)을 유발한다. 링크는 사용자 명시 요청 시에만.

### 3.2 단일 페이지 추가

```
1. 대표 페이지 ID 확인 + 기존 하위 트리 조회 (중복 주제 페이지 확인 ⭐)
   → 중복이면 신규 생성 대신 §4 수정 워크플로우 전환을 제안
2. 제목 + 다룰 범위 제시 → 승인
3. createConfluenceContent(contentType="page", parent={spaceId, parentContentId: 대표 ID})
```

### 3.3 기존 트리 확장/보강 (신설)

"기존 ○○ 가이드에 최신 내용 보강해줘" 류 요청:

```
1. 대표 페이지와 하위 트리 전체를 조회 (executeRead getConfluenceContentDescendants / getConfluenceContent)
   → 어떤 페이지가 이미 있는지 목록화. 조회 없이 작성 시작 금지 (중복 생성 위험)
2. 요청 내용을 [기존 페이지 수정 대상]과 [신규 페이지 대상]으로 분류해 사용자에게 제시
3. 승인 후: 신규는 §3.2, 수정은 §4 워크플로우로 각각 진행
```

## 4. 수정 워크플로우 ⭐⭐

### 4.1 정식 5단계 (변경 규모 무관, 반드시)

> 🚫 **절대 금지 — 사고 위험**
>
> - **사용자 허락 없이 update 호출** — 오타 한 글자도 금지
> - **update 직전 fetch 없이 호출** — 메모리의 본문은 stale (사용자가 직접 편집했을 수 있음)

```
1. 변경안 제시 → 명시적 허락 ("네", "진행" 등 명확 신호. 모호하면 재확인)
2. 허락 직후 getConfluenceContent(detail="full", draft=true)로 최신 본문 fetch
   → 첨부 있으면 content_format: "html" (§4.3), 없으면 markdown 가능
   → snapshotToken 을 기억한다. 기억해 둔 본문과 다르면 사용자 직접 편집이 있었음 → 보존 대상 파악
3. 바꿀 노드를 data-local-id 로 고른다 (내용으로 확인 — §0.1)
4. ⭐ 기본: updateConfluenceContent(edits=[…], snapshotToken) — 바꿀 노드만 보낸다 (§0.1)
   예외: 구조를 갈아엎을 때만 fetch 한 전체 본문을 고쳐 body 로 보낸다 (fetch 형식 = send 형식)
5. versionMessage에 "[구체 위치] 수정" 명시 → 응답이 성공인지 확인(snapshot_stale 이면 2번부터 다시)
   → ⭐ 다시 읽어 바꾼 자리와 앞뒤가 맞는지 본다 (성공 응답 ≠ 위치가 맞음) → 사용자 보고
```

변경 규모별로 달라지는 것은 3·4단계뿐: 한 줄/한 표(패턴 A — `edits`), 섹션 재작성(패턴 B — `edits` 로 노드 여럿을 교체·삽입), 전면 개편(패턴 C — `body` 전체. 이 경우도 허락+fetch는 동일 수행).

### 4.2 생성과 수정의 권한 차이

| 작업 | 허락 | fetch |
| --- | --- | --- |
| 생성 (create) | 목차 승인이 곧 권한 (승인된 항목 생성은 OK) | 불필요 |
| **수정 (update)** | **항상 별도 허락** | **항상 직전 fetch** |

새 페이지 생성의 결과로 기존 페이지에 영향이 가더라도(예: 부모 목차 갱신 욕구) 그것은 **별개의 수정 작업** — 기본 정책상 하지 않으며(§3.1), 사용자가 요청하면 5단계를 거친다.

### 4.3 ⭐⭐ 첨부(SVG·이미지) 있는 페이지 — html 왕복 필수

첨부는 본문(storage XHTML)과 별도 자산이며, 본문에서 이렇게 참조된다:

```html
<figure data-type="media-single" data-layout="center" data-width="702" data-width-type="pixel">
  <div data-type="media" data-media-type="file"
       data-id="e7336ec5-...-623037898b10"
       data-collection="contentId-504594449"
       data-width="720" data-height="760">adc-container-tree.svg</div>
</figure>
```

**2026-05 실측**:

| 방식 | 결과 |
| --- | --- |
| markdown fetch → markdown send | ❌ `<figure>`가 `![](blob:...)`로 깨져 들어오고 send 시 참조 소실 → 이미지 사라짐 |
| **html fetch → html send** | ⭐ `<figure>` 그대로 유지 → 첨부 보존 |

절차 (5단계의 구체화): ② `getConfluenceContent(content_format: "html", detail: "full", draft: true)` → ③ XHTML 위에서 **텍스트만** 교체 — `<figure>...<div data-type="media" data-id=... data-collection=...>` 블록은 한 글자도 손대지 않음 → ④ `updateConfluenceContent(body: {format: "html", value: 전체 XHTML}, snapshotToken)`.

> 💡 **첨부가 이미 사라진 경우 복구**: 과거 markdown 왕복 사고로 참조가 사라졌어도 첨부 파일 자체는 attachments 패널에 남아 있다. 사용자가 편집 모드에서 재삽입하거나, Claude가 html fetch 후 해당 `data-id`로 `<figure>` 블록을 다시 끼워 넣으면 복구된다.

### 4.4 자주 발생하는 함정

| 함정 | 결과 | 방지 |
| --- | --- | --- |
| "작은 변경이니 허락 생략" | 한 줄 변경에도 본문 전체 교체 — fetch 안 했으면 사용자 편집 소실 | 규모 무관 5단계 |
| "방금 fetch했으니 또 안 해도 됨" | 그 사이 사용자가 페이지를 만졌을 수 있음 | update 직전 매번 새로 fetch |
| "일부분만 body 로 보내면 되겠지" | body는 전체 필수 — 나머지 소실 | 일부만 고칠 때는 body 가 아니라 `edits` (§0.1) |
| "`ok:true` 니까 됐다" | 행이 표 밖·엉뚱한 순서에 들어가도 성공 응답이 온다(2026-12-03) | 고친 뒤 다시 읽어 위치 확인 |
| "부모 목차 갱신은 자연스러운 후속" | 별개 수정 작업 | 기본 안 함, 요청 시 별도 허락 |
| 첨부 페이지를 markdown 왕복 | 이미지 소실 | 첨부 있으면 무조건 html |

## 5. SVG 다이어그램 첨부 메커니즘

MCP 자동 삽입은 전부 차단되어 있다 (2026-05 검증):

- ❌ body 내 `<svg>` 인라인 → 텍스트로 노출
- ❌ `![](data:image/svg+xml;base64,...)` → ADF 파싱에서 소실
- ❌ `<img src="data:...">` → 텍스트 노출
- ⚠️ `![](https://외부 공개 URL)` → Atlassian media가 자동 수입해 렌더링되나 공개 호스팅 필요 — 사내 비공개 환경 불가
- ❌ MCP 첨부 업로드 도구 없음

**채택 경로**: Claude가 SVG 파일 생성(`svg-creation` 스킬 활성화 + formatting-cheatsheet §5.3 규칙) → `/mnt/user-data/outputs/[가이드명]-[다이어그램명].svg` 저장 → `present_files`로 제공 → 본문에는 blockquote(📌) "SVG 첨부 필요" 자리 표시 → **사용자가 편집 모드에서 드래그 앤 드롭** (Confluence가 SVG 그대로 렌더링, PNG 변환 불필요, 페이지당 30초 이내).

자리 표시 없이 발행 금지 — 사용자가 어디에 무엇을 올릴지 알 수 없다. SVG 원본은 수정 편의를 위해 Claude 측 작업물도 보존 권장 (수정 시: 사용자가 파일 재제공 → 수정본 제공 → 사용자가 첨부 교체).

Mermaid/draw.io 매크로: 플러그인 설치를 가정하지 않는다. markdown 모드에서 `{macro:...}` wiki markup은 변환 중 소실 — 플러그인 활용은 사용자가 편집 모드에서 직접 삽입.

## 6. 발행 후 스팟 검증 (가볍게)

굵게(`**`) 토큰 깨짐 등 렌더링 이슈가 간헐 발생하므로 (formatting-cheatsheet §4.1):

- **대표 페이지 + 첫 하위 페이지만** 발행 직후 fetch해 확인: `**` 기호 노출 여부, 표 구조 깨짐, (html 작성 시) `data-colwidth` 폭 반영 여부.
- (html 작성 시) **코드 블록 끝 확인**: `<pre><code>` 안 텍스트에 HTML 태그 유사 문자열이 있으면 잔재 토큰이 섞여 들어가는 사례 관찰됨 (2026-07-13, 1회) — 발행 직후 코드 블록 끝이 깨끗한지 본다.
- **한글 유사 글자 오타**(키릴 문자 혼입 등)는 정적 검사로 안 잡힌다 — 발행 전 본문의 영문 단어를 눈으로 확인.
- 이상 없으면 이후 페이지는 생략 — 매 페이지 fetch는 호출 낭비.
- 이상 발견 시: 해당 패턴을 formatting-cheatsheet §4.1 회피 규칙으로 수정한 뒤, §4 수정 워크플로우(허락 포함)로 갱신.

## 7. versionMessage

수정 시 항상 변경 내용 요약을 남긴다 — 위치를 구체적으로: "§3.2 표 한 행 추가", "PduR 라우팅 절 보강", "롤백 전략 섹션 신규".
