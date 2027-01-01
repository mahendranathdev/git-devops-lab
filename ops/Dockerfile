FROM python:3.12-slim
WORKDIR /app
COPY fastapi-requirements.txt .
RUN pip install --no-cache-dir -r fastapi-requirements.txt && useradd -m api && mkdir /home/api/.fastapi-study && chown api /home/api/.fastapi-study
COPY issue_api.py .
USER api
CMD ["python","-m","uvicorn","issue_api:app","--host","0.0.0.0","--port","8000"]
