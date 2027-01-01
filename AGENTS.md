# Project maintenance notes

- Keep the deployment target at macOS 13 (Ventura) and build universal `x86_64` and `arm64` binaries.
- The app and WidgetKit extension share event data through an App Group. Update both entitlements and `Shared/SharedCalendarStore.swift` together if its identifier changes.
- Preserve the app's sandbox and network client entitlements.
- Keep API availability fallbacks for SwiftUI and WidgetKit features introduced after macOS 13.
- Before publishing a release, build both targets and verify the app and extension architectures and deployment target.
- Do not commit signing credentials, provisioning profiles, local Xcode state, build outputs, or app backups.
