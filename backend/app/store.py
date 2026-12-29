from __future__ import annotations

import uuid
from datetime import datetime, timezone
from typing import Any

from .config import settings


def now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


class Store:
    """Small Firestore/in-memory abstraction preserving the legacy data paths."""

    def __init__(self) -> None:
        self.demo = settings.demo_mode
        self._memory: dict[str, dict[str, Any]] = {}
        self._db = None
        if not self.demo:
            import firebase_admin
            from firebase_admin import firestore

            if not firebase_admin._apps:
                firebase_admin.initialize_app()
            self._db = firestore.client()

    def reset_demo(self) -> None:
        if not self.demo:
            raise RuntimeError("reset_demo is only available in DEMO_MODE")
        self._memory.clear()

    @staticmethod
    def _doc_key(path: tuple[str, ...]) -> str:
        return "/".join(part for part in path if part)

    @staticmethod
    def _collection_key(path: tuple[str, ...]) -> str:
        return "/".join(part for part in path if part)

    def get_doc(self, path: tuple[str, ...]) -> dict[str, Any] | None:
        if self.demo:
            doc = self._memory.get(self._doc_key(path))
            return dict(doc) if doc is not None else None
        snap = self._db.document(self._doc_key(path)).get()
        if not snap.exists:
            return None
        data = snap.to_dict() or {}
        data["id"] = snap.id
        return data

    def set_doc(
        self,
        path: tuple[str, ...],
        data: dict[str, Any],
        *,
        merge: bool = False,
    ) -> dict[str, Any]:
        doc_id = path[-1]
        payload = dict(data)
        if merge:
            existing = self.get_doc(path) or {}
            payload = {**existing, **payload}
        payload["id"] = doc_id
        if self.demo:
            self._memory[self._doc_key(path)] = dict(payload)
        else:
            self._db.document(self._doc_key(path)).set(data, merge=merge)
        return payload

    def update_doc(
        self, path: tuple[str, ...], data: dict[str, Any]
    ) -> dict[str, Any]:
        return self.set_doc(path, data, merge=True)

    def delete_doc(self, path: tuple[str, ...]) -> None:
        if self.demo:
            self._memory.pop(self._doc_key(path), None)
        else:
            self._db.document(self._doc_key(path)).delete()

    def list_docs(self, collection_path: tuple[str, ...]) -> list[dict[str, Any]]:
        if self.demo:
            prefix = self._collection_key(collection_path) + "/"
            result: list[dict[str, Any]] = []
            for key, value in self._memory.items():
                if not key.startswith(prefix):
                    continue
                remainder = key[len(prefix) :]
                if "/" in remainder or not remainder:
                    continue
                item = dict(value)
                item["id"] = remainder
                result.append(item)
            return result
        docs = self._db.collection(self._collection_key(collection_path)).stream()
        result = []
        for doc in docs:
            item = doc.to_dict() or {}
            item["id"] = doc.id
            result.append(item)
        return result

    # Legacy helpers used by existing patient endpoints.
    def save(
        self,
        uid: str,
        collection: str,
        data: dict[str, Any],
        doc_id: str | None = None,
    ) -> dict[str, Any]:
        doc_id = doc_id or uuid.uuid4().hex
        payload = {**data, "id": doc_id}
        return self.set_doc(("users", uid, collection, doc_id), payload)

    def all_docs(self, uid: str, collection: str) -> list[dict[str, Any]]:
        return self.list_docs(("users", uid, collection))

    def one(self, uid: str, collection: str, doc_id: str) -> dict[str, Any]:
        for doc in self.all_docs(uid, collection):
            if doc.get("id") == doc_id:
                return doc
        raise KeyError(doc_id)

    def ensure_user_doc(
        self,
        uid: str,
        email: str | None = None,
        *,
        demo_role: str | None = None,
    ) -> dict[str, Any]:
        path = ("users", uid)
        existing = self.get_doc(path)
        timestamp = now_iso()
        if existing is not None:
            if self.demo and demo_role:
                try:
                    from .roles import Role

                    role = Role(demo_role).value
                except ValueError:
                    role = "patient"
                if existing.get("role") != role:
                    existing = self.update_doc(
                        path, {"role": role, "updatedAt": timestamp}
                    )
            return existing
        role = "patient"
        if self.demo and demo_role:
            try:
                from .roles import Role

                role = Role(demo_role).value
            except ValueError:
                role = "patient"
        doc = {
            "uid": uid,
            "email": email or "",
            "role": role,
            "providerType": None,
            "providerStatus": "none",
            "disabled": False,
            "createdAt": timestamp,
            "updatedAt": timestamp,
        }
        return self.set_doc(path, doc)


store = Store()
