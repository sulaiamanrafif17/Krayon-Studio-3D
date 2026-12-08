@echo off
setlocal EnableExtensions
title Mesin Krayon Studio - Localhost 8787
cd /d "%~dp0"

set "PORT=8787"
set "URL=http://localhost:%PORT%/"

rem Mode pembantu: tunggu server siap lalu buka browser (dipanggil otomatis di bawah)
if /i "%~1"=="__open" goto :wait_and_open

echo ==========================================================
echo   Mesin Krayon Studio - Starter
echo ==========================================================

rem --- 1. Cari Node.js ---
where node >nul 2>&1
if not errorlevel 1 goto :node_ok
if exist "%ProgramFiles%\nodejs\node.exe" set "PATH=%ProgramFiles%\nodejs;%PATH%"
if exist "%LocalAppData%\Programs\nodejs\node.exe" set "PATH=%LocalAppData%\Programs\nodejs;%PATH%"
where node >nul 2>&1
if not errorlevel 1 goto :node_ok
echo.
echo [ERROR] Node.js belum terinstal di komputer ini.
echo         Instal versi LTS dari https://nodejs.org lalu jalankan file ini lagi.
start "" "https://nodejs.org/en/download"
pause
exit /b 1

:node_ok
rem --- 2. Instal dependensi bila belum ada (wajib setelah clone / download ZIP) ---
if not exist "node_modules\express\package.json" goto :install_deps
if not exist "node_modules\three\package.json" goto :install_deps
goto :deps_ok

:install_deps
echo.
echo Menginstal dependensi Node.js - express dan three - sekali saja...
if exist "package-lock.json" (
  call npm ci --no-audit --no-fund
) else (
  call npm install --no-audit --no-fund
)
if errorlevel 1 goto :install_failed
goto :deps_ok

:install_failed
echo.
echo [ERROR] npm install gagal. Periksa koneksi internet lalu coba lagi.
pause
exit /b 1

:deps_ok
rem --- 3. Cek FFmpeg - hanya peringatan, fitur lain tetap jalan ---
where ffmpeg >nul 2>&1
if errorlevel 1 echo [INFO] FFmpeg tidak ditemukan di PATH. Export ProRes 422 butuh FFmpeg: winget install Gyan.FFmpeg

rem --- 4. Jika server sudah berjalan, cukup buka browser ---
netstat -ano | findstr /r /c:":%PORT% .*LISTENING" >nul
if errorlevel 1 goto :start_server
echo.
echo Server sudah berjalan di %URL% - membuka browser...
call :open_browser
exit /b 0

:start_server
echo.
echo Menyalakan server di %URL% ...
echo Biarkan jendela ini tetap terbuka selama memakai studio. Tutup untuk mematikan server.
echo.
start "" /min cmd /c ""%~f0" __open"
node server.js
echo.
echo Server berhenti.
pause
exit /b 0

rem ==========================================================
:wait_and_open
set /a TRIES=0
:wait_loop
powershell -NoProfile -Command "try{$c=New-Object Net.Sockets.TcpClient('127.0.0.1',%PORT%);$c.Close();exit 0}catch{exit 1}" >nul 2>&1
if not errorlevel 1 goto :wait_done
set /a TRIES+=1
if %TRIES% geq 60 goto :wait_done
timeout /t 1 /nobreak >nul
goto :wait_loop
:wait_done
call :open_browser
exit /b 0

rem ==========================================================
:open_browser
set "BROWSER_EXE="
if exist "%ProgramFiles%\BraveSoftware\Brave-Browser\Application\brave.exe" set "BROWSER_EXE=%ProgramFiles%\BraveSoftware\Brave-Browser\Application\brave.exe"
if not defined BROWSER_EXE if exist "%ProgramFiles(x86)%\BraveSoftware\Brave-Browser\Application\brave.exe" set "BROWSER_EXE=%ProgramFiles(x86)%\BraveSoftware\Brave-Browser\Application\brave.exe"
if not defined BROWSER_EXE if exist "%LocalAppData%\BraveSoftware\Brave-Browser\Application\brave.exe" set "BROWSER_EXE=%LocalAppData%\BraveSoftware\Brave-Browser\Application\brave.exe"
if not defined BROWSER_EXE if exist "%ProgramFiles%\Google\Chrome\Application\chrome.exe" set "BROWSER_EXE=%ProgramFiles%\Google\Chrome\Application\chrome.exe"
if not defined BROWSER_EXE if exist "%ProgramFiles(x86)%\Google\Chrome\Application\chrome.exe" set "BROWSER_EXE=%ProgramFiles(x86)%\Google\Chrome\Application\chrome.exe"
if not defined BROWSER_EXE if exist "%LocalAppData%\Google\Chrome\Application\chrome.exe" set "BROWSER_EXE=%LocalAppData%\Google\Chrome\Application\chrome.exe"
if defined BROWSER_EXE goto :open_with_exe
start "" "%URL%"
goto :eof
:open_with_exe
start "" "%BROWSER_EXE%" "%URL%"
goto :eof
