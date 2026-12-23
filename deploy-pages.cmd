@echo off
setlocal
cd /d "%~dp0" || exit /b 1
call build_web.bat
if errorlevel 1 exit /b 1
call npx.cmd --yes --package=node@22 --package=wrangler@4.173.1 -- wrangler pages deploy web --project-name space-astra --branch main
exit /b %errorlevel%
