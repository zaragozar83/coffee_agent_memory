from typing import Any, Dict, List, Optional

from pydantic import BaseModel


class SessionCreateRequest(BaseModel):
    application_id: str
    agent_id: str
    user_id: str


class SessionEndRequest(BaseModel):
    application_id: str
    agent_id: str
    user_id: str
    session_id: str
