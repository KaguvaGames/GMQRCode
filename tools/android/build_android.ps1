param([string]$Out = "$env:TEMP\GMQRCode\android", [switch]$Autotest)
# Builds the GMQRCode demo APK (com.kaguva.gmqrcode, arm64) on Windows, from a COPY of the project (never the repo folder).
#   powershell -ExecutionPolicy Bypass -File tools\android\build_android.ps1 [-Autotest] [-Out <folder>]
# Output: <Out>\gmqrcode-<demo|autotest>-debugkey-<yyyyMMdd-HHmm>-<commit>.apk, a release build signed with Android's debug key.
# -Autotest: the copy's demo starts the self-test as it opens (Android has no environment variables or command line);
# it writes "[GMQRCode autotest] done pass=N fail=M" to the log (adb logcat) and closes the app.
# Needs: JAVA_HOME (JDK 17), ANDROID_HOME (SDK with platform-tools), and -User, a GameMaker user folder (licence +
# local_settings.json with the jdk / sdk / ndk paths), passed through $env:GM_ANDROID_USER.
# Igor's release build stops at Gradle without a keystore: the script removes the empty release signing from the generated
# Gradle project, signs with the debug key and runs assembleRelease itself.
$ErrorActionPreference = "Continue"  # PowerShell 5 turns a native tool's stderr into errors: failures are checked below
$repo = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$project = "$repo\source\GMQRCode_gml"
$rt = Get-ChildItem "C:\ProgramData\GameMakerStudio2\Cache\runtimes\runtime-*" | Sort-Object Name | Select-Object -Last 1 -ExpandProperty FullName
$igor = "$rt\bin\igor\windows\x64\Igor.exe"
if (-not $env:GM_ANDROID_USER) { throw "Set GM_ANDROID_USER to a GameMaker user folder with the Android paths" }
if (-not $env:JAVA_HOME -or -not $env:ANDROID_HOME) { throw "Set JAVA_HOME and ANDROID_HOME" }
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:GRADLE_OPTS = "-Dorg.gradle.daemon=false"   # a leftover daemon keeps Igor's log open and another build's `gradle --stop` ends it

$stamp = Get-Date -Format "yyyyMMdd-HHmm"
$commit = (git -C $repo rev-parse --short HEAD 2>$null)
if (-not $commit) { $commit = "nocommit" } else { $commit = $commit.Trim() }
if (git -C $repo status --porcelain 2>$null) { $commit += "-dirty" }
$src = "$Out\src_$stamp"
New-Item -ItemType Directory -Force $src | Out-Null
robocopy $project $src /E /NFL /NDL /NJH /NJS /NP | Out-Null
if ($Autotest) {
    $create = "$src\objects\obj_qrcode_app\Create_0.gml"
    $c = [IO.File]::ReadAllText($create)
    $c = $c.Replace("if (autotest) qrcode_autotest_begin();", "autotest = true;`nif (autotest) qrcode_autotest_begin();")
    [IO.File]::WriteAllText($create, $c)
}
$pkg = "com.kaguva.gmqrcode"

$log = "$Out\igor_$stamp.log"
Push-Location $src   # Igor writes output\<Project> under the folder it starts from: keep it in the copy
& $igor -j=4 "--project=$src\GMQRCode.yyp" "--user=$env:GM_ANDROID_USER" "--runtimePath=$rt" "--cache=$src\_cache" "--temp=$src\_temp" "--config=Default" "--tf=$src\GMQRCode.apk" -- Android Package *> $log
Pop-Location
$proj = "$src\_cache\android\Default"
$gradle = "$proj\$pkg\build.gradle"
if (-not (Test-Path $gradle)) { throw "Igor made no Gradle project: see $log" }
$g = [IO.File]::ReadAllText($gradle)
$g = [regex]::Replace($g, "(?s)\tsigningConfigs \{.*?\n    \}\r?\n", "", 1)
$g = $g.Replace("signingConfig signingConfigs.release", "")
$g = $g.Replace("getIsDefault().set(true)", "getIsDefault().set(true)`n`t`t`tsigningConfig signingConfigs.debug")
[IO.File]::WriteAllText($gradle, $g)
Remove-Item "$proj\$pkg\build\outputs\apk\release\*.apk" -ErrorAction SilentlyContinue
& cmd /c "`"$proj\gradle\gradlew.bat`" -p `"$proj`" assembleRelease" *>> $log
$apk = Get-ChildItem "$proj\$pkg\build\outputs\apk\release\*.apk" -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
if (-not $apk) { throw "No APK: see $log" }
$tag = if ($Autotest) { "autotest" } else { "demo" }
$final = "$Out\gmqrcode-$tag-debugkey-$stamp-$commit.apk"
Copy-Item $apk $final
Remove-Item -Recurse -Force $src
"APK: $final ($([math]::Round((Get-Item $final).Length/1MB, 1)) MB)"
"Log: $log"
