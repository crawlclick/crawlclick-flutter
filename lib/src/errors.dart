/// Thrown when the SDK is configured in a way that would leak a credential or bypass your
/// backend. These are programming errors: fix the configuration, do not catch and continue.
class CrawlClickConfigError extends Error {
  /// Creates the error with a sentence saying what is wrong.
  CrawlClickConfigError(this.message);

  /// What is wrong with the configuration.
  final String message;

  @override
  String toString() => 'CrawlClickConfigError: $message';
}
