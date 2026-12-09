@echo off
cd /d "%~dp0"
call flutter create --platforms=android --org ec.edu.taller --project-name flutter_gravity_ball .
if errorlevel 1 exit /b 1
call flutter pub get
