from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from .api.routes import router

app = FastAPI(
    title="MedDetect Voice & NLP Service",
    version="1.0.0",
    description="Microservicio de Transcripción Whisper y Estructuración NLP con Ollama",
    docs_url="/api/v1/docs",
    openapi_url="/api/v1/openapi.json"
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(router, prefix="/api/v1/voice", tags=["Voz & NLP"])

@app.get("/health")
def health():
    return {"status": "online", "service": "MedDetect Voice & NLP Service"}

if __name__ == "__main__":
    import uvicorn
    uvicorn.run("src.main:app", host="0.0.0.0", port=8002, reload=True)
