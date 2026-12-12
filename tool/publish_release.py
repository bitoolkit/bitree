import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

from changelog import release_notes, unreleased_notes


UPLOAD_ATTEMPTS = 4
UPLOAD_BACKOFF_SECONDS = 2.0
_TRANSIENT_UPLOAD_ERROR = re.compile(
    r"HTTP (?:429|5\d\d)\b|connection reset|unexpected EOF|i/o timeout|"
    r"TLS handshake timeout|timed out|temporary failure|stream error",
    re.IGNORECASE,
)

PLATFORM_ASSET_PATTERNS = {
    "android": re.compile(
        r"^BITree-.+-android(?:-arm64-v8a(?:-[^.]+)?\.apk|(?:-[^.]+)?\.aab|-update\.json)$"
    ),
    "linux-x64": re.compile(
        r"^BITree-.+-(?:linux-x64\.tar\.xz|linux-update\.json)$"
    ),
    "linux-arm64": re.compile(
        r"^BITree-.+-linux-arm64(?:\.tar\.xz|-update\.json)$"
    ),
    "windows": re.compile(
        r"^BITree-.+-windows(?:-x64-setup(?:-[^.]+)?\.exe|-update\.json)$"
    ),
    "macos": re.compile(
        r"^BITree-.+-macos(?:-universal(?:-[^.]+)?\.zip|-update\.json)$"
    ),
    "ios": re.compile(
        r"^BITree-.+-ios(?:-arm64(?:-[^.]+)?\.ipa|-update\.json)$"
    ),
}


def gh(*arguments):
    subprocess.run(["gh", *arguments], check=True, stdout=subprocess.DEVNULL)


def gh_retry(
    *arguments,
    attempts=UPLOAD_ATTEMPTS,
    base_delay=UPLOAD_BACKOFF_SECONDS,
    ignore_not_found=False,
):
    command = ["gh", *arguments]
    for attempt in range(1, attempts + 1):
        result = subprocess.run(
            command,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.PIPE,
            text=True,
            check=False,
        )
        if result.returncode == 0:
            return
        stderr = result.stderr.strip()
        if ignore_not_found and "(HTTP 404)" in stderr:
            return
        if stderr:
            print(stderr, file=sys.stderr, flush=True)
        retryable = bool(_TRANSIENT_UPLOAD_ERROR.search(stderr))
        if not retryable or attempt == attempts:
            raise subprocess.CalledProcessError(
                result.returncode, command, stderr=result.stderr
            )
        delay = base_delay * (2 ** (attempt - 1))
        print(
            f"Retrying {' '.join(arguments[:3])} in {delay:.0f}s "
            f"(attempt {attempt + 1}/{attempts})...",
            file=sys.stderr,
            flush=True,
        )
        time.sleep(delay)


def upload_asset(
    tag,
    repository,
    asset,
    *,
    attempts=UPLOAD_ATTEMPTS,
    base_delay=UPLOAD_BACKOFF_SECONDS,
):
    gh_retry(
        "release",
        "upload",
        tag,
        "--repo",
        repository,
        "--clobber",
        str(asset),
        attempts=attempts,
        base_delay=base_delay,
    )


def github(path):
    result = subprocess.run(
        ["gh", "api", path], capture_output=True, text=True, check=False
    )
    if result.returncode == 0:
        return json.loads(result.stdout)
    if "(HTTP 404)" in result.stderr:
        return None

    raise SystemExit(result.stderr.strip())


def find_release(endpoint, tag):
    release = github(f"{endpoint}/releases/tags/{tag}")
    if release is not None:
        return release
    for candidate in github(f"{endpoint}/releases?per_page=100") or []:
        if candidate.get("tag_name") == tag:
            return candidate
    return None


def dev_tag_for(version):
    return version.split("-dev.")[0] + "-dev"


def matches_platform(name, platform):
    return bool(PLATFORM_ASSET_PATTERNS[platform].match(name))


def write_github_output(**values):
    output_path = os.environ.get("GITHUB_OUTPUT")
    if not output_path:
        return
    with open(output_path, "a", encoding="utf-8") as output:
        for key, value in values.items():
            output.write(f"{key}={value}\n")


def move_tag(endpoint, tag, sha):
    ref = github(f"{endpoint}/git/ref/tags/{tag}")
    if ref is not None:
        gh_retry(
            "api",
            "--method",
            "PATCH",
            f"{endpoint}/git/refs/tags/{tag}",
            "-f",
            f"sha={sha}",
            "-F",
            "force=true",
        )


def write_checksums(assets, path=Path("dist/SHA256SUMS.txt")):
    with path.open("w", encoding="utf-8") as output:
        for asset in assets:
            with asset.open("rb") as stream:
                digest = hashlib.file_digest(stream, "sha256").hexdigest()
            output.write(f"{digest}  {asset.name}\n")
    return path


def cleanup_older_dev_releases(endpoint, repository, current_tag):
    for release in github(f"{endpoint}/releases?per_page=100"):
        old_tag = release["tag_name"]
        if (
            release["prerelease"]
            and old_tag != current_tag
            and (
                old_tag == "dev"
                or re.fullmatch(r"v\d+\.\d+\.\d+-dev", old_tag)
            )
        ):
            gh_retry(
                "release",
                "delete",
                old_tag,
                "--repo",
                repository,
                "--cleanup-tag",
                "--yes",
                ignore_not_found=True,
            )


def stable_released(endpoint, dev_tag):
    stable_tag = dev_tag.removesuffix("-dev")
    stable = github(f"{endpoint}/releases/tags/{stable_tag}")
    return (
        stable is not None
        and not stable["draft"]
        and not stable["prerelease"]
    )


def dev_prepare(repository, sha, version):
    tag = dev_tag_for(version)
    endpoint = f"repos/{repository}"
    existing = find_release(endpoint, tag)

    if stable_released(endpoint, tag):
        if existing is not None:
            gh_retry(
                "release",
                "delete",
                tag,
                "--repo",
                repository,
                "--cleanup-tag",
                "--yes",
                ignore_not_found=True,
            )
        write_github_output(should_publish="false")
        return

    Path("dist").mkdir(exist_ok=True)
    notes = Path("dist/release-notes.md")
    notes.write_text(unreleased_notes(), encoding="utf-8")

    if existing is None:
        gh_retry(
            "release",
            "create",
            tag,
            "--repo",
            repository,
            "--target",
            sha,
            "--draft",
            "--prerelease",
            "--latest=false",
            "--title",
            f"BITree {tag}",
            "--notes-file",
            str(notes),
        )
    else:
        move_tag(endpoint, tag, sha)
        gh_retry(
            "release",
            "edit",
            tag,
            "--repo",
            repository,
            "--prerelease",
            "--latest=false",
            "--notes-file",
            str(notes),
        )

    write_github_output(should_publish="true")


def dev_upload(repository, version, platform):
    tag = dev_tag_for(version)
    endpoint = f"repos/{repository}"
    assets = sorted(
        (
            asset
            for asset in Path("dist").glob("BITree-*")
            if matches_platform(asset.name, platform)
        ),
        # Upload binaries before update metadata so updaters always find them.
        key=lambda asset: (asset.name.endswith("-update.json"), asset.name),
    )
    if not assets:
        raise SystemExit(f"没有找到 {platform} 平台的构建产物。")

    for asset in assets:
        upload_asset(tag, repository, asset)

    keep = {asset.name for asset in assets}
    release = find_release(endpoint, tag)
    if release is not None:
        for asset in release.get("assets", []):
            name = asset["name"]
            if matches_platform(name, platform) and name not in keep:
                gh_retry(
                    "api",
                    "--method",
                    "DELETE",
                    f"{endpoint}/releases/assets/{asset['id']}",
                    ignore_not_found=True,
                )
        if release.get("draft"):
            gh_retry(
                "release",
                "edit",
                tag,
                "--repo",
                repository,
                "--draft=false",
                "--prerelease",
                "--latest=false",
            )


def dev_finalize(repository, sha, version):
    tag = dev_tag_for(version)
    endpoint = f"repos/{repository}"
    assets = sorted(Path("dist").glob("BITree-*"))
    if not assets:
        return

    checksums = write_checksums(assets)
    upload_asset(tag, repository, checksums)
    move_tag(endpoint, tag, sha)
    gh_retry(
        "release",
        "edit",
        tag,
        "--repo",
        repository,
        "--draft=false",
        "--prerelease",
        "--latest=false",
    )
    cleanup_older_dev_releases(endpoint, repository, tag)


def publish_release(repository, sha, version):
    tag = version
    endpoint = f"repos/{repository}"
    existing = find_release(endpoint, tag)

    assets = sorted(Path("dist").glob("BITree-*"))
    if not assets:
        raise SystemExit("没有成功构建的产物可供发布。")

    checksums = write_checksums(assets)

    if existing is not None and (
        not existing["draft"] or existing["target_commitish"] != sha
    ):
        raise SystemExit(f"{tag} 已发布或存在其他提交的草稿。")

    notes = Path("dist/release-notes.md")
    notes.write_text(release_notes(tag), encoding="utf-8")

    if existing is None:
        command = [
            "release",
            "create",
            tag,
            "--repo",
            repository,
            "--target",
            sha,
            "--draft",
            "--latest=false",
            "--title",
            f"BITree {tag}",
            "--notes-file",
            str(notes),
        ]
        if "-" in tag:
            command.append("--prerelease")
        gh(*command)

    for asset in [*assets, checksums]:
        upload_asset(tag, repository, asset)

    latest = "-" not in tag
    gh(
        "release",
        "edit",
        tag,
        "--repo",
        repository,
        "--draft=false",
        f"--latest={str(latest).lower()}",
        "--notes-file",
        str(notes),
    )

    # A release build can race the dev build triggered by the same push.
    # The dev publisher handles the opposite order by seeing this release.
    dev_tag = f"{tag}-dev"
    if github(f"{endpoint}/releases/tags/{dev_tag}") is not None:
        gh(
            "release",
            "delete",
            dev_tag,
            "--repo",
            repository,
            "--cleanup-tag",
            "--yes",
        )


def main():
    os.chdir(Path(__file__).resolve().parent.parent)
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "action",
        choices=["dev-prepare", "dev-upload", "dev-finalize", "release"],
    )
    parser.add_argument("version")
    parser.add_argument(
        "--platform",
        choices=sorted(PLATFORM_ASSET_PATTERNS),
    )
    args = parser.parse_args()

    repository = os.environ["GITHUB_REPOSITORY"]
    sha = os.environ["GITHUB_SHA"]

    if args.action == "dev-prepare":
        dev_prepare(repository, sha, args.version)
    elif args.action == "dev-upload":
        if not args.platform:
            raise SystemExit("dev-upload 需要指定 --platform。")
        dev_upload(repository, args.version, args.platform)
    elif args.action == "dev-finalize":
        dev_finalize(repository, sha, args.version)
    else:
        publish_release(repository, sha, args.version)


if __name__ == "__main__":
    main()
