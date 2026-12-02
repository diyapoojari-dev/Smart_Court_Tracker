from contextlib import asynccontextmanager
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from app.config import settings
from app.database import Base, engine
from app.models import entities  # noqa: F401
from app.routes import auth, cases, clients, hearings, notifications, health, calendar, reference_data, integrations

@asynccontextmanager
async def lifespan(app: FastAPI):
    # Development convenience only; production should use reviewed Alembic migrations.
    if settings.environment == "development":
        Base.metadata.create_all(bind=engine)
    yield

app = FastAPI(
    title=settings.app_name,
    version="0.4.0",
    description="FastAPI backend for Smart Court Tracker. Demo data is synthetic, not official court data.",
    lifespan=lifespan,
)
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origin_list,
    # Flutter web chooses a random localhost port in debug mode.
    allow_origin_regex=r"^http://(localhost|127\.0\.0\.1):\d+$" if settings.environment == "development" else None,
    allow_credentials=True,
    allow_methods=["GET", "POST", "PATCH", "PUT", "DELETE", "OPTIONS"],
    allow_headers=["Authorization", "Content-Type"],
)
app.include_router(health.router)
for router in (auth.router, clients.router, cases.router, hearings.router, notifications.router, calendar.router, reference_data.router, integrations.router):
    app.include_router(router, prefix=settings.api_v1_prefix)
