@echo off
SETLOCAL ENABLEDELAYEDEXPANSION

set RESTORE_AGENT_DATES_CWD=%CD%
cd /d %~dp0%

set ASPACE_LAUNCHER_BASE=%~dp0%\..
set GEM_HOME=%~dp0%\..\gems
set GEM_PATH=

set JRUBY=
FOR /D %%c IN (..\gems\gems\jruby-*) DO (
  set JRUBY=!JRUBY!;%%c\lib\*
)

java %JAVA_OPTS% -cp "..\lib\*!JRUBY!" org.jruby.Main ..\launcher\restore_agent_dates\lib\restore_agent_dates.rb %*
