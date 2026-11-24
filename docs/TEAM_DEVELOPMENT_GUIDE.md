# SoloMate Team Development Guide

## 1. Team allocation

Project Lead: Raviraj
- Common foundation.
- Shared contracts and infrastructure.
- Cross-module coordination.
- Technical review and final integration.

Gowsikan:
- Trip Planning.
- lib/features/trip_planning/

Rathushayini:
- Authentication.
- HelpMe.
- lib/features/authentication/
- lib/features/help_me/

Rasath:
- Home.
- Profile and Settings.
- lib/features/home/
- lib/features/profile_settings/

Prasanna:
- Connect Me.
- Permissions and Notifications.
- lib/features/connect_me/
- lib/features/permissions_notifications/

Jeni:
- Angular System Administrator frontend.

Vimaltan:
- Angular Service Provider frontend.

## 2. Ownership rules

Feature developers own their assigned:

- Feature entities and value objects.
- Feature repository contracts.
- Use cases.
- Data sources and DTOs.
- Repository implementations.
- Views and ViewModels.
- Feature widgets and tests.
- Feature-level API integration.
- Error handling and bug fixes.

Developers are responsible for completing and testing their
assigned features before submitting a pull request.

Do not wait for lead approval for routine changes within
your assigned feature scope.

Coordinate with the project lead for shared infrastructure
changes, security decisions or cross-module blockers.

## 3. Protected shared areas

Do not modify without coordination:

- lib/main.dart
- lib/app/
- lib/core/
- Existing lib/shared/ infrastructure
- pubspec.yaml
- pubspec.lock
- Platform configuration
- Another member's feature files

Do not install a new dependency without approval.

Do not replace existing shared infrastructure with another
networking, state management or routing implementation.

## 4. Shared components

Use the existing:

- SoloButton
- SoloLoadingIndicator
- SoloEmptyState
- SoloErrorState
- showSoloConfirmationDialog
- SoloNavigationBar

Provide callbacks only for implemented actions.

Show retry actions only when retrying is safe.
Use explicit confirmation for destructive actions.

## 5. Design requirements

- Professional and consistent mobile UI.
- Reference mobile viewport: 390 x 844.
- Forest green, cream, white and lime accents.
- Consistent spacing and rounded surfaces.
- No unsupported buttons or fake statistics.
- No unnecessary duplicate navigation.
- Support narrow screens and readable text scaling.

## 6. Development workflow

Work from the approved shared integration branch.

Suggested Flutter feature branches:

- feat/gowsikan-trip-planning
- feat/rathu-authentication
- feat/rathu-helpme
- feat/rasath-home-profile
- feat/prasanna-connect-me
- feat/prasanna-permissions-notifications

The project lead will confirm the repository and integration
branch before team development begins.

Use small, scoped commits.
Do not push directly to main or develop.
Do not force-push shared branches.
Submit a pull request to the approved integration branch.

## 7. Required local verification

Before submitting a pull request:

    flutter pub get
    flutter analyze --no-pub
    flutter test --no-pub

Run feature-specific tests and relevant runtime checks.

Preserve the foundation regression tests.
Add tests for new behavior.
Do not weaken existing assertions to make tests pass.

Provide:

- Implemented feature scope.
- Screenshots of completed screens.
- Test and build results.
- API integration status.
- Known limitations and genuine blockers.

Routine intermediate ZIP archives are not required.

## 8. External integrations

Google Maps, Google Places, routing APIs, Firebase and
external notification providers are not currently approved
for activation in this foundation.

Do not add API keys, billing configuration or external
provider dependencies without project lead approval.

Do not fabricate unsupported routes, distances or
provider responses.

## 9. Integration and merge

Feature owners resolve their own implementation errors.

The project lead reviews shared contracts, security,
compatibility, regression results and merge readiness.

Final feature acceptance requires actual verified behavior,
not screenshots or mock test results alone.