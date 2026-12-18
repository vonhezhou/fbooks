#!/usr/bin/env python3
"""使用项目独立 Flutter SDK，避免修改其他项目共用的 SDK。"""

import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from urllib.parse import urlparse
from urllib.request import url2pathname
import uuid


ROOT = Path(__file__).resolve().parent.parent
PATCHES = ROOT / "tool/flutter_patches"
TARGET = "packages/flutter/lib/src/semantics/semantics.dart"


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def tree_path(path):
    # Windows SDK 含超出 MAX_PATH 的测试资源。仅文件树操作使用扩展路径，Git 仍用普通路径。
    if os.name != "nt" or str(path).startswith("\\\\?\\"):
        return path
    name = str(path.absolute())
    return Path("\\\\?\\UNC\\" + name[2:] if name.startswith("\\\\") else "\\\\?\\" + name)


def original_source(path):
    data = path.read_bytes()
    # Windows 官方压缩包检出 CRLF，补丁清单记录 Git 中的 LF 字节。
    return data.replace(b"\r\n", b"\n") if os.name == "nt" else data


def patch_entries(manifest):
    return [{"target": TARGET, **manifest}, *manifest.get("additionalPatches", [])]


def expected_targets(manifest):
    return sorted(entry["target"] for entry in patch_entries(manifest))


def configuration():
    manifest = json.loads((PATCHES / "manifest.json").read_text())
    if manifest["schemaVersion"] != 1 or manifest["target"] != TARGET:
        raise RuntimeError("不支持的 SDK 补丁清单")
    entries = patch_entries(manifest)
    allowed = {TARGET, "packages/flutter/lib/src/rendering/object.dart"}
    if len(expected_targets(manifest)) != len(set(expected_targets(manifest))) or not set(expected_targets(manifest)) <= allowed:
        raise RuntimeError("不支持的 SDK 补丁目标")
    for entry in entries:
        if not re.fullmatch(r"[a-zA-Z0-9-]{1,64}", patch_id(entry)):
            raise RuntimeError("不支持的 SDK 补丁标识")
        patch = PATCHES / entry["patchFile"]
        if (patch.parent != PATCHES or patch.resolve().parent != PATCHES.resolve()
                or digest(patch) != entry["patchSHA256"]):
            raise RuntimeError("SDK 补丁摘要不匹配")
    return manifest, PATCHES / manifest["patchFile"]


def validate_sdk(sdk, manifest, patched):
    (sdk / "bin/cache").resolve().relative_to(sdk.resolve())
    version = json.loads((sdk / "bin/cache/flutter.version.json").read_text())
    for key in ("frameworkRevision", "engineRevision"):
        if version[key] != manifest[key]:
            raise RuntimeError("SDK 版本不匹配：" + key)
    for entry in patch_entries(manifest):
        target = sdk / entry["target"]
        # 每个补丁目标均须留在独立SDK内。
        target.resolve().relative_to(sdk.resolve())
        expected = entry["patchedSHA256" if patched else "originalSHA256"]
        actual = digest(target) if patched else hashlib.sha256(original_source(target)).hexdigest()
        if actual != expected:
            raise RuntimeError("SDK 语义源码摘要不匹配：" + entry["target"])


def git(sdk, *arguments):
    return subprocess.check_output(
        ["git", "-C", str(sdk), *arguments], text=True
    ).strip()


def patch_id(entry):
    return entry["patchId"] if "patchId" in entry else entry["upstreamCommit"][:12]


def sdk_path(manifest):
    name = manifest["sdkVersion"] + "-" + "-".join(patch_id(entry) for entry in patch_entries(manifest))
    return ROOT / ".toolchains/flutter" / name


def validate_package_sdk(sdk):
    config = ROOT / ".dart_tool/package_config.json"
    if not config.exists():
        return
    packages = json.loads(config.read_text())["packages"]
    for package in packages:
        name = package["name"]
        if name not in ("flutter", "flutter_test", "flutter_localizations", "flutter_web_plugins"):
            continue
        uri = urlparse(package["rootUri"])
        if uri.scheme not in ("", "file") or uri.netloc:
            raise RuntimeError("包配置仍引用其他 Flutter SDK；先运行 tool/flutter pub get --enforce-lockfile")
        actual = Path(url2pathname(uri.path))
        if not actual.is_absolute():
            actual = config.parent / actual
        if actual.resolve() != (sdk / "packages" / name).resolve():
            raise RuntimeError("包配置仍引用其他 Flutter SDK；先运行 tool/flutter pub get --enforce-lockfile")


def prepare(source, destination, manifest, patch):
    if destination.exists():
        raise RuntimeError("独立 SDK 已存在；不覆盖，请先检查现有目录")
    source = source.resolve(strict=True)
    validate_sdk(source, manifest, patched=False)
    if not (source / ".git").is_dir() or (source / ".git").is_symlink():
        raise RuntimeError("源 SDK 必须有独立 .git 目录，不复制外部 Git 工作区引用")
    # 框架内部的相对链接可以复制，指向 SDK 外的可写缓存链接不能继承。
    for directory in ("bin/cache", "packages/flutter_tools/.dart_tool"):
        folder = source / directory
        folder.resolve().relative_to(source)
        for link in folder.rglob("*"):
            if link.is_symlink():
                link.resolve().relative_to(source)
    if git(source, "rev-parse", "HEAD") != manifest["frameworkRevision"]:
        raise RuntimeError("源 SDK Git 提交不匹配")
    if git(source, "status", "--porcelain", "--untracked-files=no"):
        raise RuntimeError("源 SDK 有修改，拒绝复制")
    subprocess.run(
        ["git", "check-ignore", "-q", str(destination.relative_to(ROOT))],
        cwd=ROOT,
        check=True,
    )
    destination.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    stage = destination.parent / (".prepare-" + uuid.uuid4().hex)
    try:
        if sys.platform == "darwin":
            # APFS 写时复制，缓存也是独立文件；禁止共享可写缓存的符号链接。
            subprocess.run(["cp", "-cR", str(source), str(stage)], check=True)
        else:
            shutil.copytree(tree_path(source), tree_path(stage), symlinks=True)
        if os.name == "nt":
            for entry in patch_entries(manifest):
                target = stage / entry["target"]
                target.resolve().relative_to(stage.resolve())
                target.write_bytes(original_source(target))
            # 仅约束两个补丁目标，避免改变其他 SDK 文件的检出方式。
            attributes = stage / ".git/info/attributes"
            attributes.resolve().relative_to((stage / ".git").resolve())
            attributes.parent.mkdir(exist_ok=True)
            with attributes.open("a", encoding="utf-8", newline="\n") as rules:
                rules.write("\n")
                for name in expected_targets(manifest):
                    rules.write(f"/{name} text eol=lf\n")
        for patch_path in [patch, *(PATCHES / entry["patchFile"] for entry in manifest.get("additionalPatches", []))]:
            subprocess.run(["git", "apply", "--check", str(patch_path)], cwd=stage, check=True)
            subprocess.run(["git", "apply", str(patch_path)], cwd=stage, check=True)
        validate_sdk(stage, manifest, patched=True)
        if git(stage, "diff", "--name-only").splitlines() != expected_targets(manifest):
            raise RuntimeError("独立 SDK 出现补丁范围外的修改")
        (stage / "fbooks-sdk-patch.json").write_text(
            json.dumps(manifest, indent=2) + "\n"
        )
        if destination.exists():
            raise RuntimeError("准备期间目标目录出现，不覆盖")
        stage.rename(destination)
    finally:
        # stage 由本次唯一生成，绝不清理已有 SDK 或源目录。
        if stage.exists():
            shutil.rmtree(tree_path(stage))
    validate_sdk(source, manifest, patched=False)


def main(arguments):
    manifest, patch = configuration()
    destination = sdk_path(manifest)
    if arguments[:1] == ["--prepare"]:
        if len(arguments) != 3 or arguments[1] != "--source":
            raise RuntimeError("用法：tool/flutter --prepare --source /path/to/flutter")
        prepare(Path(arguments[2]), destination, manifest, patch)
        print("项目独立 SDK 已准备：" + str(destination))
        return
    if not (destination / "fbooks-sdk-patch.json").is_file():
        raise RuntimeError("先运行 tool/flutter --prepare --source /path/to/flutter")
    if json.loads((destination / "fbooks-sdk-patch.json").read_text()) != manifest:
        raise RuntimeError("独立 SDK 清单不匹配")
    validate_sdk(destination, manifest, patched=True)
    if git(destination, "rev-parse", "HEAD") != manifest["frameworkRevision"]:
        raise RuntimeError("独立 SDK 提交已变化")
    if git(destination, "diff", "--name-only").splitlines() != expected_targets(manifest):
        raise RuntimeError("独立 SDK 出现补丁范围外的修改")
    if arguments[:1] and arguments[0] in ("analyze", "test", "build", "run", "drive", "attach"):
        validate_package_sdk(destination)
    executable = destination / "bin" / ("flutter.bat" if os.name == "nt" else "flutter")
    environment = os.environ.copy()
    environment["FLUTTER_ROOT"] = str(destination)
    print("fbooks Flutter " + manifest["sdkVersion"] + " + " +
          " + ".join(patch_id(entry) for entry in patch_entries(manifest)),
          file=sys.stderr, flush=True)
    if os.name == "nt":
        raise SystemExit(subprocess.call([str(executable), *arguments], env=environment))
    os.execve(str(executable), [str(executable), *arguments], environment)


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except (OSError, ValueError, KeyError, RuntimeError, subprocess.CalledProcessError) as error:
        print("Flutter SDK 准备/校验失败：" + str(error), file=sys.stderr)
        raise SystemExit(1)
