/**
 * Official Dytava Rule Presets (synced with APK presets_view.dart).
 */
export const DEFAULT_POLICY = Object.freeze({
  tolerance_abs: 0,
  preserve_leading_zeros: true,
  case_sensitive_identifier: true,
  case_sensitive_text: false,
  trim_text: true,
  distinct_null_zero: true,
  treat_ordinal_as_metadata: true
});

export const RULE_PRESETS = [
  {
    id: 'academic-records-v1',
    title: {
      vi: 'Bảng điểm & Hồ sơ đào tạo',
      en: 'Academic & Training Records'
    },
    subtitle: {
      vi: 'Chuẩn hóa dấu thập phân (.) và (,), cắt khoảng trắng thừa và giữ mã sinh viên.',
      en: 'Normalizes dot (.) and comma (,) decimals, trims spaces, and preserves student IDs.'
    },
    tags: {
      vi: ['Thập phân A/B', 'Cắt khoảng trắng', 'Giữ số 0 đầu'],
      en: ['Locale decimals', 'Trim spaces', 'Keep leading zeros']
    },
    policy: {
      tolerance_abs: 0,
      preserve_leading_zeros: true,
      case_sensitive_identifier: true,
      case_sensitive_text: false,
      trim_text: true,
      distinct_null_zero: true,
      treat_ordinal_as_metadata: true
    }
  },
  {
    id: 'financial-reconcile-v1',
    title: {
      vi: 'Đối soát Tài chính & Kế toán',
      en: 'Financial & Accounting Reconcile'
    },
    subtitle: {
      vi: 'Đối chiếu doanh thu, sổ cái và hóa đơn với dung sai làm tròn ±0.01.',
      en: 'Reconciles ledgers, revenue sheets, and invoices with ±0.01 rounding tolerance.'
    },
    tags: {
      vi: ['Dung sai ±0.01', 'Bỏ qua hoa/thường', 'Số thập phân'],
      en: ['Tolerance ±0.01', 'Ignore case', 'Decimals']
    },
    policy: {
      tolerance_abs: 0.01,
      preserve_leading_zeros: true,
      case_sensitive_identifier: true,
      case_sensitive_text: false,
      trim_text: true,
      distinct_null_zero: true,
      treat_ordinal_as_metadata: true
    }
  },
  {
    id: 'inventory-sku-strict',
    title: {
      vi: 'Danh mục Kho & Mã SKU',
      en: 'Inventory & Strict SKU Codes'
    },
    subtitle: {
      vi: 'So khớp nghiêm ngặt từng ký tự mã hàng, giữ số 0 đứng đầu và phân biệt hoa/thường.',
      en: 'Strict character matching for SKU codes, preserving leading zeros and letter case.'
    },
    tags: {
      vi: ['Giữ số 0 đầu', 'Phân biệt hoa/thường', 'Khớp nghiêm ngặt'],
      en: ['Keep leading zeros', 'Case sensitive', 'Strict match']
    },
    policy: {
      tolerance_abs: 0,
      preserve_leading_zeros: true,
      case_sensitive_identifier: true,
      case_sensitive_text: true,
      trim_text: false,
      distinct_null_zero: true,
      treat_ordinal_as_metadata: false
    }
  }
];

export function findPreset(id) {
  return RULE_PRESETS.find((p) => p.id === id) || null;
}

export function matchPresetId(policy) {
  if (!policy) return '';
  for (const preset of RULE_PRESETS) {
    const p = preset.policy;
    if (
      Number(policy.tolerance_abs) === Number(p.tolerance_abs) &&
      Boolean(policy.preserve_leading_zeros) === Boolean(p.preserve_leading_zeros) &&
      Boolean(policy.case_sensitive_identifier) === Boolean(p.case_sensitive_identifier) &&
      Boolean(policy.case_sensitive_text) === Boolean(p.case_sensitive_text) &&
      Boolean(policy.trim_text) === Boolean(p.trim_text) &&
      Boolean(policy.distinct_null_zero) === Boolean(p.distinct_null_zero)
    ) {
      return preset.id;
    }
  }
  return '';
}
