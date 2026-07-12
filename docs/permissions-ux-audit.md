# MashDeck Permissions UX Audit (Accessibility + Input Monitoring)

## Goal
Make permission onboarding and recovery resilient against macOS TCC inconsistencies, app re-installs, and binary identity changes.

## Benchmarks (Open-Source Apps)

### Karabiner-Elements
- Uses multiple background components; explicitly tells users to verify Login Items and System Extensions.
- Provides a dedicated “required macOS settings” checklist with screenshots.
- Input Monitoring is treated as mandatory; UI points users directly to System Settings.

### Rectangle
- Includes a concrete “reset Accessibility permissions” recipe (tccutil + UI steps) and emphasizes the order: disable, remove, restart, re-grant.
- Troubleshooting checklist is explicit and actionable.

### Hammerspoon
- Provides an API to check Accessibility state and optionally prompt the user to open System Settings.
- Documents that accessibility checks can be inconsistent and that macOS can desync permissions.

### yabai
- Documentation/issue threads emphasize that Accessibility permission issues can persist even after re-approve.
- Common resolution pattern includes restarting app and re-granting permissions.

## Observations
- macOS permission state can become stale (TCC desync). Apps that acknowledge this provide clearer recovery steps.
- Successful flows guide users through a precise, ordered reset (disable → remove → restart → re-open).
- Effective apps surface permission state clearly and re-check on app activation / resume.
- Apps that rely on background services explicitly mention Login Items / extensions.

## Proposed UX Changes for MashDeck

### 1) Permission Screen Improvements
- Add explicit “What’s needed and why” copy for Accessibility + Input Monitoring.
- Provide “Open System Settings” buttons for both permissions.
- Add a “Verify” button to re-check state without restarting.

### 2) Recovery / Reset Workflow
- Add a “Reset Permissions” help panel with both paths:
  - GUI steps: disable → remove → restart → relaunch.
  - Terminal path: `tccutil reset Accessibility com.innoiso.mashdeck` + `tccutil reset ListenEvent com.innoiso.mashdeck`
- Include a “Restart app after granting permissions” hint.

### 3) Live State Feedback
- Re-check on:
  - App launch
  - Returning from background
  - After opening System Settings
- Show a last-checked timestamp and current status.

### 4) Diagnostics
- Add a “Copy Diagnostics” button to include:
  - Permission states
  - Controller connection state
  - App version/build
- Link to Logs window for quick troubleshooting.

## Suggested Acceptance Criteria
- Users can recover from “permissions enabled but app thinks they aren’t” without re-installing.
- The app provides explicit reset instructions that match known working patterns.
- Permission status updates after returning from System Settings without a full restart.
- Installed and release builds use a stable certificate-backed designated requirement so grants survive rebuilds and updates.
- Diagnostics identify the exact bundle path, bundle identifier, and signing identity being checked.

## Sources Reviewed
- Karabiner-Elements required settings documentation
- Rectangle accessibility reset guidance
- Hammerspoon accessibility API/FAQ
- yabai accessibility permission issue discussion
