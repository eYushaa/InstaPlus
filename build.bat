@echo off
setlocal
pushd "%~dp0" || exit /b 1
wsl bash -c "export THEOS=~/theos && make -j4"
if errorlevel 1 goto failed
if not exist output mkdir output
copy /Y ".theos\obj\debug\InstaPlusV2.dylib" "output\InstaPlusV2.dylib" || goto failed
popd
exit /b 0

:failed
popd
exit /b 1
