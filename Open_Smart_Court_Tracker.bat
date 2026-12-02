
@echo off
setlocal
title Smart Court Tracker

set "ROOT=%~dp0"
set "BACKEND=%ROOT%backend"
set "FRONTEND=%ROOT%frontend"
set "PYTHON=%BACKEND%\.venv\Scripts\python.exe"
set "VAPID_FILE=%ROOT%web_push_public_key.txt"

if not exist "%PYTHON%" (
    echo ERROR: Backend Python environment missing.
    pause
    exit /b 1
)

if not exist "%VAPID_FILE%" (
    echo ERROR: Firebase VAPID key file missing.
    pause
    exit /b 1
)

set "VAPID_KEY="
set /p VAPID_KEY=<"%VAPID_FILE%"

echo Starting Smart Court Tracker...

start "Smart Court Backend" /min /D "%BACKEND%" "%PYTHON%" -m uvicorn app.main:app --host 127.0.0.1 --port 8000

start "Smart Court Calendar" /min /D "%BACKEND%" cmd.exe /k "for /L %%i in (1,0,2) do @(.\.venv\Scripts\python.exe -m app.integrations.reconcile & timeout /t 900 /nobreak >nul)"

start "Smart Court Reminders" /min /D "%BACKEND%" cmd.exe /k "for /L %%i in (1,0,2) do @(.\.venv\Scripts\python.exe -m app.notifications.run_due_once & timeout /t 60 /nobreak >nul)"

start "Smart Court Frontend" /min /D "%FRONTEND%" cmd.exe /k flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1 --dart-define=FCM_WEB_VAPID_KEY=%VAPID_KEY%

echo Launch commands started.
exit /b 0
