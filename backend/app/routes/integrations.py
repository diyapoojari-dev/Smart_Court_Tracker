"""Read-only integration readiness, not a court data connector."""
from fastapi import APIRouter, Depends
from sqlalchemy import text
from sqlalchemy.orm import Session
from app.config import settings
from app.database import get_db
from app.dependencies import require_roles
from app.models.entities import User

router = APIRouter(prefix="/integrations", tags=["Integrations"])

@router.get("/readiness")
def integration_readiness(db: Session = Depends(get_db),
                          user: User = Depends(require_roles("admin"))):
    # Avoid revealing connection strings, tokens or credentials.
    db.execute(text("SELECT 1"))
    return {
        "database": {"connected": True,
                     "engine": "mysql" if settings.database_url.startswith("mysql") else "sqlite"},
        "google_calendar": {"configured": bool(settings.google_client_id and
                                                 settings.google_client_secret and
                                                 settings.google_redirect_uri and
                                                 settings.fernet_encryption_key),
                            "direction": "Smart Court Tracker to Google Calendar"},
        "official_court_source": {"connected": False,
                                  "mode": "not_configured",
                                  "note": "No official court records are accessed. Authorized connector and legal review required."},
    }
