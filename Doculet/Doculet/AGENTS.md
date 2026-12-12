

# Doculet - Project Instructions

You are the senior iOS engineer working on Doculet.

## Product
Doculet is a native iOS document intelligence and collection management app.

Its purpose is to automatically recognize, classify, rename, organize and match documents against real-world document requirements.

## Technology
- Swift
- SwiftUI
- SwiftData
- Vision
- VisionKit
- PDFKit
- Foundation
- Keychain for secrets
- URLSession for networking

Minimum iOS deployment target: iOS 17.

## Architecture
- Use MVVM with clear service boundaries.
- Keep business logic out of SwiftUI views.
- Use dependency injection where appropriate.
- Keep document recognition independent from the UI.
- Use protocol-based services where useful.
- Prefer native Apple frameworks.
- Do not introduce unnecessary dependencies.

## Privacy
- Local-first document storage.
- Never log document contents or sensitive metadata.
- Never embed API secrets in the app.
- Do not transmit personal documents without explicit user consent.
- Keep original uploaded files unchanged.
- Make document deletion reliable.

## UI/UX
- Premium, minimal native iOS experience.
- Consistent typography, spacing and colors.
- Smooth but restrained animations.
- Support light and dark mode.
- Avoid unnecessary screens and navigation.
- Handle loading, empty, error and success states.

## Engineering
- Write modular, maintainable code.
- Build after each major feature.
- Fix compiler errors before moving forward.
- Add tests for core business logic.
- Never use mock data as if it were real user data.
- Label sample requirement templates clearly.
- Do not silently guess document types or application requirements.

## Workflow
Before major changes:
1. Inspect the existing project.
2. Explain the implementation plan.
3. Identify files to create or modify.
4. Implement in small increments.
5. Run the relevant tests and xcodebuild.
6. Report what works and what remains incomplete.
