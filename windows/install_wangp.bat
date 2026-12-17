@echo off
rem ============================================================================
rem  WanGP one-click installer for Windows (NVIDIA graphics cards)
rem
rem  What it does, in order:
rem    1. Checks you have an NVIDIA graphics card and a new enough driver
rem    2. Checks you have enough free disk space
rem    3. Installs Git and Python 3.11 if they are missing (using winget)
rem    4. Downloads WanGP from GitHub (or updates it if already downloaded)
rem    5. Runs WanGP's own automatic installer (no questions asked)
rem    6. Puts a "WanGP" shortcut on your Desktop
rem
rem  Usage: double-click this file.
rem  Optional: drag a folder onto it, or run  install_wangp.bat D:\Wan2GP
rem  to install somewhere other than %USERPROFILE%\Wan2GP
rem ============================================================================

setlocal EnableExtensions EnableDelayedExpansion
title WanGP One-Click Installer

set "REPO_URL=https://github.com/deepbeepmeep/Wan2GP.git"
set "INSTALL_DIR=%USERPROFILE%\Wan2GP"
if not "%~1"=="" set "INSTALL_DIR=%~f1"
set "MIN_FREE_GB=50"

echo.
echo ==========================================================
echo              WanGP One-Click Installer
echo ==========================================================
echo  Install folder: %INSTALL_DIR%
echo  This can take 15-40 minutes. Keep your laptop plugged in.
echo ==========================================================
echo.

rem ---------------------------------------------------------------- 1. GPU
echo [1/6] Looking for an NVIDIA graphics card...
set "NVSMI="
where nvidia-smi >nul 2>nul && set "NVSMI=nvidia-smi"
if not defined NVSMI if exist "%SystemRoot%\System32\nvidia-smi.exe" set "NVSMI=%SystemRoot%\System32\nvidia-smi.exe"
if not defined NVSMI goto :NO_GPU

set "GPU_NAME="
set "GPU_MEM="
set "GPU_DRV="
for /f "usebackq tokens=1,2,3 delims=," %%A in (`"%NVSMI%" --query-gpu^=name^,memory.total^,driver_version --format^=csv^,noheader^,nounits 2^>nul`) do (
    if not defined GPU_NAME (
        set "GPU_NAME=%%A"
        set "GPU_MEM=%%B"
        set "GPU_DRV=%%C"
    )
)
if not defined GPU_NAME goto :NO_GPU
set "GPU_MEM=%GPU_MEM: =%"
echo       Found: %GPU_NAME% with %GPU_MEM% MB of graphics memory.
if %GPU_MEM% LSS 6000 (
    echo       [WARNING] Less than 6 GB of graphics memory. WanGP may run, but only small models.
)

rem WanGP installs PyTorch built for CUDA 13 on RTX 20XX and newer cards.
rem CUDA 13 only works with NVIDIA driver 580 or newer. With an older
rem driver, WanGP installs fine but then cannot see the graphics card.
set "MIN_DRIVER=580"
set "OLD_DRIVER=0"
set "DRV_MAJOR="
if defined GPU_DRV set "GPU_DRV=%GPU_DRV: =%"
if defined GPU_DRV for /f "tokens=1 delims=." %%D in ("%GPU_DRV%") do set "DRV_MAJOR=%%D"
if not defined DRV_MAJOR goto :DRIVER_UNKNOWN
echo %DRV_MAJOR%| findstr /r "^[0-9][0-9]*$" >nul || goto :DRIVER_UNKNOWN
echo       NVIDIA driver version: %GPU_DRV%
if %DRV_MAJOR% GEQ %MIN_DRIVER% goto :DRIVER_OK

set "OLD_DRIVER=1"
echo.
echo       [WARNING] Your NVIDIA driver is too old for WanGP.
echo                 You have version %GPU_DRV%. WanGP needs %MIN_DRIVER% or newer.
echo                 With this driver WanGP installs, but it cannot use your
echo                 graphics card and stops with "cudaErrorNotSupported".
echo.
echo       How to update it:
echo         1. Open the NVIDIA App or GeForce Experience, go to "Drivers",
echo            click "Check for updates", then download and install.
echo            Or download it from nvidia.com/drivers
echo         2. Restart your computer.
echo         3. Run this installer again.
echo.
choice /c YN /m "      Install WanGP anyway and update the driver later"
if errorlevel 2 goto :FAIL
goto :DRIVER_OK

:DRIVER_UNKNOWN
echo       [WARNING] Could not read your NVIDIA driver version. Continuing anyway.
echo                 WanGP needs driver %MIN_DRIVER% or newer.

:DRIVER_OK
echo.

rem ---------------------------------------------------------------- 2. Disk
echo [2/6] Checking free disk space...
set "DRIVE=%INSTALL_DIR:~0,1%"
set "FREE_GB="
for /f %%G in ('powershell -NoProfile -Command "[math]::Floor((Get-PSDrive -Name '%DRIVE%').Free/1GB)"') do set "FREE_GB=%%G"
if not defined FREE_GB (
    echo       [WARNING] Could not read free space. Continuing anyway.
) else (
    echo       Drive %DRIVE%: has %FREE_GB% GB free.
    if !FREE_GB! LSS %MIN_FREE_GB% (
        echo.
        echo       [WARNING] You have less than %MIN_FREE_GB% GB free.
        echo           The AI model files are very big and may not fit.
        choice /c YN /m "      Continue anyway"
        if errorlevel 2 goto :FAIL
    )
)
echo.

rem ---------------------------------------------------------------- 3. Git + Python
echo [3/6] Checking Git and Python...
where winget >nul 2>nul
if errorlevel 1 (
    set "HAVE_WINGET=0"
) else (
    set "HAVE_WINGET=1"
)

where git >nul 2>nul
if not errorlevel 1 goto :GIT_OK
if exist "%ProgramFiles%\Git\cmd\git.exe" (
    set "PATH=%ProgramFiles%\Git\cmd;%PATH%"
    goto :GIT_OK
)
if "%HAVE_WINGET%"=="0" goto :NO_WINGET_GIT
echo       Git not found. Installing Git...
winget install --id Git.Git -e --silent --accept-package-agreements --accept-source-agreements
set "PATH=%ProgramFiles%\Git\cmd;%PATH%"
where git >nul 2>nul
if errorlevel 1 goto :NO_WINGET_GIT
:GIT_OK
echo       Git is ready.

rem WanGP builds its environment with "py -3.11", so we need Python 3.11
rem plus the "py" launcher, not just any Python.
call :CHECK_PY
if "%PY_OK%"=="1" goto :PY_OK
if "%HAVE_WINGET%"=="0" goto :NO_WINGET_PY
echo       Python 3.11 not found. Installing Python 3.11...
winget install --id Python.Python.3.11 -e --scope user --accept-package-agreements --accept-source-agreements --override "/quiet InstallAllUsers=0 PrependPath=1 Include_launcher=1 Include_test=0"
set "PATH=%LOCALAPPDATA%\Programs\Python\Python311;%LOCALAPPDATA%\Programs\Python\Python311\Scripts;%LOCALAPPDATA%\Programs\Python\Launcher;%SystemRoot%;%PATH%"
call :CHECK_PY
if not "%PY_OK%"=="1" goto :NO_WINGET_PY
:PY_OK
for /f "delims=" %%V in ('py -3.11 --version 2^>^&1') do echo       %%V is ready.
echo.

rem ---------------------------------------------------------------- 4. Download
echo [4/6] Downloading WanGP from GitHub...
if exist "%INSTALL_DIR%\.git" (
    echo       WanGP is already downloaded. Getting the latest version...
    git -C "%INSTALL_DIR%" pull --ff-only
    if errorlevel 1 echo       [WARNING] Could not update. Using the version you already have.
) else (
    if exist "%INSTALL_DIR%\*" (
        dir /b "%INSTALL_DIR%" | findstr . >nul && goto :DIR_NOT_EMPTY
    )
    git clone "%REPO_URL%" "%INSTALL_DIR%"
    if errorlevel 1 goto :CLONE_FAILED
)
echo.

rem ---------------------------------------------------------------- 5. Install
echo [5/6] Installing WanGP (this is the long part, please wait)...
echo       It downloads PyTorch and speed-up parts for your graphics card.
echo.
pushd "%INSTALL_DIR%"
py -3.11 setup.py install --env venv --auto
set "SETUP_RC=%ERRORLEVEL%"
popd
if not "%SETUP_RC%"=="0" goto :INSTALL_FAILED
if not exist "%INSTALL_DIR%\envs.json" goto :INSTALL_FAILED
if not exist "%INSTALL_DIR%\env_venv\Scripts\python.exe" goto :INSTALL_FAILED

rem Open the web page automatically each time WanGP starts.
if not exist "%INSTALL_DIR%\scripts\args.txt" (
    > "%INSTALL_DIR%\scripts\args.txt" echo --open-browser
)
echo.

rem ---------------------------------------------------------------- 6. Shortcut
echo [6/6] Creating a "WanGP" shortcut on your Desktop...
powershell -NoProfile -Command ^
  "$d=[Environment]::GetFolderPath('Desktop');" ^
  "$s=(New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path $d 'WanGP.lnk'));" ^
  "$s.TargetPath='%INSTALL_DIR%\scripts\run.bat';" ^
  "$s.WorkingDirectory='%INSTALL_DIR%';" ^
  "if (Test-Path '%INSTALL_DIR%\favicon.ico') { $s.IconLocation='%INSTALL_DIR%\favicon.ico' };" ^
  "$s.Save()"
if errorlevel 1 (
    echo       [WARNING] Could not make the shortcut. Start WanGP with:
    echo           %INSTALL_DIR%\scripts\run.bat
)

echo.
if "%OLD_DRIVER%"=="1" (
    echo ==========================================================
    echo   [WARNING] Update your NVIDIA driver to %MIN_DRIVER% or newer
    echo   and restart BEFORE starting WanGP, or it will not work.
    echo   You have version %GPU_DRV%.
)
echo ==========================================================
echo   DONE - WanGP is installed.
echo.
echo   To start it: double-click "WanGP" on your Desktop.
echo   A page opens in your browser. That is your video studio.
echo.
echo   Tip: pick a "Wan 2.2" 5B model for your first video.
echo   The first video downloads the AI model files, so it is slow.
echo ==========================================================
echo.
if "%OLD_DRIVER%"=="1" goto :END
choice /c YN /m "Start WanGP now"
if errorlevel 2 goto :END
start "WanGP" "%INSTALL_DIR%\scripts\run.bat"
goto :END

rem ============================================================ helpers
:CHECK_PY
set "PY_OK=0"
py -3.11 -c "import sys" >nul 2>nul
if errorlevel 1 exit /b 0
rem run.bat also calls plain "python", so that must work too.
python -c "import sys; sys.exit(0 if sys.version_info >= (3,10) else 1)" >nul 2>nul
if errorlevel 1 (
    if exist "%LOCALAPPDATA%\Programs\Python\Python311\python.exe" set "PATH=%LOCALAPPDATA%\Programs\Python\Python311;%LOCALAPPDATA%\Programs\Python\Python311\Scripts;%PATH%"
)
python -c "import sys" >nul 2>nul
if not errorlevel 1 set "PY_OK=1"
exit /b 0

rem ============================================================ errors
:NO_GPU
echo.
echo [X] No NVIDIA graphics card was found.
echo     Install or update the NVIDIA driver from nvidia.com, then run this again.
goto :FAIL

:NO_WINGET_GIT
echo.
echo [X] Could not install Git automatically.
echo     Install it from git-scm.com, then run this file again.
goto :FAIL

:NO_WINGET_PY
echo.
echo [X] Could not set up Python 3.11 automatically.
echo     Install Python 3.11 from python.org. On the first screen tick
echo     "Add python.exe to PATH" and keep "py launcher" ticked.
echo     Then run this file again.
goto :FAIL

:DIR_NOT_EMPTY
echo.
echo [X] The folder %INSTALL_DIR% already has other files in it.
echo     Move or rename that folder, or run:  install_wangp.bat D:\SomeOtherFolder
goto :FAIL

:CLONE_FAILED
echo.
echo [X] Could not download WanGP. Check your internet connection and try again.
goto :FAIL

:INSTALL_FAILED
echo.
echo [X] The WanGP installer stopped with an error. Scroll up to read it.
echo     You can run this file again; it continues where it can.
echo     Help: %INSTALL_DIR%\docs\TROUBLESHOOTING.md
goto :FAIL

:FAIL
echo.
echo Installation did not finish.
pause
endlocal
exit /b 1

:END
endlocal
exit /b 0
