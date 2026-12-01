import 'dev_certificate_stub.dart'
    if (dart.library.io) 'dev_certificate_io.dart'
    as impl;

/// Debug-only trust for the local backend's development certificate.
///
/// A phone or emulator does not trust the ASP.NET Core development certificate,
/// so HTTPS to the local backend fails. When a debug build is given that one
/// certificate (public part, base64 PEM) through
/// `--dart-define=SOLOMATE_DEV_CERT_PEM_B64=...`, it is trusted **in addition to**
/// the normal system roots. It never turns certificate checking off, does nothing
/// in release or profile builds, and does nothing without the define.
void trustDevelopmentCertificateIfConfigured() =>
    impl.trustDevelopmentCertificate(
      const String.fromEnvironment('SOLOMATE_DEV_CERT_PEM_B64'),
    );
