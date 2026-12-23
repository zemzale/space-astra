@echo off
setlocal
cd /d "%~dp0" || exit /b 1
call npx --yes --package=node@22 --package=netlify-cli@27.29.0 -- netlify %*
exit /b %errorlevel%
