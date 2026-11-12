class CredentialStorageException implements Exception {
  const CredentialStorageException(this.code);

  final String code;

  @override
  String toString() => 'Credential storage failed ($code)';
}
