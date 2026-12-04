@echo off
setlocal
title ElderCare One - Web App
cd /d "%~dp0"

echo ============================================
echo   ElderCare One - starting web app
echo ============================================
echo.

if not exist "app\build\web\index.html" (
    echo No web build found. Building it now, this takes a few minutes...
    echo.
    set "PATH=C:\Users\Visha\flutter\bin;%PATH%"
    pushd app
    call flutter build web --release
    popd
    if errorlevel 1 (
        echo.
        echo Build failed. Make sure Flutter is installed at C:\Users\Visha\flutter
        pause
        exit /b 1
    )
    echo.
)

set "PORT=8765"
echo Serving on http://localhost:%PORT%
echo.
echo The browser will open automatically.
echo Keep this window open while you use the app.
echo Press Ctrl+C or close this window to stop.
echo.

start "" "http://localhost:%PORT%/"

where py >nul 2>&1
if not errorlevel 1 (
    py -3 -m http.server %PORT% --directory "app\build\web"
    goto :done
)

where python >nul 2>&1
if not errorlevel 1 (
    python -m http.server %PORT% --directory "app\build\web"
    goto :done
)

where node >nul 2>&1
if not errorlevel 1 (
    node "%~dp0serve.js" %PORT%
    goto :done
)

echo.
echo Could not find Python or Node to serve the app.
echo Install Python from https://python.org and run this file again.
pause

:done
endlocal
