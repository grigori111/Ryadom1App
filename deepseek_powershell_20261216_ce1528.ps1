# ============================================================
#  Скрипт создания Android-проекта "Рядом" (WebView-обёртка)
#  Запуск: powershell -ExecutionPolicy Bypass -File setup-ryadom.ps1
# ============================================================

$ErrorActionPreference = "Stop"
$ProjectName = "RyadomApp"
$Root = Join-Path (Get-Location) $ProjectName

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "  Создание Android-проекта: $ProjectName" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

# ===== 1. Создаём структуру папок =====
$folders = @(
    ".github\workflows",
    "gradle\wrapper",
    "app\src\main\java\com\ryadom\app",
    "app\src\main\res\layout",
    "app\src\main\res\values",
    "app\src\main\res\xml",
    "app\src\main\res\mipmap-mdpi",
    "app\src\main\res\mipmap-hdpi",
    "app\src\main\res\mipmap-xhdpi",
    "app\src\main\res\mipmap-xxhdpi",
    "app\src\main\res\mipmap-xxxhdpi",
    "app\src\main\assets\icons"
)

foreach ($f in $folders) {
    $path = Join-Path $Root $f
    if (-not (Test-Path $path)) {
        New-Item -ItemType Directory -Path $path -Force | Out-Null
        Write-Host "  [+] $f" -ForegroundColor Green
    }
}

# ===== 2. Функция записи файла (UTF-8 без BOM) =====
function Write-Utf8NoBom {
    param([string]$Path, [string]$Content)
    $utf8NoBom = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($Path, $Content, $utf8NoBom)
}

# ===== 3. .github/workflows/build-apk.yml =====
$workflow = @'
name: Build Android APK

on:
  push:
    branches: [ main ]
    tags: [ 'v*' ]
  workflow_dispatch:

jobs:
  build:
    runs-on: ubuntu-latest
    timeout-minutes: 20

    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Set up JDK 17
        uses: actions/setup-java@v4
        with:
          distribution: 'temurin'
          java-version: '17'

      - name: Cache Gradle
        uses: actions/cache@v4
        with:
          path: |
            ~/.gradle/caches
            ~/.gradle/wrapper
          key: gradle-${{ runner.os }}-${{ hashFiles('**/*.gradle*', '**/gradle-wrapper.properties') }}

      - name: Make gradlew executable
        run: chmod +x ./gradlew

      - name: Build Debug APK
        run: ./gradlew assembleDebug --no-daemon

      - name: Upload APK
        uses: actions/upload-artifact@v4
        with:
          name: Ryadom-APK
          path: app/build/outputs/apk/debug/app-debug.apk
          retention-days: 30

      - name: Create Release
        if: startsWith(github.ref, 'refs/tags/')
        uses: softprops/action-gh-release@v2
        with:
          files: app/build/outputs/apk/debug/app-debug.apk
          generate_release_notes: true
'@
Write-Utf8NoBom -Path (Join-Path $Root ".github\workflows\build-apk.yml") -Content $workflow

# ===== 4. Корневой build.gradle.kts =====
$rootGradle = @'
plugins {
    id("com.android.application") version "8.2.0" apply false
    id("org.jetbrains.kotlin.android") version "1.9.22" apply false
}
'@
Write-Utf8NoBom -Path (Join-Path $Root "build.gradle.kts") -Content $rootGradle

# ===== 5. settings.gradle.kts =====
$settings = @'
pluginManagement {
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}
dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }
}
rootProject.name = "RyadomApp"
include(":app")
'@
Write-Utf8NoBom -Path (Join-Path $Root "settings.gradle.kts") -Content $settings

# ===== 6. gradle.properties =====
$gradleProps = @'
org.gradle.jvmargs=-Xmx2048m -Dfile.encoding=UTF-8
android.useAndroidX=true
kotlin.code.style=official
android.nonTransitiveRClass=true
'@
Write-Utf8NoBom -Path (Join-Path $Root "gradle.properties") -Content $gradleProps

# ===== 7. app/build.gradle.kts =====
$appGradle = @'
plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "com.ryadom.app"
    compileSdk = 34

    defaultConfig {
        applicationId = "com.ryadom.app"
        minSdk = 24
        targetSdk = 34
        versionCode = 1
        versionName = "1.0.0"
    }

    buildTypes {
        debug {
            applicationIdSuffix = ".debug"
            versionNameSuffix = "-debug"
        }
        release {
            isMinifyEnabled = false
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
}

dependencies {
    implementation("androidx.core:core-ktx:1.12.0")
    implementation("androidx.appcompat:appcompat:1.6.1")
    implementation("com.google.android.material:material:1.11.0")
}
'@
Write-Utf8NoBom -Path (Join-Path $Root "app\build.gradle.kts") -Content $appGradle

# ===== 8. app/proguard-rules.pro =====
$proguard = @'
# Оставляем классы WebView
-keepclassmembers class * extends android.webkit.WebView { *; }
-keepclassmembers class android.webkit.WebView { *; }
'@
Write-Utf8NoBom -Path (Join-Path $Root "app\proguard-rules.pro") -Content $proguard

# ===== 9. AndroidManifest.xml =====
$manifest = @'
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    package="com.ryadom.app">

    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />

    <application
        android:allowBackup="true"
        android:icon="@mipmap/ic_launcher"
        android:label="@string/app_name"
        android:roundIcon="@mipmap/ic_launcher_round"
        android:supportsRtl="true"
        android:theme="@style/Theme.Ryadom"
        android:usesCleartextTraffic="true"
        android:networkSecurityConfig="@xml/network_security_config">

        <activity
            android:name=".MainActivity"
            android:exported="true"
            android:configChanges="orientation|screenSize|keyboardHidden"
            android:screenOrientation="portrait">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>
    </application>
</manifest>
'@
Write-Utf8NoBom -Path (Join-Path $Root "app\src\main\AndroidManifest.xml") -Content $manifest

# ===== 10. MainActivity.kt =====
$mainActivity = @'
package com.ryadom.app

import android.annotation.SuppressLint
import android.os.Bundle
import android.webkit.WebView
import android.webkit.WebViewClient
import android.webkit.WebSettings
import android.webkit.WebChromeClient
import android.webkit.GeolocationPermissions
import androidx.appcompat.app.AppCompatActivity
import androidx.core.view.WindowCompat

class MainActivity : AppCompatActivity() {

    private lateinit var webView: WebView

    @SuppressLint("SetJavaScriptEnabled")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_main)

        WindowCompat.setDecorFitsSystemWindows(window, false)

        webView = findViewById(R.id.webView)

        webView.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            databaseEnabled = true
            allowFileAccess = true
            allowContentAccess = true
            setGeolocationEnabled(true)
            cacheMode = WebSettings.LOAD_DEFAULT
            mixedContentMode = WebSettings.MIXED_CONTENT_COMPATIBILITY_MODE
            loadWithOverviewMode = true
            useWideViewPort = true
            builtInZoomControls = false
            displayZoomControls = false
        }

        webView.webViewClient = WebViewClient()
        webView.webChromeClient = object : WebChromeClient() {
            override fun onGeolocationPermissionsShowPrompt(
                origin: String?,
                callback: GeolocationPermissions.Callback?
            ) {
                callback?.invoke(origin, true, false)
            }
        }

        webView.loadUrl("file:///android_asset/index.html")
    }

    override fun onBackPressed() {
        if (webView.canGoBack()) webView.goBack()
        else super.onBackPressed()
    }
}
'@
Write-Utf8NoBom -Path (Join-Path $Root "app\src\main\java\com\ryadom\app\MainActivity.kt") -Content $mainActivity

# ===== 11. activity_main.xml =====
$activityMain = @'
<?xml version="1.0" encoding="utf-8"?>
<FrameLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent"
    android:layout_height="match_parent">

    <WebView
        android:id="@+id/webView"
        android:layout_width="match_parent"
        android:layout_height="match_parent" />
</FrameLayout>
'@
Write-Utf8NoBom -Path (Join-Path $Root "app\src\main\res\layout\activity_main.xml") -Content $activityMain

# ===== 12. strings.xml =====
$strings = @'
<resources>
    <string name="app_name">Рядом</string>
</resources>
'@
Write-Utf8NoBom -Path (Join-Path $Root "app\src\main\res\values\strings.xml") -Content $strings

# ===== 13. colors.xml =====
$colors = @'
<resources>
    <color name="purple">#7C3AED</color>
    <color name="purple_dark">#5B21B6</color>
    <color name="yellow">#FACC15</color>
    <color name="bg">#F6F4FB</color>
    <color name="white">#FFFFFF</color>
</resources>
'@
Write-Utf8NoBom -Path (Join-Path $Root "app\src\main\res\values\colors.xml") -Content $colors

# ===== 14. themes.xml =====
$themes = @'
<resources>
    <style name="Theme.Ryadom" parent="Theme.MaterialComponents.DayNight.NoActionBar">
        <item name="colorPrimary">@color/purple</item>
        <item name="colorPrimaryDark">@color/purple_dark</item>
        <item name="colorAccent">@color/yellow</item>
        <item name="android:windowBackground">@color/bg</item>
        <item name="android:statusBarColor">@color/white</item>
        <item name="android:windowLightStatusBar">true</item>
    </style>
</resources>
'@
Write-Utf8NoBom -Path (Join-Path $Root "app\src\main\res\values\themes.xml") -Content $themes

# ===== 15. network_security_config.xml =====
$netSec = @'
<?xml version="1.0" encoding="utf-8"?>
<network-security-config>
    <domain-config cleartextTrafficPermitted="true">
        <domain includeSubdomains="true">maps.google.com</domain>
    </domain-config>
</network-security-config>
'@
Write-Utf8NoBom -Path (Join-Path $Root "app\src\main\res\xml\network_security_config.xml") -Content $netSec

# ===== 16. gradle-wrapper.properties =====
$wrapperProps = @'
distributionBase=GRADLE_USER_HOME
distributionPath=wrapper/dists
distributionUrl=https\://services.gradle.org/distributions/gradle-8.5-bin.zip
zipStoreBase=GRADLE_USER_HOME
zipStorePath=wrapper/dists
'@
Write-Utf8NoBom -Path (Join-Path $Root "gradle\wrapper\gradle-wrapper.properties") -Content $wrapperProps

# ===== 17. .gitignore =====
$gitignore = @'
*.iml
.gradle/
local.properties
.idea/
.DS_Store
build/
captures/
.externalNativeBuild/
.cxx/
*.apk
*.keystore
'@
Write-Utf8NoBom -Path (Join-Path $Root ".gitignore") -Content $gitignore

# ===== 18. README.md =====
$readme = @'
# Рядом — Android-приложение

WebView-обёртка для сайта «Рядом».

## Сборка

1. Запушьте проект в GitHub
2. Actions → Build Android APK
3. Скачайте APK из Artifacts

## Что внутри

- `index.html` — сайт
- `admin.html` — админка
- `manifest.json`, `sw.js` — PWA
- `icons/` — иконки
'@
Write-Utf8NoBom -Path (Join-Path $Root "README.md") -Content $readme

# ===== 19. Создаём placeholder для иконки (если нет) =====
$placeholderSvg = @'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" width="512" height="512">
  <defs>
    <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#7c3aed"/>
      <stop offset="55%" stop-color="#9d6bf0"/>
      <stop offset="100%" stop-color="#facc15"/>
    </linearGradient>
  </defs>
  <rect width="512" height="512" rx="112" fill="url(#bg)"/>
  <circle cx="430" cy="80" r="160" fill="#ffffff" opacity="0.12"/>
  <circle cx="80" cy="430" r="130" fill="#ffffff" opacity="0.08"/>
  <circle cx="256" cy="256" r="170" fill="#ffffff"/>
  <text x="256" y="330" font-family="Arial, sans-serif" font-size="220" font-weight="900"
        fill="#5b21b6" text-anchor="middle">Р</text>
  <circle cx="378" cy="134" r="38" fill="#facc15"/>
</svg>
'@
Write-Utf8NoBom -Path (Join-Path $Root "app\src\main\assets\icons\icon.svg") -Content $placeholderSvg

# ===== 20. Итог =====
Write-Host ""
Write-Host "==========================================" -ForegroundColor Green
Write-Host "  ✅ Проект создан: $Root" -ForegroundColor Green
Write-Host "==========================================" -ForegroundColor Green
Write-Host ""
Write-Host "Что дальше:" -ForegroundColor Yellow
Write-Host ""
Write-Host "1. Скопируй свои HTML-файлы в:" -ForegroundColor White
Write-Host "   $Root\app\src\main\assets\" -ForegroundColor Cyan
Write-Host "   → index.html, admin.html, manifest.json, sw.js" -ForegroundColor Gray
Write-Host ""
Write-Host "2. Сгенерируй PNG-иконки и положи в:" -ForegroundColor White
Write-Host "   $Root\app\src\main\assets\icons\" -ForegroundColor Cyan
Write-Host "   → icon-192.png, icon-512.png, icon-maskable-192.png, icon-maskable-512.png" -ForegroundColor Gray
Write-Host ""
Write-Host "3. Скачай gradle-wrapper.jar и положи в:" -ForegroundColor White
Write-Host "   $Root\gradle\wrapper\gradle-wrapper.jar" -ForegroundColor Cyan
Write-Host "   → https://github.com/gradle/gradle/raw/v8.5.0/gradle/wrapper/gradle-wrapper.jar" -ForegroundColor Gray
Write-Host ""
Write-Host "4. Создай gradlew и gradlew.bat (скрипты Gradle):" -ForegroundColor White
Write-Host "   → https://github.com/gradle/gradle/tree/v8.5.0" -ForegroundColor Gray
Write-Host ""
Write-Host "5. Запушь в GitHub:" -ForegroundColor White
Write-Host "   cd $Root" -ForegroundColor Cyan
Write-Host "   git init" -ForegroundColor Cyan
Write-Host "   git add ." -ForegroundColor Cyan
Write-Host "   git commit -m 'Initial commit'" -ForegroundColor Cyan
Write-Host "   git branch -M main" -ForegroundColor Cyan
Write-Host "   git remote add origin https://github.com/ТВОЙ_НИК/RyadomApp.git" -ForegroundColor Cyan
Write-Host "   git push -u origin main" -ForegroundColor Cyan
Write-Host ""
Write-Host "6. Actions → Build Android APK → Artifacts → скачай APK" -ForegroundColor White
Write-Host ""