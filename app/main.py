from fastapi import FastAPI

app = FastAPI(title="Predictive Maintenance API")


@app.get("/health")
def health():
    return {"status": "healthy"}
