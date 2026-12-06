# build_apk.ps1 —— 用裸工具链（javac + aapt2 + d8 + zipalign + apksigner）构建 APK
# 不需要 Android Studio / Gradle，只需要 JDK 与 Android build-tools。
#
# 用法：
#   $env:JAVA_HOME   = "C:\path\to\jdk-17"
#   $env:BUILD_TOOLS = "C:\path\to\build-tools\34.0.0"
#   $env:ANDROID_JAR = "C:\path\to\platforms\android-34\android.jar"
#   Invoke-Expression (Get-Content .\tools\build_apk.ps1 -Raw -Encoding UTF8)
#   Build-Apk -Project "software\app\android" -Out "software\app\car_rc.apk"

function Build-Apk {
    param(
        [string]$Project = "software\app\android",
        [string]$Out = "software\app\car_rc.apk",
        [string]$JavaHome = $env:JAVA_HOME,
        [string]$BuildTools = $env:BUILD_TOOLS,
        [string]$AndroidJar = $env:ANDROID_JAR
    )

    $ErrorActionPreference = 'Stop'
    $java = Join-Path $JavaHome "bin\java.exe"
    $javac = Join-Path $JavaHome "bin\javac.exe"
    $keytool = Join-Path $JavaHome "bin\keytool.exe"
    $jar = Join-Path $JavaHome "bin\jar.exe"
    foreach ($f in @($java, $javac, $keytool, $jar)) { if (-not (Test-Path $f)) { throw "缺少 $f" } }
    foreach ($f in @("$BuildTools\aapt2.exe", "$BuildTools\zipalign.exe", "$BuildTools\lib\d8.jar", "$BuildTools\lib\apksigner.jar", $AndroidJar)) {
        if (-not (Test-Path $f)) { throw "缺少 $f" }
    }

    $root = (Resolve-Path ".").Path
    $b = Join-Path $root "_w\build"
    New-Item -ItemType Directory -Force -Path $b, "$b\classes", "$b\dex" | Out-Null

    $manifest = Join-Path $Project "app\src\main\AndroidManifest.xml"
    $srcDir = Join-Path $Project "app\src\main\java"
    $srcFile = Join-Path $srcDir "ai\solo\bluecar\MainActivity.java"

    Write-Host "[1/6] aapt2 link"
    & "$BuildTools\aapt2.exe" link -o "$b\base.apk" -I $AndroidJar --manifest $manifest `
        --min-sdk-version 23 --target-sdk-version 34 --version-code 1 --version-name 1.0
    if ($LASTEXITCODE -ne 0) { throw "aapt2 link 失败" }

    Write-Host "[2/6] javac（必须带 -encoding UTF-8，否则中文注释报 GBK 错）"
    Remove-Item "$b\classes" -Recurse -Force -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Force -Path "$b\classes" | Out-Null
    & $javac -encoding UTF-8 -source 8 -target 8 -bootclasspath $AndroidJar -d "$b\classes" $srcFile
    if ($LASTEXITCODE -ne 0) { throw "javac 失败" }

    Write-Host "[3/6] jar + d8"
    & $jar cf "$b\classes.jar" -C "$b\classes" .
    Remove-Item "$b\dex" -Recurse -Force -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Force -Path "$b\dex" | Out-Null
    & $java -cp "$BuildTools\lib\d8.jar" com.android.tools.r8.D8 --lib $AndroidJar --min-api 23 --output "$b\dex" "$b\classes.jar"
    if ($LASTEXITCODE -ne 0) { throw "d8 失败" }

    Write-Host "[4/6] 把 classes.dex 放进 APK"
    Copy-Item "$b\base.apk" "$b\unsigned.apk" -Force
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [System.IO.Compression.ZipFile]::Open("$b\unsigned.apk", 'Update')
    try {
        [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
            $zip, "$b\dex\classes.dex", "classes.dex",
            [System.IO.Compression.CompressionLevel]::Optimal)
    } finally { $zip.Dispose() }

    Write-Host "[5/6] zipalign"
    & "$BuildTools\zipalign.exe" -p 4 "$b\unsigned.apk" "$b\aligned.apk"
    if ($LASTEXITCODE -ne 0) { throw "zipalign 失败" }

    Write-Host "[6/6] 签名"
    $ks = "$b\debug.keystore"
    if (-not (Test-Path $ks)) {
        # 注意：-dname 里有空格，必须整体加引号，否则会被拆成多个参数
        & $keytool -genkeypair -keystore $ks -alias androiddebugkey `
            -storepass android -keypass android `
            -dname "CN=AndroidDebug,O=Android,C=US" `
            -keyalg RSA -keysize 2048 -validity 10000
        if ($LASTEXITCODE -ne 0) { throw "keytool 失败" }
    }
    $outFull = if ([System.IO.Path]::IsPathRooted($Out)) { $Out } else { Join-Path $root $Out }
    & $java -jar "$BuildTools\lib\apksigner.jar" sign --ks $ks --ks-pass pass:android `
        --key-pass pass:android --out $outFull "$b\aligned.apk"
    if ($LASTEXITCODE -ne 0) { throw "apksigner 失败" }

    & $java -jar "$BuildTools\lib\apksigner.jar" verify "$outFull"
    if ($LASTEXITCODE -ne 0) { throw "签名校验失败" }

    Write-Host ("OK -> {0}  ({1} KB)" -f $outFull, [math]::Round((Get-Item $outFull).Length / 1KB, 1))
}
