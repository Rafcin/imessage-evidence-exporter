# iMessage Evidence Exporter

A small macOS SwiftUI app that reads the local Messages database in read-only mode, lets you select a group chat, and exports the full transcript.

The export folder contains:

- `Transcript.html` for printable review
- `Transcript.csv` for spreadsheet review
- `Manifest.json` with export metadata and SHA-256 hashes
- `Attachments/` with any local attachments the app can still read

## Full Disk Access

macOS protects `~/Library/Messages/chat.db`. The app must be added to Full Disk Access before it can list chats.

Run the app once, click `Full Disk Access`, add `dist/iMessage Evidence Exporter.app`, then quit and reopen the app.

## Contacts Names

The app asks for Contacts access so phone numbers and email handles can be shown with local contact names. Chats load first, then contact names are matched in the background. If Contacts access is denied, exports still work and fall back to the raw Messages handles.

## Build And Run

```bash
./script/build_and_run.sh
```

The Codex Run action is wired to the same script.

The build script creates a universal app binary with Apple Silicon and Intel slices (`arm64` and `x86_64`). The app currently targets macOS 14 or newer.

## Evidence Notes

The app exports from a temporary read-only snapshot of the Messages database and does not modify Messages data. Legal admissibility, authentication, redaction, and chain-of-custody requirements should be reviewed with counsel.
