# Schlankes Basis-Image mit Python 3.12
FROM python:3.12-slim

WORKDIR /app

# Abhängigkeiten zuerst installieren (nutzt den Build-Cache).
# gunicorn wird immer installiert – auch wenn es in der requirements.txt aus dem Chat fehlt.
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt gunicorn

# Nur den App-Code kopieren
COPY app/ app/

# Ohne Root-Rechte laufen
RUN useradd -m appuser
USER appuser

# Fester Port 8080 – passt zu Ziel-Port in Azure Container Apps
EXPOSE 8080
CMD ["gunicorn", "-b", "0.0.0.0:8080", "--access-logfile", "-", "app.main:app"]
