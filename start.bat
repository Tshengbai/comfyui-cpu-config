@echo off
title ComfyUI - CPU Mode
echo ============================================
echo   ComfyUI v0.49.0 (CPU Mode)
echo   URL: http://127.0.0.1:8188
echo   Path: E:\ComfyUI
echo ============================================
echo.
cd /d E:\ComfyUI

echo [1/2] Activating virtual environment...
call venv\Scripts\activate.bat

echo [2/2] Launching ComfyUI...
python -s main.py --port 8188 --cpu

echo.
echo ComfyUI stopped.
pause
