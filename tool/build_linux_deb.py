"""在 Ubuntu 24.04 amd64 上打包 tool/flutter build linux --release 的产物。"""

import argparse
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
APP_ID = "com.github.vonhezhou.fbooks"
DESKTOP = ROOT / "packaging/linux" / f"{APP_ID}.desktop"
BUNDLE = ROOT / "build/linux/x64/release/bundle"
OUTPUT = ROOT / "build/linux/deb"


def package_version(bundle, revision):
    # 使用产物中的实际版本，兼容 Flutter 构建参数覆盖 pubspec。
    info = json.loads((bundle / "data/flutter_assets/version.json").read_text())
    version = info["version"]
    build = info["build_number"]
    if (
        info["package_name"] != "fbooks"
        or not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version)
        or not re.fullmatch(r"[0-9]+", build)
        or revision < 1
    ):
        raise ValueError("需要 Fbooks 正式版本、数字构建号及正整数打包修订号")
    return f"{version}+{build}-{revision}"


def stage(bundle, package):
    for name in ("fbooks", "lib/libapp.so", "lib/libflutter_linux_gtk.so", "data/icudtl.dat"):
        if not (bundle / name).is_file():
            raise ValueError(f"缺少 Release 文件 {name}")
    # 不跟随指向构建机其他目录的链接，也不复制 bundle 旁的缓存和调试文件。
    if any(path.is_symlink() for path in bundle.rglob("*")):
        raise ValueError("Release 目录含符号链接，请先确认产物来源")
    app = package / "usr/lib/fbooks"
    app.mkdir(parents=True)
    for name in ("lib", "data"):
        shutil.copytree(bundle / name, app / name)
    shutil.copyfile(bundle / "fbooks", app / "fbooks")
    (package / "usr/bin").mkdir()
    (package / "usr/bin/fbooks").symlink_to("../lib/fbooks/fbooks")
    share = package / "usr/share"
    (share / "applications").mkdir(parents=True)
    shutil.copyfile(DESKTOP, share / "applications" / DESKTOP.name)
    (share / "pixmaps").mkdir()
    shutil.copyfile(ROOT / "launcher_icon/fbooks_icon.png", share / "pixmaps" / f"{APP_ID}.png")
    for path in package.rglob("*"):
        if not path.is_symlink():
            path.chmod(0o755 if path.is_dir() or path == app / "fbooks" else 0o644)
    return app


def build(revision):
    if subprocess.check_output(["dpkg", "--print-architecture"], text=True).strip() != "amd64":
        raise ValueError("仅支持在 amd64 上打包 Linux x64 Release")
    subprocess.run(["desktop-file-validate", DESKTOP], check=True)
    version = package_version(BUNDLE, revision)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=OUTPUT) as directory:
        work = Path(directory)
        package = work / "debian/fbooks"
        app = stage(BUNDLE, package)
        metadata = package / "DEBIAN"
        metadata.mkdir(mode=0o755)
        # dpkg-shlibdeps 需要源码包布局，以便区分随包私有库与系统动态库。
        (work / "debian/control").write_text(
            "Source: fbooks\n\nPackage: fbooks\nArchitecture: amd64\n"
        )
        libs = sorted((app / "lib").glob("*.so*"))
        shlibs = subprocess.check_output(
            ["dpkg-shlibdeps", "-O", "-ldebian/fbooks/usr/lib/fbooks/lib",
             app / "fbooks", *libs],
            cwd=work, text=True,
        ).strip()
        if not shlibs.startswith("shlibs:Depends="):
            raise ValueError("未能解析系统动态库依赖")
        # 动态加载和子进程使用的组件不会出现在 ELF 依赖表中。
        depends = shlibs.removeprefix("shlibs:Depends=")
        (metadata / "control").write_text(
            f"Package: fbooks\nVersion: {version}\nArchitecture: amd64\n"
            "Section: graphics\nPriority: optional\nMaintainer: Fbooks <fbooks@localhost>\n"
            f"Depends: {depends}, libgles2, libegl1, libgl1, libmpv2, libsqlite3-0, "
            "xdg-user-dirs, desktop-file-utils, "
            "shared-mime-info, xdg-desktop-portal, xdg-desktop-portal-gtk | xdg-desktop-portal-backend\n"
            "Recommends: gnome-keyring, fonts-noto-cjk\n"
            "Description: Local-first ebook, comic and audiobook reader\n"
        )
        name = f"fbooks_{version}_amd64.deb"
        subprocess.run(
            ["dpkg-deb", "--build", "--root-owner-group", package, work / name],
            check=True,
        )
        (work / name).replace(OUTPUT / name)
        print(OUTPUT / name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--revision", type=int, default=1, help="Debian 打包修订号")
    build(parser.parse_args().revision)
