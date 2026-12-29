import logging

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.config import settings
from app.routers import (
    admin,
    doctors,
    hospitals,
    legacy,
    nurses,
    pharmacy,
    providers,
)

logging.basicConfig(level=logging.INFO)

app = FastAPI(title="Meditree API")

cors_options = {
    "allow_methods": ["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
    "allow_headers": ["Authorization", "Content-Type"],
    "allow_credentials": False,
}
if settings.allowed_origins:
    cors_options["allow_origins"] = list(settings.allowed_origins)
else:
    cors_options["allow_origins"] = []
    cors_options["allow_origin_regex"] = settings.allowed_origin_regex

app.add_middleware(CORSMiddleware, **cors_options)

app.include_router(legacy.router)
app.include_router(providers.router)
app.include_router(admin.router)
app.include_router(doctors.router)
app.include_router(hospitals.router)
app.include_router(pharmacy.router)
app.include_router(nurses.router)


@app.get("/health")
def health():
    return {"status": "ok", "demo_mode": settings.demo_mode}
