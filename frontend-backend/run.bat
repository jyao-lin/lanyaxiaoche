@echo off
REM ============================================================
REM  Chat room (frontend-backend course project)
REM  Usage: double click this file
REM ============================================================
cd /d "%~dp0"

if not exist ".venv" (
  echo [1/3] creating virtual env...
  python -m venv .venv
)

echo [2/3] installing requirements...
call .venv\Scripts\activate.bat
python -m pip install --quiet --upgrade pip
python -m pip install --quiet -r requirements.txt

echo [3/3] starting server on http://0.0.0.0:8000
echo   local   : http://127.0.0.1:8000
echo   lan     : http://YOUR-IP:8000
echo   docs    : http://127.0.0.1:8000/docs
python -m uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
pause
