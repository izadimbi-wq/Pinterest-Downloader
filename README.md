# Pinterest Downloader

An independent Android application for handling Pinterest Pin links and downloading supported media.

## Product direction

The app supports two ways to provide a Pin link:

1. **Share from Pinterest** — the user chooses Android Share in Pinterest and selects Pinterest Downloader. Android delivers the shared text/URL to this app.
2. **Paste a link** — the user copies a Pin URL, opens Pinterest Downloader, and pastes it into the link field.

Both entry points lead to the same link validation and media-resolution flow.

## Initial user flow

1. Receive or paste a Pinterest URL.
2. Validate and normalize the URL.
3. Resolve the Pin and identify supported media (image or video).
4. Show a preview and available download choices.
5. Download with clear progress, permission handling, and success/failure feedback.

## Technical direction

- Platform: Android
- App framework: Flutter
- Android integration: receive shared text through `ACTION_SEND` (and evaluate `ACTION_SEND_MULTIPLE` if needed).
- Manual entry: paste support in the app's own input field.
- Keep the app independent from the Aminbookhouse repositories and codebase.

## Important implementation constraints

- Do not require a VPN.
- Do not ask users for Pinterest passwords or session cookies.
- Respect Pinterest access controls, copyright, and applicable terms. Only download content the user is authorized to save.
- Treat short links and redirected Pin URLs carefully; never assume every shared URL is a direct media URL.
- Do not claim a download succeeded until the file has actually been saved and verified.

## Development milestones

1. Establish the Flutter Android project and app identity.
2. Implement share-intent reception and paste input.
3. Add URL validation and Pin-link normalization.
4. Implement media resolution for supported public Pins.
5. Add download progress, storage handling, and history.
6. Test on physical Android devices and prepare a release build.

## Current status

Project scope agreed: both Share-from-Pinterest and copy/paste link entry are required.