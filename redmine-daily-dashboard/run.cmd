@echo off
REM Redmine daily dashboard - unattended run.
REM
REM This file lives in the SKILL folder (version controlled in skills-repo).
REM The working folder (state/, logs/) is a different place - see below.
REM
REM Task Scheduler: Program = this file. "Start in" does not matter;
REM this script cd's to the working folder itself.
REM
REM NOTE: keep this file ASCII-only with CRLF line endings.
REM       cmd.exe reads batch files in the ANSI codepage (949) and
REM       chokes on LF-only line endings. Korean text here breaks it.

setlocal

REM Working folder: env var wins, else the default. Same rule as collect.py.
if not defined REDMINE_DASHBOARD_HOME set "REDMINE_DASHBOARD_HOME=D:\Ljindong\automation\redmine-dashboard"

if not exist "%REDMINE_DASHBOARD_HOME%\state" (
  echo [FAIL] working folder not found: "%REDMINE_DASHBOARD_HOME%"
  exit /b 9
)

cd /d "%REDMINE_DASHBOARD_HOME%" || exit /b 9

REM %date% format is locale dependent. Build the log name with PowerShell.
for /f %%i in ('powershell -NoProfile -Command "Get-Date -Format yyyy-MM"') do set YM=%%i
for /f "delims=" %%i in ('powershell -NoProfile -Command "Get-Date -Format \"yyyy-MM-dd HH:mm:ss\""') do set NOW=%%i

if not exist logs mkdir logs
set LOG=logs\run-%YM%.log

echo.>> "%LOG%"
echo ===== %NOW% RUN START =====>> "%LOG%"

REM Atlassian tools are allowed under BOTH connector prefixes, MCP__ and
REM MCP_2__. On 2026-12-08 the prefixes swapped (MCP__ became the personal
REM site, MCP_2__ the company mobaseasec) and every Confluence call failed.
REM Each connector only reaches its own site, so allowing both is safe.
REM Tool names follow the connector re-added on 2026-12 (V2):
REM mcp__claude_ai_Atlassian_MCP__*. The old names (mcp__claude_ai_Atlassian__
REM getConfluencePage etc.) no longer exist; an allow list with old names
REM silently denies every Confluence call. executeRead runs the page-tree
REM listing (getConfluenceContentDescendants) and getContentFormatGuide.
claude -p "/redmine-daily-dashboard" ^
  --permission-mode acceptEdits ^
  --allowedTools "Bash(python *),Read,Write,mcp__claude_ai_Atlassian_MCP__getConfluenceContent,mcp__claude_ai_Atlassian_MCP_2__getConfluenceContent,mcp__claude_ai_Atlassian_MCP__updateConfluenceContent,mcp__claude_ai_Atlassian_MCP_2__updateConfluenceContent,mcp__claude_ai_Atlassian_MCP__executeRead,mcp__claude_ai_Atlassian_MCP_2__executeRead,mcp__claude_ai_Atlassian_MCP__discover,mcp__claude_ai_Atlassian_MCP_2__discover" ^
  --permission-prompts none ^
  --output-format json > "logs\last-run.json" 2>&1

set RC=%ERRORLEVEL%
type "logs\last-run.json" >> "%LOG%"

REM claude exits 0 even when every Confluence call was auto-denied
REM (2026-12-08: dashboard reported success but published nothing).
REM The JSON result lists denials as "tool_name":"mcp__...".
REM Turn that into exit code 5 so the watchdog raises an alert.
if "%RC%"=="0" (
  findstr /R /C:"tool_name.:.mcp__claude_ai_Atlassian" "logs\last-run.json" >nul 2>&1
  if not errorlevel 1 (
    set RC=5
    echo [FAIL] Atlassian MCP call was denied - check --allowedTools names.>> "%LOG%"
  )
)
echo ===== EXIT CODE %RC% =====>> "%LOG%"

REM A non-zero code is an incident. Usual causes: MCP OAuth expiry, no intranet.
if not "%RC%"=="0" (
  echo [FAIL] dashboard run failed ^(code %RC%^). See %LOG%.
  powershell -NoProfile -Command "[Console]::Beep(800,300)" >nul 2>&1
)

exit /b %RC%
