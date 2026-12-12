/// Where the customer pays. Decides the currency and, on the server, the ways to pay.
enum Region {
  eu('EU', 'EUR'),
  us('US', 'USD'),
  ru('RU', 'RUB'),
  vn('VN', 'VND');

  const Region(this.code, this.currency);
  final String code;
  final String currency;

  static Region parse(String code) => values.firstWhere((r) => r.code == code);
}
