DateTime localDayStart(DateTime value) =>
    DateTime(value.year, value.month, value.day);

DateTime localDayOffset(DateTime value, int days) =>
    DateTime(value.year, value.month, value.day + days);
