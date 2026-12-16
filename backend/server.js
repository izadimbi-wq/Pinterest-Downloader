import express from "express";
import rateLimit from "express-rate-limit";

const app = express();
app.disable("x-powered-by");
app.use(express.json({ limit: "16kb" }));
app.use(rateLimit({ windowMs: 60_000, limit: 30, standardHeaders: true, legacyHeaders: false }));

const PORT = Number(process.env.PORT || 10000);
const PINTEREST_API_BASE = "https://api.pinterest.com/v5";
const ALLOWED_MEDIA_HOSTS = new Set([
  "i.pinimg.com",
  "v.pinimg.com",
  "video.pinimg.com",
  "pinimg.com",
]);

function isPinterestHost(host) {
  return host === "pinterest.com" || host.endsWith(".pinterest.com") || host === "pin.it";
}

function extractPinId(url) {
  const match = url.pathname.match(/\/pin\/(\d+)/i);
  return match?.[1] || null;
}

async function normalizePinUrl(raw) {
  let parsed;
  try { parsed = new URL(raw); } catch { throw new Error("لینک معتبر نیست."); }
  if (parsed.protocol !== "https:" || !isPinterestHost(parsed.hostname.toLowerCase())) {
    throw new Error("فقط لینک عمومی HTTPS از Pinterest پشتیبانی می‌شود.");
  }
  if (parsed.hostname.toLowerCase() === "pin.it") {
    const response = await fetch(parsed, { method: "HEAD", redirect: "follow", signal: AbortSignal.timeout(15000) });
    parsed = new URL(response.url);
    if (!isPinterestHost(parsed.hostname.toLowerCase())) throw new Error("لینک کوتاه به مقصد مجاز Pinterest نرسید.");
  }
  return parsed;
}

function collectMediaUrls(value, output = [], depth = 0) {
  if (depth > 12 || value == null) return output;
  if (typeof value === "string") {
    if (/^https:\/\//i.test(value)) {
      try {
        const u = new URL(value);
        if ([...ALLOWED_MEDIA_HOSTS].some(h => u.hostname === h || u.hostname.endsWith("." + h))) output.push(value);
      } catch {}
    }
    return output;
  }
  if (Array.isArray(value)) {
    for (const item of value) collectMediaUrls(item, output, depth + 1);
  } else if (typeof value === "object") {
    for (const item of Object.values(value)) collectMediaUrls(item, output, depth + 1);
  }
  return output;
}

app.get("/health", (_req, res) => res.json({ ok: true, service: "avaraha-backend", version: "1.0.0" }));

app.post("/v1/resolve", async (req, res) => {
  try {
    if (!process.env.PINTEREST_ACCESS_TOKEN) {
      return res.status(503).json({ error: "SERVER_NOT_CONFIGURED", message: "توکن رسمی Pinterest هنوز در تنظیمات محرمانه سرور ثبت نشده است." });
    }
    const raw = req.body?.url;
    if (typeof raw !== "string" || raw.length > 2048) return res.status(400).json({ error: "INVALID_URL" });
    const pinUrl = await normalizePinUrl(raw);
    const pinId = extractPinId(pinUrl);
    if (!pinId) return res.status(422).json({ error: "PIN_ID_NOT_FOUND", message: "شناسه پین از لینک استخراج نشد." });

    const response = await fetch(`${PINTEREST_API_BASE}/pins/${encodeURIComponent(pinId)}`, {
      headers: { Authorization: `Bearer ${process.env.PINTEREST_ACCESS_TOKEN}`, Accept: "application/json" },
      signal: AbortSignal.timeout(20000),
    });
    if (!response.ok) {
      const status = response.status === 401 || response.status === 403 ? 502 : response.status;
      return res.status(status).json({ error: "PINTEREST_API_ERROR", upstreamStatus: response.status });
    }
    const pin = await response.json();
    const mediaUrls = [...new Set(collectMediaUrls(pin))];
    if (!mediaUrls.length) return res.status(404).json({ error: "NO_PUBLIC_MEDIA", message: "رسانه قابل دریافت از پاسخ رسمی API پیدا نشد." });
    res.json({ pinId, title: typeof pin.title === "string" ? pin.title : "", media: mediaUrls.map(url => ({ url, kind: /\.(mp4|m3u8)(\?|$)/i.test(url) ? "video" : "image" })) });
  } catch (error) {
    res.status(400).json({ error: "RESOLVE_FAILED", message: error.message || "خطای نامشخص" });
  }
});

app.get("/v1/media", async (req, res) => {
  try {
    const raw = req.query.url;
    if (typeof raw !== "string" || raw.length > 4096) return res.status(400).json({ error: "INVALID_URL" });
    const mediaUrl = new URL(raw);
    const allowed = [...ALLOWED_MEDIA_HOSTS].some(h => mediaUrl.hostname === h || mediaUrl.hostname.endsWith("." + h));
    if (mediaUrl.protocol !== "https:" || !allowed) return res.status(403).json({ error: "MEDIA_HOST_NOT_ALLOWED" });

    const upstream = await fetch(mediaUrl, { headers: { "User-Agent": "AvaRaha/1.0", "Accept": "*/*" }, signal: AbortSignal.timeout(120000) });
    if (!upstream.ok || !upstream.body) return res.status(upstream.status || 502).json({ error: "MEDIA_FETCH_FAILED" });
    const contentType = upstream.headers.get("content-type") || "application/octet-stream";
    if (!/^(image\/|video\/)/i.test(contentType)) return res.status(415).json({ error: "UNSUPPORTED_MEDIA_TYPE" });
    const length = Number(upstream.headers.get("content-length") || 0);
    const maxBytes = 250 * 1024 * 1024;
    if (length > maxBytes) return res.status(413).json({ error: "MEDIA_TOO_LARGE" });
    res.setHeader("Content-Type", contentType);
    res.setHeader("Cache-Control", "no-store");
    res.setHeader("Content-Disposition", "attachment");
    if (length) res.setHeader("Content-Length", String(length));
    let sent = 0;
    const reader = upstream.body.getReader();
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      sent += value.byteLength;
      if (sent > maxBytes) { await reader.cancel(); if (!res.headersSent) res.status(413); return res.end(); }
      if (!res.write(Buffer.from(value))) await new Promise(resolve => res.once("drain", resolve));
    }
    res.end();
  } catch (error) {
    if (!res.headersSent) res.status(502).json({ error: "MEDIA_PROXY_FAILED", message: error.message });
    else res.end();
  }
});

app.listen(PORT, "0.0.0.0", () => console.log(`AvaRaha backend listening on ${PORT}`));
