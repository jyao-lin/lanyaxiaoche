@echo off
chcp 65001 >nul
setlocal enabledelayedexpansion
title 蓝牙小车 · 一键编译 + 烧录

set PIO=C:\Users\26332\.platformio\penv\Scripts\pio.exe
set TC=C:\Users\26332\.platformio\packages\toolchain-gccarmnoneeabi\bin
set PROJ=C:\Users\26332\pio_bluecar
set FW=C:\Users\26332\Desktop\蓝牙小车\software\firmware\firmware.ino
set HT=C:\Users\26332\Desktop\蓝牙小车\software\hw_test\hw_test.ino

set PATH=%TC%;%PATH%

echo ============================================================
echo   环境自检
echo ============================================================
where arm-none-eabi-gcc >nul 2>&1
if errorlevel 1 (
    echo [X] 找不到编译器 arm-none-eabi-gcc
    echo     期望位置: %TC%\arm-none-eabi-gcc.exe
    echo     请确认 PlatformIO 已装好，或把上面这行路径发给我
    pause
    exit /b 1
)
for /f "delims=" %%i in ('where arm-none-eabi-gcc') do (
    echo [OK] 编译器: %%i
    goto :gcc_ok
)
:gcc_ok
echo [OK] pio.exe: %PIO%
if not exist "%PIO%" (
    echo [X] 找不到 %PIO%
    pause
    exit /b 1
)
if not exist "%PROJ%\platformio.ini" (
    echo [X] 找不到工程 %PROJ%\platformio.ini
    pause
    exit /b 1
)
echo.

echo ============================================================
echo   蓝牙小车 · 一键编译 + 烧录
echo ============================================================
echo.
echo   1 = 硬件自检 hw_test （第一次一定要先跑这个）
echo   2 = 正式固件 firmware （自检通过后再用）
echo.
set /p CHOICE=请输入 1 或 2 然后回车:
echo.

if "%CHOICE%"=="1" (
    echo [选择] 硬件自检
    copy /y "%HT%" "%PROJ%\src\main.cpp" >nul
) else if "%CHOICE%"=="2" (
    echo [选择] 正式固件
    copy /y "%FW%" "%PROJ%\src\main.cpp" >nul
) else (
    echo 输入错误，退出。
    pause
    exit /b 1
)

echo.
echo ============================================================
echo   步骤 1/2  编译
echo ============================================================
"%PIO%" run -d "%PROJ%"
if errorlevel 1 (
    echo.
    echo ############################################################
    echo   编译失败 —— 把上面最后 20 行报错截图发给我
    echo ############################################################
    pause
    exit /b 1
)

echo.
echo ============================================================
echo   步骤 2/2  烧录（通过 ST-Link）
echo ============================================================
"%PIO%" run -t upload -d "%PROJ%"
if errorlevel 1 (
    echo.
    echo ############################################################
    echo   烧录失败 —— 检查：
    echo     1. ST-Link 的 SWCLK / SWDIO / GND 是否接好
    echo     2. 板子是否有电（PC13 灯亮不亮）
    echo     3. 设备管理器里 ST-Link 是否正常
    echo   把上面最后 20 行发给我
    echo ############################################################
    pause
    exit /b 1
)

echo.
echo ============================================================
echo   完成！
echo ============================================================
if "%CHOICE%"=="1" (
    echo   板子会自己跑：闪5下 ^> 左轮正反转 ^> 右轮正反转
    echo               ^> 两轮同向 ^> 就地左转 ^> 就地右转
    echo   然后用手机连 HC-05，发 F 应该收到 ECHO,F
) else (
    echo   上电：闪 3 下 = 启动成功
    echo         1Hz 慢闪 = 待机（没收到遥控）
    echo         常亮      = 已连接
    echo         快闪      = 脱困中
)
echo.
pause
