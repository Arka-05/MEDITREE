from __future__ import annotations

from .config import settings


class StorageError(Exception):
    pass


class StorageService:
    """Private Firebase Storage wrapper with an in-memory DEMO_MODE backend."""

    def __init__(self) -> None:
        self.demo = settings.demo_mode
        self._objects: dict[str, tuple[bytes, str]] = {}
        self._bucket = None

    def reset_demo(self) -> None:
        if not self.demo:
            raise RuntimeError("reset_demo is only available in DEMO_MODE")
        self._objects.clear()

    def _get_bucket(self):
        if self._bucket is None:
            from firebase_admin import storage as fb_storage

            self._bucket = fb_storage.bucket(settings.storage_bucket)
        return self._bucket

    def upload_bytes(
        self, path: str, data: bytes, content_type: str
    ) -> str:
        if self.demo:
            self._objects[path] = (data, content_type)
            return path
        try:
            blob = self._get_bucket().blob(path)
            blob.upload_from_string(data, content_type=content_type)
            return path
        except Exception as exc:
            raise StorageError("Unable to store the uploaded file.") from exc

    def read_bytes(self, path: str) -> tuple[bytes, str]:
        if self.demo:
            item = self._objects.get(path)
            if item is None:
                raise StorageError("File not found.")
            return item
        try:
            blob = self._get_bucket().blob(path)
            data = blob.download_as_bytes()
            return data, blob.content_type or "application/octet-stream"
        except Exception as exc:
            raise StorageError("Unable to read the file.") from exc

    def delete(self, path: str) -> None:
        if self.demo:
            self._objects.pop(path, None)
            return
        try:
            self._get_bucket().blob(path).delete()
        except Exception:
            pass


storage_service = StorageService()
