# Askari Asset Rebrand Design

**Date:** 2026-05-14  
**Scope:** Visual asset replacement only — no code changes

## Goal

Replace all Open WebUI visual assets with the Askari logo (`newlogo.png`) while keeping backend and frontend code completely unchanged.

## Assets Replaced

| File | Purpose |
|------|---------|
| `backend/open_webui/static/logo.png` | Sidebar / header logo |
| `backend/open_webui/static/splash.png` | Light-mode loading screen |
| `backend/open_webui/static/splash-dark.png` | Dark-mode loading screen |
| `backend/open_webui/static/favicon.png` | Browser tab icon |
| `backend/open_webui/static/favicon-96x96.png` | Browser tab icon (96×96) |
| `backend/open_webui/static/favicon-dark.png` | Dark favicon variant |
| `backend/open_webui/static/apple-touch-icon.png` | iOS home screen icon |
| `backend/open_webui/static/web-app-manifest-192x192.png` | PWA icon (192×192) |
| `backend/open_webui/static/web-app-manifest-512x512.png` | PWA icon (512×512) |

## Assets Left Unchanged

- `favicon.ico` — ICO format, already modified in repo, left as-is
- `favicon.svg` — SVG format, already modified in repo, left as-is
- `site.webmanifest` — already updated to "Askari Copilot" branding

## Source Logo

`newlogo.png` (project root) — copied verbatim to all targets above.

## Out of Scope

- No changes to `.svelte` components
- No changes to i18n translation files
- No changes to backend Python code
- No changes to `src/app.html` or any other source files
