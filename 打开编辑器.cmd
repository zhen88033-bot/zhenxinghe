@echo off
chcp 65001 >nul
rem 在这个文件夹里自动找 Godot；挪了位置就改下面这一行
set "FOLDER=C:\Godot"
set "GODOT="
for /r "%FOLDER%" %%f in (Godot_v*_win64.exe) do if exist "%%f" set "GODOT=%%f"
if not defined GODOT (
  echo 在 %FOLDER% 里找不到 Godot。
  echo 用记事本打开这个文件，把 FOLDER 改成 Godot 现在的位置。
  pause
  exit /b 1
)
start "" "%GODOT%" --editor --path "%~dp0." %*
