from pydantic_settings import BaseSettings, SettingsConfigDict

class Settings(BaseSettings):
    app_name: str = "Smart Court Tracker API"
    environment: str = "development"
    api_v1_prefix: str = "/api/v1"
    secret_key: str = "local-development-only-change-this-secret"
    access_token_expire_minutes: int = 60
    database_url: str = "sqlite:///./smart_court_tracker.db"
    cors_origins: str = "http://localhost:3000,http://localhost:8080"
    redis_url: str = "redis://localhost:6379/0"
    firebase_credentials_path: str | None = None
    firebase_project_id: str | None = None
    google_client_id: str | None = None
    google_client_secret: str | None = None
    google_redirect_uri: str | None = None
    fernet_encryption_key: str | None = None
    timezone: str = "Asia/Kolkata"
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    @property
    def cors_origin_list(self) -> list[str]:
        return [origin.strip() for origin in self.cors_origins.split(",") if origin.strip()]

settings = Settings()
