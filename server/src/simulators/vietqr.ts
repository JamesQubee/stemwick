// VietQR is an EMVCo merchant QR: nested id-length-value fields closed by a CRC. The account in it
// is fictional.

const field = (id: string, value: string) => id + String(value.length).padStart(2, "0") + value;

/** CRC-16/CCITT-FALSE over the whole text, including the "6304" that announces it. */
export function crc16(text: string): string {
  let crc = 0xffff;
  for (const ch of text) {
    crc ^= ch.charCodeAt(0) << 8;
    for (let i = 0; i < 8; i++) crc = crc & 0x8000 ? ((crc << 1) ^ 0x1021) & 0xffff : (crc << 1) & 0xffff;
  }
  return crc.toString(16).toUpperCase().padStart(4, "0");
}

export function vietQr(p: { bankBin: string; account: string; amount: number; note: string }): string {
  const beneficiary = field("00", p.bankBin) + field("01", p.account);
  const merchant = field("00", "A000000727") + field("01", beneficiary) + field("02", "QRIBFTTA");
  const note = p.note.replace(/[^A-Za-z0-9 ]/g, "").slice(0, 25);
  const text =
    field("00", "01") + // version
    field("01", "12") + // one-time code
    field("38", merchant) +
    field("53", "704") + // VND
    field("54", String(p.amount)) +
    field("58", "VN") +
    field("62", field("08", note)) +
    "6304";
  return text + crc16(text);
}
