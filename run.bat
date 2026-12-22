@echo off
rem ================================================================
rem run.bat  -  one-click launcher for the pre-discharge sodium package
rem
rem   run.bat full           full chain, SQL stages included
rem                           needs psql on PATH (or PSQL=...) and the mimic/eicu databases
rem   run.bat full --from 58 resume at stage 58 after fixing a failing stage
rem   run.bat full --only 87,90,88,89  run exactly those stages (--from filters by
rem                           numeric id, so a high --from skips these low ids)
rem   run.bat skipdb         R and Python stages only, reads the panels already under out\
rem   run.bat offline        same as skipdb, but with the bundled R library under env\rlib
rem   run.bat demo           synthetic end-to-end self-test, needs no data and no database
rem   run.bat dry            print the commands that would run, run nothing
rem   run.bat list           list every stage with its number
rem   run.bat check          compare the local R library with env\renv.lock
rem
rem Arguments after the mode are passed through to R/00_run_all.R, so --from works.
rem Optional environment overrides before calling:
rem   PGHOST PGPORT PGUSER PGPASSWORD PSQL  RSCRIPT
rem ================================================================
setlocal EnableExtensions

set "PROJ=%~dp0"
if "%PROJ:~-1%"=="\" set "PROJ=%PROJ:~0,-1%"
set "MIMIC_PROJ=%PROJ%"

rem Mode is argument 1 and is captured before the argument loop shifts the list.
set "MODE=%~1"
if "%MODE%"=="" set "MODE=full"

rem Arguments 2..N, forwarded to the R controller (--from and the like).
set "XTRA="
:argloop
if "%~2"=="" goto argdone
set "XTRA=%XTRA% %~2"
shift
goto argloop
:argdone

rem B70: every stage writes relative paths (psql \copy out\..., R write.csv) and none of
rem them sets a working directory, so the launcher pins the project root as the cwd.
rem Calling this file from any other directory used to scatter outputs.
cd /d "%PROJ%"

rem B70: pin the numeric locale. R formats with OutDec and verify_outputs compares
rem strings such as "1.04 (0.85-1.26)"; a comma decimal separator turns every check red.
set "LC_ALL=C"
set "LANG=C"
set "R_PROFILE_USER=%PROJ%\env\Rprofile_pkg.R"

rem B86.5: on some Windows hosts the libpq GSS negotiation hangs the connection with
rem no error text. Default it off; a reader who needs GSS can set PGGSSENCMODE before
rem calling. PGSSLMODE is left to the reader (see REPRODUCE.md section 8).
if not defined PGGSSENCMODE set "PGGSSENCMODE=disable"

rem ---- locate Rscript -------------------------------------------------
set "RS=%RSCRIPT%"
if not defined RS for %%I in (Rscript.exe) do if not defined RS set "RS=%%~$PATH:I"
if not defined RS if exist "%ProgramFiles%\R\R-4.6.1\bin\Rscript.exe" set "RS=%ProgramFiles%\R\R-4.6.1\bin\Rscript.exe"
if not defined RS if exist "%ProgramFiles%\R\R-4.6.1\bin\x64\Rscript.exe" set "RS=%ProgramFiles%\R\R-4.6.1\bin\x64\Rscript.exe"
if not defined RS (
  echo [error] Rscript not found. Install R 4.6.1 or set RSCRIPT to its full path.
  exit /b 2
)

echo [run] project root: %PROJ%
echo [run] Rscript:      %RS%
echo [run] mode:         %MODE%

if /i "%MODE%"=="check" goto check
if /i "%MODE%"=="list" goto list
if /i "%MODE%"=="dry" goto dry
if /i "%MODE%"=="skipdb" goto skipdb
if /i "%MODE%"=="offline" goto offline
if /i "%MODE%"=="demo" goto demo
if /i "%MODE%"=="full" goto full
echo [error] unknown mode "%MODE%". Use full, skipdb, offline, demo, dry, list or check.
exit /b 2

:check
"%RS%" "%PROJ%\env\check_env.R"
set "RC=%ERRORLEVEL%"
powershell -ExecutionPolicy Bypass -File "%PROJ%\env\check_ascii.ps1"
if errorlevel 1 set "RC=1"
exit /b %RC%

:list
"%RS%" "%PROJ%\R\00_run_all.R" --list
set "RC=%ERRORLEVEL%"
exit /b %RC%

:dry
"%RS%" "%PROJ%\R\00_run_all.R" --skip-sql --dry-run
set "RC=%ERRORLEVEL%"
exit /b %RC%

:skipdb
echo [run] SQL stages skipped; reading the panels under out\
"%RS%" "%PROJ%\R\00_run_all.R" --skip-sql%XTRA%
set "RC=%ERRORLEVEL%"
goto done

:offline
if not exist "%PROJ%\env\rlib" (
  echo [error] env\rlib is absent. Unpack the bundled library first:
  echo         powershell -ExecutionPolicy Bypass -File "%PROJ%\env\unpack_offline_lib.ps1"
  exit /b 3
)
set "R_LIBS_USER=%PROJ%\env\rlib"
echo [run] R library:     %R_LIBS_USER%
"%RS%" "%PROJ%\R\00_run_all.R" --skip-sql%XTRA%
set "RC=%ERRORLEVEL%"
goto done

:demo
echo [run] synthetic demo: no database, no out\ panels, assertions only
"%RS%" "%PROJ%\synth\demo.R"
set "RC=%ERRORLEVEL%"
goto done

:full
if not defined PSQL for %%D in (17 16 18 15) do if not defined PSQL if exist "%ProgramFiles%\PostgreSQL\%%D\bin\psql.exe" set "PSQL=%ProgramFiles%\PostgreSQL\%%D\bin\psql.exe"
where psql >nul 2>nul
if errorlevel 1 if not defined PSQL (
  echo [error] psql not found on PATH and PSQL is not set.
  echo         Install the PostgreSQL client, or run: run.bat skipdb
  exit /b 2
)
if defined PSQL echo [run] psql:          %PSQL%
"%RS%" "%PROJ%\R\00_run_all.R"%XTRA%
set "RC=%ERRORLEVEL%"
goto done

:done
echo [run] exit code: %RC%
echo [run] stage log: %PROJ%\out\run_all.log
exit /b %RC%
