#!/usr/bin/env python3
"""앱 SWC 의 수신 이벤트마다 runnable 이름과 받는 메시지(포트) 이름이 맞는지 프로젝트 전체를 본다.

패치와 무관한 전체 점검이다 - 검증 때 한 번 돌려 예전부터 남아 있던 어긋남도 잡는다.

왜 필요한가: 받는 함수(Rte_Read_<포트>_<데이터>)와 포트 이름은 DB 에서 생성되어 DB 를 따라가지만,
runnable·변수·구조체 이름은 사람이 짓는다. 둘이 어긋나도 빌드·Rte 생성·동작 어디에서도 걸리지 않는다
(실제 사례: HE1i PSU 의 RE_BCAN_HU_GW_04_200ms 가 포트 BCAN_HU_GW_04_1000ms 를 받는다 -
처음 만들 때부터 200ms 였다). 이름만 믿는 사람·도구(평가 도구의 수신 TC 등)가 짝을 잘못 짓는다.

읽는 것: <app>/Application 아래 *.arxml 의 DATA-RECEIVED-EVENT · DATA-RECEIVE-ERROR-EVENT
  (START-ON-EVENT-REF 의 runnable, DATA-IREF/CONTEXT-R-PORT-REF 의 포트).
맞다고 보는 것: runnable 이름에서 앞 RE_ 와 뒤 _TOut/_Timeout 을 뗀 이름(핵심)과 포트 이름 가운데
  하나가 다른 하나로 끝난다 (BCAN_X == BCAN_X, BDC_FD_02_200ms 는 LCAN_BDC_FD_02_200ms 로 끝난다).
--dbc 를 주면 어긋난 runnable 의 핵심이 DBC 메시지 이름인지도 적는다 (아니면 없는 메시지 이름이다).

한 runnable 이 여러 메시지를 받는 설계(공용 runnable)는 어긋남으로 나온다 - 오류가 아니라 사람이
설계를 맞춰 볼 항목이다. 읽은 이벤트가 0 이면 측정이 깨진 것이다 (경로를 확인한다).

사용:
  python rx_name_check.py --app D:/Mobase/psu_master/psu_app [--dbc a.dbc --dbc b.dbc] [--out 결과.md]
종료 코드: 0 어긋남 없음, 1 어긋남 있음, 2 읽은 이벤트 0 (측정 실패)
"""

from __future__ import annotations

import argparse
import os
import re
import sys
import xml.etree.ElementTree as ET

EVENTS = ("DATA-RECEIVED-EVENT", "DATA-RECEIVE-ERROR-EVENT")
SUFFIX = re.compile(r"_(TOut|Timeout|TimeOut|TO)$")


def local(tag: str) -> str:
    return tag.rsplit("}", 1)[-1]


def child_text(elem, name: str) -> str | None:
    for e in elem.iter():
        if local(e.tag) == name and e.text:
            return e.text.strip()
    return None


def core(runnable: str) -> str:
    name = runnable[3:] if runnable.startswith("RE_") else runnable
    return SUFFIX.sub("", name)


def matches(a: str, b: str) -> bool:
    return a == b or a.endswith("_" + b) or b.endswith("_" + a)


def dbc_messages(paths: list[str]) -> set[str]:
    names = set()
    for path in paths:
        with open(path, encoding="latin-1") as f:
            for line in f:
                m = re.match(r"BO_\s+\d+\s+(\w+)\s*:", line)
                if m:
                    names.add(m.group(1))
    return names


def scan(app: str):
    root = os.path.join(app, "Application")
    files, events = [], []
    for folder, _dirs, names in os.walk(root):
        for name in names:
            if name.lower().endswith(".arxml"):
                path = os.path.join(folder, name)
                files.append(path)
                for elem in ET.parse(path).getroot().iter():
                    kind = local(elem.tag)
                    if kind not in EVENTS:
                        continue
                    runnable = child_text(elem, "START-ON-EVENT-REF")
                    port = child_text(elem, "CONTEXT-R-PORT-REF")
                    if runnable and port:
                        events.append((os.path.relpath(path, app), kind,
                                       runnable.rsplit("/", 1)[-1], port.rsplit("/", 1)[-1]))
    return files, events


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description="SWC receive event: runnable name vs message (port) name, whole project")
    ap.add_argument("--app", required=True, help="app project folder (has Application/)")
    ap.add_argument("--dbc", action="append", default=[], help="DBC to tell whether a runnable name is a DB message")
    ap.add_argument("--out", help="write the report here (markdown) as well")
    args = ap.parse_args(argv)

    files, events = scan(args.app)
    db = dbc_messages(args.dbc) if args.dbc else None
    bad = sorted({(f, r, p) for f, _k, r, p in events if not matches(core(r), p)})

    lines = [f"# 수신 이벤트 이름 점검 - {args.app}", "",
             f"읽은 SWC arxml {len(files)}개, 수신 이벤트 {len(events)}개, 어긋남 {len(bad)}개", ""]
    if not events:
        lines.append("**수신 이벤트를 하나도 읽지 못했다 - 측정이 깨졌다 (경로·폴더 구조 확인).**")
    if bad:
        head = "| 파일 | runnable | 받는 포트(메시지) |" + (" runnable 이름이 DBC 메시지인가 |" if db is not None else "")
        lines += [head, "|---|---|---|" + ("---|" if db is not None else "")]
        for f, r, p in bad:
            row = f"| {f} | `{r}` | `{p}` |"
            if db is not None:
                c = core(r)
                hit = [m for m in db if c == m or c.endswith("_" + m)]
                row += f" {'예 (' + hit[0] + ')' if hit else '아니오 - DBC 에 없는 이름'} |"
            lines.append(row)
        lines += ["", "어긋남은 동작 오류가 아니라 이름이 DB 와 다르다는 뜻이다. 공용 runnable 설계인지, "
                  "처음부터·DB 변경 뒤 남은 옛 이름인지 이력(git log -S)으로 가린다."]
    text = "\n".join(lines) + "\n"
    sys.stdout.write(text)
    if args.out:
        with open(args.out, "w", encoding="utf-8") as f:
            f.write(text)
    return 2 if not events else (1 if bad else 0)


if __name__ == "__main__":
    sys.exit(main())
