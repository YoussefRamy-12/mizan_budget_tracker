enum TxType {
  expense,
  income;

  static TxType fromString(String? value) {
    return TxType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => TxType.expense,
    );
  }
}
