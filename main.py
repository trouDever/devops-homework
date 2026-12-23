import os
import time
import logging
import httpx
import psycopg
from fastapi import FastAPI, Response
from prometheus_client import Counter, Histogram, Gauge, generate_latest, CONTENT_TYPE_LATEST
from opentelemetry import trace
from opentelemetry.sdk.trace import TracerProvider
from opentelemetry.sdk.resources import Resource
from opentelemetry.sdk.trace.export import BatchSpanProcessor
from opentelemetry.exporter.otlp.proto.http.trace_exporter import OTLPSpanExporter
from src.services.visits_service import register_visit, get_visits

app = FastAPI(title="Visits")
provider = TracerProvider(resource=Resource.create({"service.name": "visits"}))
if os.getenv("OTEL_EXPORTER_OTLP_ENDPOINT"):
    provider.add_span_processor(BatchSpanProcessor(OTLPSpanExporter()))
trace.set_tracer_provider(provider)
tracer = trace.get_tracer("visits")
requests = Counter("visits_requests", "Requests", ["status"])
duration = Histogram("visits_seconds", "Response time")
active = Gauge("visits_active", "Active requests")
errors = Counter("visits_errors", "Server errors")


async def log_request(line):
    print(line, flush=True)
    if os.getenv("LOKI_URL"):
        try:
            async with httpx.AsyncClient(timeout=2) as client:
                result = await client.post(os.environ["LOKI_URL"], json={"streams": [
                    {"stream": {"app": "visits"}, "values": [[str(time.time_ns()), line]]}]})
                result.raise_for_status()
        except httpx.HTTPError:
            logging.exception("Loki unavailable")


@app.middleware("http")
async def observe(request, call_next):
    if request.url.path in ("/metrics", "/health"):
        return await call_next(request)
    status = 500
    with active.track_inprogress(), duration.time(), tracer.start_as_current_span("HTTP request") as span:
        try:
            response = await call_next(request)
            status = response.status_code
            return response
        finally:
            route = getattr(request.scope.get("route"), "path", "unknown")
            span.update_name(request.method + " " + route)
            span.set_attribute("http.response.status_code", status)
            requests.labels(status).inc()
            if status >= 500:
                errors.inc()
            await log_request(f"route={route} status={status} trace_id={span.get_span_context().trace_id:032x}")


async def visit(key):
    with tracer.start_as_current_span("increment visits"):
        if os.getenv("DATABASE_URL"):
            async with await psycopg.AsyncConnection.connect(os.environ["DATABASE_URL"]) as db:
                await db.execute("CREATE TABLE IF NOT EXISTS visits (name text PRIMARY KEY, n bigint)")
                row = await db.execute("INSERT INTO visits VALUES (%s,1) ON CONFLICT(name) DO UPDATE SET n=visits.n+1 RETURNING n", (key,))
                return (await row.fetchone())[0]
        await register_visit(key)
        return await get_visits(key)


@app.get("/")
async def root():
    return {"message": "Hello World from ci/cd", "visits count": await visit("root")}


@app.get("/hello/{name}")
async def hello(name: str):
    return {"message": f"Hello {name}", "visits count": await visit("hello")}


@app.get("/health")
async def health():
    return {"ok": True}


@app.get("/metrics")
async def metrics():
    return Response(generate_latest(), headers={"Content-Type": CONTENT_TYPE_LATEST})
