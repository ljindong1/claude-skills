@echo off
REM eCoDY-ECM daily change monitoring - unattended run.
REM
REM This file lives in the SKILL folder (version controlled in skills-repo).
REM The working folder (logs/) is a different place - see below.
REM
REM Task Scheduler: Program = this file. Start-in does not matter;
REM this script changes to the working folder itself.
REM
REM NOTE: keep this file ASCII-only with CRLF line endings.
REM       cmd.exe reads batch files in the ANSI codepage (949) and
REM       chokes on LF-only line endings. Korean text here breaks it.

setlocal

if not defined ECODY_ECM_MONITOR_HOME set "ECODY_ECM_MONITOR_HOME=D:\Ljindong\automation\ecody-ecm-monitor"

if not exist "%ECODY_ECM_MONITOR_HOME%" (
  echo [FAIL] working folder not found: "%ECODY_ECM_MONITOR_HOME%"
  exit /b 9
)

cd /d "%ECODY_ECM_MONITOR_HOME%" || exit /b 9

REM The ECM API token lives in the user environment. Task Scheduler normally
REM hands it over, but read it from the registry if it is missing.
if not defined ECODY_ECM_TOKEN (
  for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "[Environment]::GetEnvironmentVariable('ECODY_ECM_TOKEN','User')"`) do set "ECODY_ECM_TOKEN=%%i"
)
if not defined ECODY_ECM_TOKEN (
  echo [FAIL] ECODY_ECM_TOKEN is not set. Re-register it with setx.
  exit /b 8
)

REM The %date% format is locale dependent. Build the log name with PowerShell.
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
claude -p "/ecody-ecm-monitor" ^
  --permission-mode acceptEdits ^
  --allowedTools "Bash(python *),PowerShell(python *),Read,Write,ToolSearch,mcp__claude_ai_Atlassian_MCP__getConfluenceContent,mcp__claude_ai_Atlassian_MCP_2__getConfluenceContent,mcp__claude_ai_Atlassian_MCP__createConfluenceContent,mcp__claude_ai_Atlassian_MCP_2__createConfluenceContent,mcp__claude_ai_Atlassian_MCP__updateConfluenceContent,mcp__claude_ai_Atlassian_MCP_2__updateConfluenceContent,mcp__claude_ai_Atlassian_MCP__searchConfluence,mcp__claude_ai_Atlassian_MCP_2__searchConfluence,mcp__claude_ai_Atlassian_MCP__executeRead,mcp__claude_ai_Atlassian_MCP_2__executeRead,mcp__claude_ai_Atlassian_MCP__discover,mcp__claude_ai_Atlassian_MCP_2__discover" ^
  --permission-prompts none ^
  --output-format json > "logs\last-run.json" 2>&1

set RC=%ERRORLEVEL%
type "logs\last-run.json" >> "%LOG%"

REM claude exits 0 even when every Confluence call was auto-denied
REM (2026-12-01/02: allow list still had the old tool names). The JSON
REM result lists them under permission_denials as "tool_name":"mcp__...".
REM Turn that into exit code 5 so the watchdog raises an alert.
if "%RC%"=="0" (
  findstr /R /C:"tool_name.:.mcp__claude_ai_Atlassian" "logs\last-run.json" >nul 2>&1
  if not errorlevel 1 (
    set RC=5
    echo [FAIL] Atlassian MCP call was denied - check --allowedTools names.>> "%LOG%"
  )
)
echo ===== EXIT CODE %RC% =====>> "%LOG%"

REM A non-zero code is an incident. Usual causes: ECM token expiry (2027-03),
REM MCP OAuth expiry, no intranet. The skill publishes its own failure page
REM when it can reach Confluence but not eCoDY-ECM.
if not "%RC%"=="0" (
  echo [FAIL] ECM monitor run failed ^(code %RC%^). See %LOG%.
  powershell -NoProfile -Command "[Console]::Beep(800,300)" >nul 2>&1
)

exit /b %RC%
