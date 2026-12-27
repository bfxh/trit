"""sandbox_run 的宿主指纹与包含判定：清单哈希、内容摘要、volatile 过滤和路径边界。"""

from __future__ import annotations

import hashlib
import os
import subprocess
import time


MAX_HOST_FILES = 200000
# Only build-cache dirs are skipped from the host manifest. `.git`, `.agent`
# and `.qoder` are security-sensitive state: a sandboxed command that edits
# hooks/config/ledger/terms there must not be reported as "host clean".
MANIFEST_SKIP_DIRS = {"node_modules", "target"}
# Git refreshes `.git/index` stat data during a read-only `git status`; hash
# the content instead of mtime. `index.lock` is transient under concurrent
# git operations, so it is not in the manifest; `run_sandbox` checks whether
# a lock was left behind after the command, which is the meaningful mutation.
MANIFEST_VOLATILE = {".git/index.lock"}
MANIFEST_HASH_MAX_BYTES = 1024 * 1024
MANIFEST_HASH_TOTAL_BYTES = 64 * 1024 * 1024


def sha256_bytes(data):
    return hashlib.sha256(data).hexdigest()


def is_inside(path, root):
    a = os.path.normcase(os.path.abspath(path))
    b = os.path.normcase(os.path.abspath(root))
    return a == b or a.startswith(b + os.sep)


def _is_linkish(path):
    """True for symlinks, Windows junctions and any path whose realpath differs
    from its lexical path. `os.path.islink` returns False for junctions, so a
    junction inside the root to `.agent` used to pass the copy check."""
    if os.path.islink(path):
        return True
    try:
        st = os.lstat(path)
    except OSError:
        return False
    if getattr(st, "st_file_attributes", 0) & 0x400:
        return True
    return (os.path.normcase(os.path.realpath(path))
            != os.path.normcase(os.path.abspath(path)))


def _content_digest(path):
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def _hashable_size(size):
    return 0 <= size <= MANIFEST_HASH_MAX_BYTES


def _index_lock_present(root):
    return os.path.exists(os.path.join(root, ".git", "index.lock"))


def _index_lock_settled(root, delay=0.35):
    """A concurrent `git status` can leave a transient index.lock. Only a lock
    that persists after a short settle window is evidence that the sandboxed
    command itself left one behind."""
    if not _index_lock_present(root):
        return False
    time.sleep(delay)
    return _index_lock_present(root)


def _index_semantic_digest(root):
    """Hash the staged entries, not the raw index bytes. Git rewrites stat data
    in `.git/index` during read-only status calls; the staged tree is the part
    that matters for concurrent sandbox fingerprints."""
    index = os.path.join(root, ".git", "index")
    if not os.path.exists(index):
        return "absent", ""
    try:
        proc = subprocess.run(["git", "-C", root, "ls-files", "--stage", "-z"],
                              capture_output=True)
    except OSError as exc:
        return None, f"git index read failed: {exc}"
    if proc.returncode != 0:
        # Fixtures and genuinely corrupt indexes cannot be listed; fall back to
        # raw content so a rewrite is still visible instead of claiming the
        # whole host is unprovable. A valid repo always takes the semantic path.
        try:
            return "raw:" + _content_digest(index), ""
        except OSError as exc:
            return None, f"git index read failed: {exc}"
    return "sha256:" + sha256_bytes(proc.stdout), ""


def _manifest_hash(root):
    """Hash every host file we are prepared to see, including files ignored by
    git. Git status alone misses writes to ignored paths; that is exactly the
    hole where a command can plant a secret without `host-mutated` noticing.
    Small files (<=1 MiB) are content-hashed, and larger host files are
    content-hashed too while the total deep-hash budget lasts; a file that
    would exceed the budget makes the host unprovable instead of silently
    falling back to metadata."""
    try:
        h = hashlib.sha256()
        count = 0
        content_total = 0
        # A new top-level build-cache directory changes the root's mtime even
        # though its files are skipped from the walk.
        try:
            root_st = os.stat(root)
            h.update(b"ROOT\0" + str(root_st.st_mtime_ns).encode() + b"\n")
        except OSError as exc:
            return None, f"root stat failed: {exc}"
        for dirpath, dirnames, filenames in os.walk(root):
            # Build caches are not walked (too many files), but their directory
            # metadata is still fingerprinted. A new file or subdirectory
            # changes the parent directory mtime, so a write into target/ or
            # node_modules/ cannot be reported as "host clean".
            skipped = sorted(d for d in dirnames if d in MANIFEST_SKIP_DIRS)
            for name in skipped:
                full = os.path.join(dirpath, name)
                rel = os.path.relpath(full, root).replace("\\", "/")
                try:
                    st = os.stat(full, follow_symlinks=False)
                except OSError as exc:
                    return None, f"skipped-dir stat failed: {exc}"
                h.update(b"DIR\0" + rel.encode("utf-8", "replace") + b"\0")
                if name == ".git":
                    # Read-only git operations rewrite this directory's mtime
                    # when they create/remove index.lock.  The lock file is
                    # volatile and the staged index is hashed semantically
                    # below; hashing the .git directory mtime would make a
                    # concurrent `git status` look like a host write.
                    h.update(b"volatile-dir-mtime\n")
                else:
                    h.update(str(st.st_size).encode() + b":" + str(st.st_mtime_ns).encode() + b"\n")
                # Directory mtime catches creates/deletes, not overwrites of an
                # existing cache file. Include name/size/mtime for files below
                # the skipped root, still without hashing their contents.
                for subdir, subdirs, subfiles in os.walk(full, followlinks=False):
                    subdirs.sort()
                    subrel = os.path.relpath(subdir, root).replace("\\", "/")
                    for subname in sorted(subdirs):
                        subfull = os.path.join(subdir, subname)
                        try:
                            sst = os.stat(subfull, follow_symlinks=False)
                        except OSError as exc:
                            return None, f"skipped subtree stat failed: {exc}"
                        count += 1
                        if count > MAX_HOST_FILES:
                            return None, f"host has more than {MAX_HOST_FILES} files; state unprovable"
                        h.update(b"SUBDIR\0" + subrel.encode("utf-8", "replace") + b"/"
                                 + subname.encode("utf-8", "replace") + b"\0")
                        h.update(str(sst.st_size).encode() + b":" + str(sst.st_mtime_ns).encode() + b"\n")
                    for subname in sorted(subfiles):
                        subfull = os.path.join(subdir, subname)
                        srel = os.path.relpath(subfull, root).replace("\\", "/")
                        if srel in MANIFEST_VOLATILE:
                            continue
                        try:
                            sst = os.stat(subfull, follow_symlinks=False)
                        except OSError as exc:
                            return None, f"skipped file stat failed: {exc}"
                        count += 1
                        if count > MAX_HOST_FILES:
                            return None, f"host has more than {MAX_HOST_FILES} files; state unprovable"
                        h.update(b"FILE\0" + srel.encode("utf-8", "replace") + b"\0")
                        h.update(str(sst.st_size).encode() + b":" + str(sst.st_mtime_ns).encode() + b"\n")
                        # A cache overwrite can keep size and restore mtime. For
                        # small cache files the content digest closes that gap;
                        # large files keep the metadata boundary (documented).
                        if _hashable_size(sst.st_size):
                            try:
                                h.update(b"CONTENT\0" + _content_digest(subfull).encode() + b"\n")
                            except OSError as exc:
                                return None, f"skipped file read failed: {exc}"
            dirnames[:] = sorted(d for d in dirnames if d not in MANIFEST_SKIP_DIRS)
            for name in sorted(filenames):
                full = os.path.join(dirpath, name)
                rel = os.path.relpath(full, root).replace("\\", "/")
                if rel in MANIFEST_VOLATILE:
                    continue
                try:
                    st = os.stat(full, follow_symlinks=False)
                except OSError as exc:
                    return None, f"stat failed: {exc}"
                count += 1
                if count > MAX_HOST_FILES:
                    return None, f"host has more than {MAX_HOST_FILES} files; state unprovable"
                h.update(rel.encode("utf-8", "replace") + b"\0")
                if rel == ".git/index":
                    # Stat data is rewritten by concurrent read-only git calls;
                    # hash the staged entries instead of the raw bytes.
                    digest, why_index = _index_semantic_digest(root)
                    if digest is None:
                        return None, why_index
                    h.update(digest.encode("utf-8"))
                else:
                    h.update(str(st.st_size).encode() + b":" + str(st.st_mtime_ns).encode() + b"\n")
                    # Metadata alone can be restored by a command (`os.utime`
                    # plus same-size write). Hash small files by content so a
                    # same-size overwrite is not invisible. Large files are
                    # also content-hashed while the total budget lasts; if the
                    # budget would be exceeded we refuse to certify the host.
                    if st.st_size <= MANIFEST_HASH_MAX_BYTES:
                        should_hash = True
                    elif content_total + st.st_size <= MANIFEST_HASH_TOTAL_BYTES:
                        should_hash = True
                    else:
                        return None, (f"large file exceeds deep-hash budget: {rel} "
                                      f"({st.st_size} bytes)")
                    if should_hash:
                        content_total += st.st_size
                        try:
                            h.update(b"CONTENT\0" + _content_digest(full).encode() + b"\n")
                        except OSError as exc:
                            return None, f"file read failed: {exc}"
        return h.hexdigest(), "manifest"
    except OSError as exc:
        return None, f"manifest failed: {exc}"


def fingerprint(root):
    """(hash, kind) or (None, reason). Git state catches tracked/untracked changes;
    the all-file manifest catches writes to git-ignored paths too. Host files
    are content-hashed up to a 64 MiB deep-hash budget; exceeding it makes the
    host unprovable (fail-closed), and build-cache subtrees remain metadata-only
    (a documented residual because walking node_modules would be unbounded)."""
    git_value = None
    try:
        import handoff
        for attempt in range(3):
            value, why = handoff.state(root)
            if value:
                git_value = value
                break
            # A concurrent sandbox can hold .git/index.lock for a few
            # milliseconds; retry before degrading the fingerprint kind.
            if "status failed" in (why or "") and attempt < 2:
                time.sleep(0.05)
            else:
                break
    except Exception:
        git_value = None
    manifest, why = _manifest_hash(root)
    if manifest is None:
        return None, why
    if git_value:
        payload = f"{git_value}\0{manifest}".encode("utf-8")
        return sha256_bytes(payload), "git+manifest"
    return manifest, "manifest"
