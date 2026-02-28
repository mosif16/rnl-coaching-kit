# CoachingKit

Core coaching domain for Record and Learn:

- Coaching session models and modes
- Prompt construction for RAG-backed coaching
- Quiz block parsing from model responses
- Service protocol contracts for host app integration

## Local verification

```bash
swift build -c release
swift test -c release
```

## Local release (no GitHub Actions)

```bash
scripts/release_local.sh
```
