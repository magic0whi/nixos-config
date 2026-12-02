#!/usr/bin/env python3
"""Clean up aria2 downloads from the on-download-* event hooks."""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

import aria2p


def log(message: str) -> None:
    print(f"aria2-cleanup: {message}", file=sys.stderr, flush=True)


def make_api(port: int, secret_file: Path) -> aria2p.API:
    try:
        secret = secret_file.read_text().strip()
    except OSError as error:
        log(f"cannot read RPC secret from {secret_file}: {error}")
        secret = ""
    return aria2p.API(aria2p.Client(host="http://127.0.0.1", port=port, secret=secret))


def unlink(path: Path) -> None:
    try:
        path.unlink(missing_ok=True)
    except OSError as error:
        log(f"cannot remove {path}: {error}")


def prune_empty_dirs(download: aria2p.Download) -> None:
    """Remove empty directories left behind inside this download's roots."""
    stop = download.dir
    try:
        roots = download.root_files_paths
    except Exception as error:  # noqa: BLE001
        log(f"cannot list files for {download.gid}: {error}")
        return

    for root in roots:
        if not root.exists() or not root.is_dir() or root.is_symlink():
            continue
        for path in sorted(root.rglob("*"), key=lambda item: len(item.parts), reverse=True):
            if path.is_dir() and not path.is_symlink():
                try:
                    path.rmdir()
                except OSError:
                    pass
        path = root
        while path != stop and path.is_dir() and not path.is_symlink():
            try:
                path.rmdir()
            except OSError:
                break
            path = path.parent


def remove_files(api: aria2p.API, download: aria2p.Download) -> None:
    try:
        api.remove_files([download], force=True)
    except Exception as error:  # noqa: BLE001
        log(f"cannot remove files for {download.gid}: {error}")


def purge(download: aria2p.Download) -> None:
    try:
        download.purge()
    except Exception as error:  # noqa: BLE001
        log(f"cannot purge {download.gid}: {error}")


def cleanup(api: aria2p.API, gid: str, action: str) -> None:
    try:
        download = api.get_download(gid)
    except Exception as error:  # noqa: BLE001
        log(f"cannot get download {gid}: {error}")
        return

    if download.is_metadata:
        # Keep failed metadata jobs visible in the result list.
        if action != "error":
            purge(download)
        return

    if action == "error":
        remove_files(api, download)
    elif action == "stop":
        # aria2 also reports completed downloads as stopped. Only clean up
        # removals; the complete hook handles successful downloads.
        if not download.is_removed:
            return
        # A control file means the task was still incomplete when removed.
        # Without it the user is only clearing a completed entry from the list,
        # so keep the downloaded files.
        if download.control_file_path.exists():
            remove_files(api, download)
    elif action == "complete":
        if not download.is_complete:
            return
    else:
        log(f"unknown action: {action}")
        return

    unlink(download.control_file_path)
    if download.info_hash:
        unlink(download.dir / f"{download.info_hash}.torrent")
    prune_empty_dirs(download)
    # Leave failed jobs in the result list so they can be inspected later.
    if action != "error":
        purge(download)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--rpc-port", type=int, required=True)
    parser.add_argument("--secret-file", type=Path, required=True)
    parser.add_argument("action", choices=("complete", "error", "stop"))
    parser.add_argument("gid")
    parser.add_argument("num_files", nargs="?")
    parser.add_argument("file_path", nargs="?")
    args = parser.parse_args()
    cleanup(make_api(args.rpc_port, args.secret_file), args.gid, args.action)
    return 0


if __name__ == "__main__":
    sys.exit(main())
