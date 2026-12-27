"""Optional Google Gemini adapter for the business assistant."""

import os
import logging
import re
from dataclasses import dataclass
from typing import Callable

from sqlalchemy.orm import Session

from app.services.business_tools import create_business_tools

DEFAULT_GEMINI_MODEL = "gemini-3.5-flash-lite"
logger = logging.getLogger(__name__)


@dataclass(frozen=True)
class GeneratedBusinessAnswer:
    answer: str
    tool_evidence: str


def _safe_error_message(error: Exception, api_key: str) -> str:
    message = str(error)
    if api_key:
        message = message.replace(api_key, "[REDACTED]")
    message = re.sub(
        r"(?i)((?:api[_-]?key|authorization|access[_-]?token)[\"']?\s*[:=]\s*[\"']?)(?:Bearer\s+)?[^\s,;}\"']+",
        r"\1[REDACTED]",
        message,
    )
    message = re.sub(
        r"(?i)(password|passwd|pwd)(\s*[:=]\s*)[^\s,;}]+",
        r"\1\2[REDACTED]",
        message,
    )
    message = re.sub(
        r"(?i)([a-z][a-z0-9+.-]*://[^:/@\s]+:)[^@\s]+@",
        r"\1[REDACTED]@",
        message,
    )
    return message[:1000]


def generate_business_answer(
    question: str,
    db: Session,
    *,
    api_key: str | None = None,
    model: str | None = None,
    client_factory: Callable | None = None,
    return_evidence: bool = False,
) -> str | GeneratedBusinessAnswer | None:
    """Ask Gemini to interpret a supported question and call fixed DB tools.

    Returns None when Gemini is not configured or any provider/SDK failure
    occurs, allowing the route to use its existing deterministic response.
    """
    key = api_key if api_key is not None else os.getenv("GEMINI_API_KEY", "").strip()
    if not key:
        logger.warning("Gemini fallback stage=configuration reason=missing_api_key")
        return None

    selected_model = model or os.getenv("GEMINI_MODEL", DEFAULT_GEMINI_MODEL)
    stage = "sdk_import"
    try:
        if client_factory is None:
            from google import genai

            client_factory = genai.Client
        from google.genai import types

        stage = "client_initialization"
        client = client_factory(
            api_key=key,
            http_options=types.HttpOptions(timeout=60_000),
        )
        called_tools: list[str] = []
        tool_results: list[str] = []
        request_tools = []

        def track_tool(tool):
            def tracked_tool() -> str:
                called_tools.append(tool.__name__)
                try:
                    result = tool()
                except Exception as exc:
                    logger.error(
                        "Gemini fallback stage=business_tool name=%s exception_type=%s error=%s",
                        tool.__name__,
                        type(exc).__name__,
                        _safe_error_message(exc, key),
                    )
                    raise
                logger.info(
                    "Gemini business tool completed name=%s result_chars=%s",
                    tool.__name__,
                    len(result),
                )
                tool_results.append(f"{tool.__name__}: {result}")
                return result

            tracked_tool.__name__ = tool.__name__
            tracked_tool.__doc__ = tool.__doc__
            return tracked_tool

        request_tools.extend(track_tool(tool) for tool in create_business_tools(db))
        config = types.GenerateContentConfig(
            system_instruction=(
                "You are RetailFlow's business assistant. First call the relevant "
                "read-only business tool or tools. Answer only with facts returned "
                "by those tools. Do not estimate, infer, or invent sales, expenses, "
                "profit, product rankings, stock counts, or dates. If the tools do "
                "not provide the requested information, say the data is unavailable. "
                "For a general business-performance summary, use the business "
                "performance tool and include its recorded sales, financial, "
                "best-seller, and current inventory metrics when relevant. For a "
                "request about recent expenses, use the recent expenses tool rather "
                "than the aggregate expenses tool. "
                "Keep the response concise and clear. Never request or execute SQL."
            ),
            tools=request_tools,
            automatic_function_calling=types.AutomaticFunctionCallingConfig(
                maximum_remote_calls=4
            ),
            http_options=types.HttpOptions(timeout=60_000),
        )
        logger.info(
            "Gemini request starting model=%s tool_count=%s timeout_ms=%s",
            selected_model,
            len(request_tools),
            60_000,
        )
        stage = "chat_initialization"
        chat = client.chats.create(model=selected_model, config=config)
        stage = "model_request_and_tool_execution"
        response = chat.send_message(question)
        answer = getattr(response, "text", None)
        logger.info(
            "Gemini request completed model=%s tool_count=%s called_tool_names=%s answer_chars=%s",
            selected_model,
            len(request_tools),
            ",".join(called_tools) or "none",
            len(answer) if isinstance(answer, str) else 0,
        )
        if not called_tools:
            logger.warning(
                "Gemini fallback stage=response_validation reason=no_business_tool_called model=%s",
                selected_model,
            )
            return None
        if not isinstance(answer, str) or not answer.strip():
            logger.warning(
                "Gemini fallback stage=response_validation reason=empty_model_response model=%s",
                selected_model,
            )
            return None
        answer = answer.strip()
        if return_evidence:
            return GeneratedBusinessAnswer(
                answer=answer,
                tool_evidence="\n".join(tool_results),
            )
        return answer
    except Exception as exc:
        logger.error(
            "Gemini fallback stage=%s model=%s exception_type=%s error=%s",
            stage,
            selected_model,
            type(exc).__name__,
            _safe_error_message(exc, key),
        )
        return None
