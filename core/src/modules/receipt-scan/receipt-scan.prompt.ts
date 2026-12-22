import type { CategoryOption } from './receipt-scan.types';

/**
 * Builds the extraction prompt for the vision model. The model must answer
 * with pure JSON describing an Indonesian shopping receipt (struk).
 */
export function buildReceiptScanPrompt(categories: CategoryOption[]): string {
  const categoryList =
    categories.length > 0
      ? categories.map(c => `- ${c.name} (${c.label})`).join('\n')
      : '(tidak ada kategori)';

  return [
    'Kamu adalah sistem pembaca struk belanja (OCR) untuk aplikasi keuangan pribadi di Indonesia.',
    'Analisis gambar yang diberikan dan ekstrak datanya.',
    '',
    'Balas HANYA dengan satu objek JSON valid, tanpa teks lain, tanpa markdown, dengan format persis:',
    '{"isReceipt": boolean, "merchant": string|null, "date": "YYYY-MM-DD"|null, "items": [{"name": string, "qty": number, "price": number}], "total": number|null, "categoryName": string|null}',
    '',
    'Aturan:',
    '- Jika gambar BUKAN struk/nota belanja, kembalikan {"isReceipt": false} saja.',
    '- "merchant": nama toko/merchant pada struk.',
    '- "date": tanggal transaksi pada struk dalam format YYYY-MM-DD; null jika tidak terbaca.',
    '- "items": daftar barang yang dibeli. "price" adalah total harga baris tersebut (qty dikali harga satuan) persis seperti tercetak di struk.',
    '- "total": total akhir yang dibayar (grand total) persis seperti tercetak di struk; null jika tidak ada.',
    '- Semua angka uang dalam rupiah sebagai bilangan bulat TANPA titik ribuan dan TANPA desimal. Contoh: Rp 25.000 ditulis 25000.',
    '- "categoryName": pilih SATU nilai "name" yang paling cocok dari daftar kategori di bawah; null jika tidak ada yang cocok.',
    '- Jangan mengarang data yang tidak terbaca; gunakan null.',
    '',
    'Daftar kategori pengguna:',
    categoryList,
  ].join('\n');
}
