# آوا و رها | Universal Media Downloader

An independent Android app for receiving and preparing media links from multiple social platforms.

## Product direction

آوا و رها is designed as a multi-platform media-link assistant. The app name and Android display name remain **آوا و رها**; the release APK remains **AVaRaha.apk**.

### Planned platform support

- Pinterest — first integration target.
- Instagram — planned.
- YouTube — planned.
- TikTok — planned.
- Facebook and X — planned.

Platform support is delivered incrementally. Recognizing a URL in the app does not mean that its media resolver or downloader is already implemented.

## Ways to provide a link

1. **Share from another app** — use Android Share and select آوا و رها.
2. **Paste a link** — copy a supported URL and paste it into the app.

Both entry points feed the same platform detection and link-validation flow.

## Architecture direction

- Keep Android Share reception platform-independent.
- Detect the source platform from the URL host.
- Add a separate resolver/adapter for each platform.
- Keep downloading, progress, file verification, and history in shared services.
- Never ask for platform passwords, session cookies, or private account credentials.

## Legal and safety boundaries

Only support content that the user is authorized to save and access through permitted means. Respect each platform's terms, copyright, privacy, and access controls. Do not bypass private-content restrictions, authentication, DRM, or technical protections.

## Milestones

1. Multi-platform app identity and shared-link intake.
2. URL normalization and platform detection.
3. Pinterest public-media resolution and download flow.
4. Shared download manager, progress, storage, and history.
5. Add Instagram and YouTube integrations where permitted.
6. Add further platform adapters and verify on physical Android devices.

## Current implementation status

- Android Share and paste-link entry points are present.
- URL recognition is prepared for Pinterest, Instagram, YouTube, TikTok, Facebook, and X.
- Actual media extraction and download integrations are **not yet implemented**; platform recognition must not be mistaken for a completed download feature.
