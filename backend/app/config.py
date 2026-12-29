import os
from dataclasses import dataclass


@dataclass(frozen=True)
class Settings:
    demo_mode: bool
    allowed_origins: tuple[str, ...]
    allowed_origin_regex: str | None
    max_upload_bytes: int
    storage_bucket: str
    gemini_api_key: str | None
    gemini_model: str

    @classmethod
    def from_env(cls) -> "Settings":
        raw_origins = os.getenv("ALLOWED_ORIGINS", "").strip()
        origins = tuple(
            origin.strip().rstrip("/")
            for origin in raw_origins.split(",")
            if origin.strip()
        )
        max_upload_mb = int(os.getenv("MAX_UPLOAD_MB", "10"))
        return cls(
            demo_mode=os.getenv("DEMO_MODE") == "1",
            allowed_origins=origins,
            # Local Flutter web development only when ALLOWED_ORIGINS is unset.
            allowed_origin_regex=(
                None
                if origins
                else r"^https?://(localhost|127\.0\.0\.1)(:\d+)?$"
            ),
            max_upload_bytes=max(1, max_upload_mb) * 1024 * 1024,
            storage_bucket=os.getenv(
                "FIREBASE_STORAGE_BUCKET",
                "meditree-7de84.firebasestorage.app",
            ),
            gemini_api_key=os.getenv("GEMINI_API_KEY") or None,
            gemini_model=os.getenv("GEMINI_MODEL", "gemini-3.5-flash-lite"),
        )


settings = Settings.from_env()
