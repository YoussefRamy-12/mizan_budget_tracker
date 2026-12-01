enum StoragePersistenceStatus {
  granted,
  denied,
  unsupported,
  error;

  static StoragePersistenceStatus fromName(String? value) {
    return StoragePersistenceStatus.values.firstWhere(
      (status) => status.name == value,
      orElse: () => StoragePersistenceStatus.error,
    );
  }
}
