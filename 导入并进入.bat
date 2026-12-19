@echo off
chcp 65001 >nul
title 枕星河
rem 在这个文件夹里自动找 Godot；挪了位置就改下面这一行
set "FOLDER=C:\Godot"
set "GODOT="
set "IMPORTER="
for /r "%FOLDER%" %%f in (Godot_v*_win64.exe) do if exist "%%f" (
  set "GODOT=%%f"
  set "IMPORTER=%%~dpnf_console.exe"
)
if not defined GODOT (
  echo 在 %FOLDER% 里找不到 Godot。
  echo 用记事本打开这个文件，把 FOLDER 改成 Godot 现在的位置。
  pause
  exit /b 1
)
if not exist "%IMPORTER%" set "IMPORTER=%GODOT%"

echo 正在导入资源……
start "" /b /wait "%IMPORTER%" --headless --path "%~dp0." --import
if errorlevel 1 (
  echo.
  echo 导入出错了，上面是原因。按任意键仍然进入游戏，不想进就直接关掉窗口。
  pause >nul
)
start "" "%GODOT%" --path "%~dp0." %*
