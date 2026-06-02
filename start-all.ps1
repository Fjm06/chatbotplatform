# ── CONFIG ────────────────────────────────────────────────────────────────────
# If you run qdrant.exe locally instead of Docker, set the path here.
# Leave blank ("") if you use Docker Compose for Qdrant (default for interns).
$qdrantExe = "D:\Program Files\qdrant.exe"
# ──────────────────────────────────────────────────────────────────────────────

$projectRoot = $PSScriptRoot

# 1. Ollama (local, for bge-m3 embeddings)
$ollamaCmd = Get-Command ollama -ErrorAction SilentlyContinue
if ($ollamaCmd) {
    $ollamaExe = $ollamaCmd.Source
} else {
    $ollamaExe = "$env:LOCALAPPDATA\Programs\Ollama\ollama.exe"
}
if (Test-Path $ollamaExe) {
    Start-Process -FilePath $ollamaExe -ArgumentList "serve" -WindowStyle Hidden
    Write-Host "Ollama starting..."
} else {
    Write-Warning "Ollama not found. Install from https://ollama.com then run: ollama pull bge-m3"
}

# 2. Qdrant (skip if using Docker Compose — interns use Docker)
if ($qdrantExe -and (Test-Path $qdrantExe)) {
    Start-Process -FilePath $qdrantExe -WorkingDirectory "$projectRoot\backend" -WindowStyle Hidden
    Write-Host "Qdrant starting from $qdrantExe..."
} else {
    Write-Host "Qdrant: using Docker Compose. Make sure you ran: docker compose up -d"
}

# 3. Backend
$pythonExe = "$projectRoot\backend\.venv\Scripts\python.exe"
if (-not (Test-Path $pythonExe)) {
    Write-Error "Python venv missing at backend\.venv — run setup first (see ONBOARDING.md)."
    exit 1
}
Start-Process -FilePath $pythonExe `
    -ArgumentList "start.py" `
    -WorkingDirectory "$projectRoot\backend" `
    -RedirectStandardOutput "$projectRoot\backend\backend-out.log" `
    -RedirectStandardError  "$projectRoot\backend\backend-err.log" `
    -WindowStyle Hidden
Write-Host "Backend starting..."

# 4. Frontend
Start-Process -FilePath "powershell.exe" `
    -ArgumentList "-Command", "Set-Location '$projectRoot'; npm run dev -- --port 5174 *> frontend.log" `
    -WindowStyle Hidden
Write-Host "Frontend starting..."

Write-Host ""
Write-Host "All services starting. Open http://localhost:5174 in ~30 seconds."
Write-Host "Logs: backend\backend-err.log  |  frontend.log"
