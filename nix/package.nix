# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT
#
# OPI（小欧输入法）Linux 端：fcitx5 插件（Rust cdylib + C++ 胶水）+ 桌面应用
# （Compose Desktop：设置窗 / 状态栏 / 符号页 / 虚拟键盘 / 剪贴板 / 语音）+ opi-ctl。
# 与发行版 deb/rpm 是同一套源码与功能，按 Nix 布局安装：
#   $out/lib/fcitx5/                 插件 .so（fcitx5-with-addons 经 FCITX_ADDON_DIRS 加载）
#   $out/share/fcitx5/{addon,inputmethod,themes}/
#   $out/share/opi/                  词库/符号表（fcitx5 经 XDG_DATA_DIRS 查找）
#   $out/lib/opi/{opi.jar,libopi_ffi.so} + $out/bin/opi（用 nixpkgs 的 JDK 启动）
#   $out/bin/opi-ctl、$out/share/applications/opi-settings.desktop、
#   $out/etc/xdg/autostart/opi-statusbar.desktop
{
  lib,
  stdenv,
  fetchurl,
  runCommand,
  rustPlatform,
  cargo,
  rustc,
  cmake,
  pkg-config,
  jdk21,
  jre21_minimal,
  unzip,
  makeWrapper,
  patchelf,
  fcitx5,
  dbus,
  libGL,
  libX11,
  libXext,
  libXrender,
  libXtst,
  libXi,
  libXcursor,
  libXrandr,
  libXfixes,
  libxcb,
  libxkbcommon,
  fontconfig,
  freetype,
  alsa-lib,
  libpulseaudio,
}:

let
  version = (lib.importTOML ../Cargo.toml).workspace.package.version;

  # 源码子集：只带构建真正读到的文件/目录（desktop/build 等本机构建产物不进 store）。
  desktopSrc = lib.fileset.difference ../desktop (
    lib.fileset.unions [
      (lib.fileset.maybeMissing ../desktop/build)
      (lib.fileset.maybeMissing ../desktop/.gradle)
      (lib.fileset.maybeMissing ../desktop/.kotlin)
      (lib.fileset.maybeMissing ../desktop/.claude-flow)
      (lib.fileset.maybeMissing ../desktop/bin)
    ]
  );
  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../Cargo.toml
      ../Cargo.lock
      ../crates
      desktopSrc
      ../shared
      ../data/generated/fallback.opid
      ../data/generated/wubi86.opid
      ../data/generated/wubi98.opid
      ../data/raw/emoji.tsv
      ../data/raw/emoji_keywords.tsv
      ../data/raw/en_words.pack
      ../data/raw/kaomoji.tsv
      ../data/raw/kangxi.tsv
      ../data/raw/high_freq.tsv
      ../data/raw/name_keywords.tsv
      ../data/raw/polyphone.tsv
      ../data/raw/symbol_blocks.tsv
      ../data/raw/symbols.tsv
      ../data/raw/trad_chars.tsv
      ../data/raw/LICENSES.md
      ../data/raw/GPL-3.0.txt
      ../android/app/src/main/assets/luna.opid
      ../android/app/src/main/assets/trad.opid
      ../android/app/src/main/assets/symbol_categories.tsv
      ../docs/opi-pet.svg
      ../docs/opi-pet-app.svg
      ../LICENSE
    ];
  };

  cargoDeps = rustPlatform.importCargoLock { lockFile = ../Cargo.lock; };

  # Gradle 9.1.0 发行包（与 desktop/gradle/wrapper/gradle-wrapper.properties 的
  # distributionUrl / distributionSha256Sum 对齐；-all 与 wrapper 完全相同）。
  gradleDist = fetchurl {
    urls = [
      "https://mirrors.cloud.tencent.com/gradle/gradle-9.1.0-all.zip"
      "https://repo.huaweicloud.com/gradle/gradle-9.1.0-all.zip"
      "https://services.gradle.org/distributions/gradle-9.1.0-all.zip"
    ];
    hash = "sha256-uE4E+oRf7LpIVR9CWVdkEHT8wAqIqE0qrlgIdDs1/IU=";
  };

  # 离线 Maven 仓库：nix/gradle-artifacts.json 逐文件 pin 了构建用到的全部
  # jar/aar/pom/module 的 SHA-256（由一次干净构建的 Gradle 缓存导出；升级 desktop
  # 依赖时重跑一次 packageUberJarForCurrentOS 并重新导出该清单）。
  gradleArtifacts = builtins.fromJSON (builtins.readFile ./gradle-artifacts.json);
  gradleRepo = runCommand "opi-gradle-m2-repository" { } (
    "mkdir -p $out\n"
    + lib.concatMapStringsSep "\n" (
      a:
      let
        artifact = fetchurl (
          if a.repo == "google" then
            {
              urls = [
                "https://maven.aliyun.com/repository/google/${a.path}"
                "https://dl.google.com/dl/android/maven2/${a.path}"
              ];
              inherit (a) hash;
            }
          else
            {
              urls = [
                "https://maven.aliyun.com/repository/gradle-plugin/${a.path}"
                "https://repo.maven.apache.org/maven2/${a.path}"
                "https://plugins.gradle.org/m2/${a.path}"
              ];
              inherit (a) hash;
            }
        );
      in
      ''install -Dm644 ${artifact} "$out/${a.path}"''
    ) gradleArtifacts
  );

  # 桌面应用运行时用 jlink 裁出来的最小 JRE（比完整 JDK 小 ~700MB）：
  # java.desktop = Compose/AWT/Swing；jdk.crypto.ec = 更新检查与语音/词库下载的 TLS；
  # jdk.unsupported = JNA/Compose 用到的 sun.misc.Unsafe；其余为常见依赖。
  jre = jre21_minimal.override {
    modules = [
      "java.base"
      "java.desktop"
      "java.logging"
      "java.prefs"
      "java.xml"
      "java.management"
      "java.naming"
      "java.net.http"
      "jdk.crypto.ec"
      "jdk.unsupported"
      "jdk.localedata"
      "jdk.zipfs"
    ];
  };

  # 桌面应用运行时（Skiko 渲染 + AWT + 语音引擎下载后的 .so 需要 libstdc++/libgomp）。
  runtimeLibs = [
    libGL
    libX11
    libXext
    libXrender
    libXtst
    libXi
    libXcursor
    libXrandr
    libXfixes
    libxcb
    libxkbcommon
    fontconfig
    freetype
    alsa-lib
    libpulseaudio
    (lib.getLib stdenv.cc.cc)
  ];
  gccLibPath = lib.makeLibraryPath [ (lib.getLib stdenv.cc.cc) ];
  fcitxLibPath = lib.makeLibraryPath [ fcitx5 ];
in
stdenv.mkDerivation {
  pname = "opi";
  inherit version src;

  nativeBuildInputs = [
    cargo
    rustc
    rustPlatform.cargoSetupHook
    cmake
    pkg-config
    jdk21
    unzip
    makeWrapper
    patchelf
  ];

  inherit cargoDeps;

  buildInputs = [ fcitx5 ];

  # 手动安排各构建步骤（CMake 只构建 fcitx5 胶水，不接管整个工程的 configure/build）。
  dontUseCmakeConfigure = true;

  buildPhase = ''
    runHook preBuild

    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"

    # Rust：fcitx5 插件 cdylib、桌面剪切板库 opi_ffi、opi-ctl。
    cargo build --release --locked --offline -p fcitx5_opi -p opi_ffi
    cargo build --release --locked --offline -p opi-tools --bin opi-ctl

    # fcitx5 胶水：find_package(Fcitx5*) 走 nixpkgs 的 fcitx5；落点显式指到 $out
    # （不能落到 nixpkgs 的 fcitx5 store 里）。
    cmake -S crates/fcitx5-opi/cpp -B build-fcitx5 \
      -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_PREFIX_PATH="${fcitx5}" \
      -DCMAKE_INSTALL_PREFIX="$out" \
      -DOPI_ADDON_DIR="$out/lib/fcitx5" \
      -DOPI_RUST_LIB="$PWD/target/release/libfcitx5_opi.so"
    cmake --build build-fcitx5 -j"$NIX_BUILD_CORES"

    # 桌面应用：Gradle 9.1.0 离线构建（仓库换成上面的本地 Maven 仓库）。
    substituteInPlace desktop/settings.gradle.kts \
      --replace-fail 'https://maven.aliyun.com/repository/google' "file://${gradleRepo}" \
      --replace-fail 'https://maven.aliyun.com/repository/gradle-plugin' "file://${gradleRepo}" \
      --replace-fail 'https://maven.aliyun.com/repository/public' "file://${gradleRepo}" \
      --replace-fail 'mavenCentral()' "maven { url = uri(\"file://${gradleRepo}\") }"
    unzip -q ${gradleDist} -d gradle-dist
    chmod +x gradle-dist/gradle-9.1.0/bin/gradle
    export JAVA_HOME="${jdk21}"
    export GRADLE_USER_HOME="$TMPDIR/gradle-home"
    export GRADLE_OPTS="-Duser.home=$HOME"
    OPI_FFI_LIB="$PWD/target/release/libopi_ffi.so" \
      gradle-dist/gradle-9.1.0/bin/gradle \
        -p desktop \
        --offline --no-daemon --no-watch-fs --console=plain \
        -Pkotlin.compiler.execution.strategy=in-process \
        -PopiPackageTier=normal \
        packageUberJarForCurrentOS

    # 版本漂移守卫：jar 名带 desktop/build.gradle.kts 的 opiAppVersion。
    test -f "desktop/build/compose/jars/opi-linux-x64-${version}.jar" || {
      echo "✗ 找不到 desktop/build/compose/jars/opi-linux-x64-${version}.jar" >&2
      echo "  检查 desktop/build.gradle.kts 的 opiAppVersion 与 Cargo.toml version 是否一致" >&2
      exit 1
    }

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    cmake --install build-fcitx5

    mkdir -p "$out/bin" "$out/lib/opi" "$out/share/applications" \
      "$out/etc/xdg/autostart" "$out/share/doc/opi"
    install -Dm755 target/release/opi-ctl "$out/bin/opi-ctl"
    install -Dm755 target/release/libopi_ffi.so "$out/lib/opi/libopi_ffi.so"
    install -Dm644 "desktop/build/compose/jars/opi-linux-x64-${version}.jar" \
      "$out/lib/opi/opi.jar"

    # 桌面应用启动器：最小 JRE 跑 uber jar；jpackage.app-path 指向本启动器
    # （状态栏单实例/自拉起、数据目录、图标等按 jpackage 语义找自己）；
    # 子进程要能在 PATH 找到 opi-ctl 与 dbus-send（busctl / fcitx5-remote 用宿主 PATH）。
    makeWrapper "${jre}/bin/java" "$out/bin/opi" \
      --add-flags "-Djpackage.app-path=$out/bin/opi" \
      --add-flags "-jar $out/lib/opi/opi.jar" \
      --set OPI_FFI_LIB "$out/lib/opi/libopi_ffi.so" \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibs}" \
      --prefix PATH : "$out/bin:${lib.makeBinPath [ dbus ]}"

    cat > "$out/share/applications/opi-settings.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=小欧输入法
Comment=小欧输入法 —— 学习 / 中文标点 / 模糊音 / 简拼 / Shift 切换中英文 / 皮肤
Comment[en]=opi IME — learning, punctuation, fuzzy pinyin, jianpin, shift toggle, skins
Exec=$out/bin/opi --settings
Icon=$out/share/icons/hicolor/scalable/apps/opi-pet-app.svg
Terminal=false
Categories=Utility;Settings;
Keywords=ime;input;fcitx5;opi;settings;
EOF

    cat > "$out/etc/xdg/autostart/opi-statusbar.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=小欧输入法 状态栏
Comment=小欧输入法悬浮状态栏（软键盘 / 符号 / 简繁 / 标点 / 中英 / 全半 / 设置）
Exec=$out/bin/opi --statusbar
Icon=$out/share/icons/hicolor/scalable/apps/opi-pet-app.svg
Terminal=false
NoDisplay=true
X-GNOME-Autostart-enabled=true
EOF

    install -Dm644 LICENSE "$out/share/doc/opi/LICENSE"
    install -Dm644 data/raw/LICENSES.md "$out/share/doc/opi/LICENSES.md"
    install -Dm644 data/raw/GPL-3.0.txt "$out/share/doc/opi/GPL-3.0.txt"

    runHook postInstall
  '';

  postFixup = ''
    # 插件在 fcitx5 进程里 dlopen：链接期 RPATH 被 CMake 的 INSTALL_RPATH="$ORIGIN"
    # 覆盖，这里补上 fcitx5 库目录（与 $ORIGIN 并存）及 Rust 运行库目录。
    patchelf --add-rpath "${fcitxLibPath}" "$out/lib/fcitx5/libfcitx5_opi_glue.so"
    patchelf --add-rpath "${gccLibPath}" "$out/lib/fcitx5/libfcitx5_opi.so"
    patchelf --add-rpath "${gccLibPath}" "$out/lib/opi/libopi_ffi.so"
    patchelf --add-rpath "${gccLibPath}" "$out/bin/opi-ctl"
  '';

  meta = {
    description = "OPI (Xiao Ou) Chinese input method: fcitx5 addon with desktop settings/status bar";
    homepage = "https://github.com/erikwang2013/opi";
    license = with lib.licenses; [
      mit
      lgpl3Only
      gpl3Only
      asl20
      unlicense
    ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "opi";
  };
}
