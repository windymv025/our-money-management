import 'package:our_money/domain/events/event_excel.dart';

// The words of the event Excel file for domain tests, in Vietnamese and
// English (the real ones come from the ARB files).

EventExcelLabels _labels({
  required Map<EventGuestColumn, String> guest,
  required Map<EventCostColumn, String> cost,
  required Map<EventSummaryItem, String> summary,
  required List<String> sheets,
  required List<String> choices,
}) => EventExcelLabels(
  guestColumn: (column) => guest[column]!,
  costColumn: (column) => cost[column]!,
  summaryItem: (item) => summary[item]!,
  guideSheet: sheets[0],
  guestsSheet: sheets[1],
  costsSheet: sheets[2],
  summarySheet: sheets[3],
  listsSheet: sheets[4],
  summaryItemHeader: sheets[5],
  summaryValueHeader: sheets[6],
  versionLabel: sheets[7],
  guideLines: const ['Line one', 'Line two'],
  attendanceYes: choices[0],
  attendanceNo: choices[1],
  attendanceUnknown: choices[2],
  viaCash: choices[3],
  viaTransfer: choices[4],
  statusPlanned: choices[5],
  statusDone: choices[6],
  kindOf: (event) => event.eventTypeLabel ?? event.eventType.wireName,
);

/// The Vietnamese words.
final EventExcelLabels viEventLabels = _labels(
  guest: {
    EventGuestColumn.name: 'Họ tên',
    EventGuestColumn.relation: 'Quan hệ',
    EventGuestColumn.gift: 'Tiền mừng',
    EventGuestColumn.companions: 'Số người đi cùng',
    EventGuestColumn.attendance: 'Có đến',
    EventGuestColumn.giftVia: 'Hình thức nhận',
    EventGuestColumn.giftInKind: 'Quà hiện vật',
    EventGuestColumn.note: 'Ghi chú',
    EventGuestColumn.goldQuantity: 'Vàng (số lượng)',
    EventGuestColumn.goldType: 'Loại vàng',
  },
  cost: {
    EventCostColumn.date: 'Ngày',
    EventCostColumn.content: 'Nội dung',
    EventCostColumn.category: 'Danh mục',
    EventCostColumn.subcategory: 'Danh mục con',
    EventCostColumn.amount: 'Số tiền',
    EventCostColumn.account: 'Tài khoản tiền',
    EventCostColumn.note: 'Ghi chú',
  },
  summary: {
    for (final item in EventSummaryItem.values) item: 'vi ${item.name}',
    EventSummaryItem.income: 'Thu',
    EventSummaryItem.spent: 'Chi',
    EventSummaryItem.net: 'Tổng',
  },
  sheets: [
    'Hướng dẫn',
    'Khách mời',
    'Chi phí',
    'Tổng kết',
    'Danh sách',
    'Mục',
    'Giá trị',
    'Phiên bản mẫu',
  ],
  choices: [
    'Có',
    'Không',
    'Chưa rõ',
    'Tiền mặt',
    'Chuyển khoản',
    'Dự kiến',
    'Đã xong',
  ],
);

/// The English words.
final EventExcelLabels enEventLabels = _labels(
  guest: {
    EventGuestColumn.name: 'Full name',
    EventGuestColumn.relation: 'Relation',
    EventGuestColumn.gift: 'Gift money',
    EventGuestColumn.companions: 'Companions',
    EventGuestColumn.attendance: 'Attending',
    EventGuestColumn.giftVia: 'Received by',
    EventGuestColumn.giftInKind: 'In-kind gift',
    EventGuestColumn.note: 'Note',
    EventGuestColumn.goldQuantity: 'Gold (quantity)',
    EventGuestColumn.goldType: 'Gold type',
  },
  cost: {
    EventCostColumn.date: 'Date',
    EventCostColumn.content: 'Description',
    EventCostColumn.category: 'Category',
    EventCostColumn.subcategory: 'Subcategory',
    EventCostColumn.amount: 'Amount',
    EventCostColumn.account: 'Account',
    EventCostColumn.note: 'Note',
  },
  summary: {
    for (final item in EventSummaryItem.values) item: 'en ${item.name}',
    EventSummaryItem.income: 'Income',
    EventSummaryItem.spent: 'Expense',
    EventSummaryItem.net: 'Total',
  },
  sheets: [
    'Guide',
    'Guests',
    'Costs',
    'Summary',
    'Lists',
    'Item',
    'Value',
    'Template version',
  ],
  choices: ['Yes', 'No', 'Not sure', 'Cash', 'Transfer', 'Planned', 'Done'],
);
