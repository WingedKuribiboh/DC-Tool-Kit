@echo off
:: Builds a test copy of "Browser Health.exe" in dist\ with the C# compiler that ships with Windows.
setlocal
set CSC=%windir%\Microsoft.NET\Framework64\v4.0.30319\csc.exe
if not exist "%CSC%" set CSC=%windir%\Microsoft.NET\Framework\v4.0.30319\csc.exe
if not exist "%CSC%" (echo csc.exe not found - .NET Framework 4.x required & exit /b 1)
if not exist "%~dp0..\..\dist" mkdir "%~dp0..\..\dist"
set "OUT=%~dp0..\..\dist\Browser Health.exe"
"%CSC%" /nologo /target:winexe /platform:anycpu /optimize+ /out:"%OUT%" ^
  /win32manifest:"%~dp0app.manifest" /win32icon:"%~dp0..\Icon\DCToolKit.ico" ^
  /r:System.dll /r:System.Core.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll ^
  "%~dp0Core.cs" "%~dp0BrowserHealth.cs"
if %errorlevel%==0 (echo Built "%OUT%") else (echo BUILD FAILED)
