abstract interface class BackupDataSource {
  Future<Map<String, List<Map<String, Object?>>>> exportAll();

  Future<void> importAll(Map<String, Object?> payload);
}
