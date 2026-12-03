@echo off
rem
rem pySagra database installation for Windows
rem
rem Requires the PostgreSQL command line client psql.exe (installed with
rem PostgreSQL or with its command line tools). See INSTALL_en.txt / INSTALL_it.txt
rem

setlocal
cd /d "%~dp0"

rem find psql: PSQL variable, PATH, then the default install folder
if defined PSQL goto found
for %%p in (psql.exe) do if not "%%~$PATH:p"=="" set "PSQL=%%~$PATH:p"
if defined PSQL goto found
for /d %%d in ("%ProgramFiles%\PostgreSQL\*") do if exist "%%d\bin\psql.exe" set "PSQL=%%d\bin\psql.exe"
if defined PSQL goto found
echo psql.exe not found. Install PostgreSQL (or its command line tools) or set
echo the PSQL variable, for example:
echo   set PSQL=C:\Program Files\PostgreSQL\18\bin\psql.exe
echo   install.bat
pause
exit /b 1

:found
"%PSQL%" --version
echo (%PSQL%)
echo.

echo Database to install:
echo   1) pysagra       empty database
echo   2) pysagra_demo  database with sample data
set "choice=1"
set /p "choice=Choice [1]: "
if "%choice%"=="1" (set "dump=pysagra.sql" & set "dbname=pysagra") else (
if "%choice%"=="2" (set "dump=pysagra_demo.sql" & set "dbname=pysagra_demo") else (
echo Invalid choice & pause & exit /b 1))
set /p "dbname=New database name [%dbname%]: "
set "host=localhost"
set /p "host=PostgreSQL server [localhost]: "
set "port=5432"
set /p "port=Port [5432]: "
set "user=postgres"
set /p "user=Superuser [postgres]: "
echo.

"%PSQL%" -X -h "%host%" -p "%port%" -U "%user%" -d postgres -v dbname="%dbname%" -v dumpfile="%dump%" -f install.sql
set "status=%errorlevel%"

echo.
if "%status%"=="0" (
    echo Done: in the pySagra login use server %host%, port %port%, database %dbname%
    echo and the database user pa_login_role.
) else (
    echo Installation FAILED, see the messages above.
)
pause
exit /b %status%
