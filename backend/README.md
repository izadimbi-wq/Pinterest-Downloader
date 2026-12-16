# AvaRaha backend

This service is the network-side companion for the AvaRaha Android app.

## Endpoints
- `GET /health` — health check.
- `POST /v1/resolve` with JSON `{"url":"https://www.pinterest.com/pin/..." }` — resolves a public Pin through the official Pinterest API.
- `GET /v1/media?url=<encoded-cdn-url>` — streams an approved Pinterest CDN image/video to the app.

## Required Render environment variable
- `PINTEREST_ACCESS_TOKEN`: a valid Pinterest API access token. Set it in the Render service's secret environment settings. Never put it in the Android app, repository, or logs.

The resolver intentionally uses Pinterest API v5. It does not scrape undocumented page internals, access private/login-gated Pins, or bypass access controls. A Pinterest developer app and appropriate API access are required. Media URLs are restricted to Pinterest CDN hosts; the proxy has request rate limits and a 250 MiB response cap.

## Deploy
Create a Node web service with root directory `backend`, build command `npm install`, start command `npm start`, and health check path `/health`.
