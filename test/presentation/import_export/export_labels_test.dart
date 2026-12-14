import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/domain/import_export/ledger_export.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/import_export/export_labels.dart';

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  group('exportLabelsOf memberName', () {
    test('while the members load: the uid, so nothing is lost', () {
      expect(exportLabelsOf(vi, null).memberName('uid-lan'), 'uid-lan');
    });

    test('a member by name, without a name, or no longer there', () {
      final labels = exportLabelsOf(vi, const {
        'uid-lan': 'Lan',
        'uid-viewer': null,
      });

      expect(labels.memberName('uid-lan'), 'Lan');
      expect(labels.memberName('uid-viewer'), 'Thành viên chưa đặt tên');
      expect(labels.memberName('uid-gone'), 'Thành viên cũ');
    });
  });

  group('exportColumnName', () {
    List<String> headers(AppLocalizations l10n, List<ExportColumn> columns) => [
      for (final column in columns) exportColumnName(l10n, column),
    ];

    test('the transactions columns, in order, in vi and en', () {
      expect(headers(vi, transactionColumns), [
        'Ngày',
        'Giờ',
        'Loại',
        'Số tiền',
        'Tiền tệ',
        'Tài khoản tiền',
        'Tài khoản tiền đích',
        'Tỷ giá',
        'Số tiền đích',
        'Phí',
        'Danh mục',
        'Danh mục con',
        'Ghi chú',
        'Tag',
        'Điều chỉnh số dư',
        'Người ghi',
        'ID',
        'Đám tiệc',
      ]);
      expect(headers(en, transactionColumns), [
        'Date',
        'Time',
        'Type',
        'Amount',
        'Currency',
        'Account',
        'To account',
        'Exchange rate',
        'Amount received',
        'Fee',
        'Category',
        'Subcategory',
        'Note',
        'Tags',
        'Balance adjustment',
        'Recorded by',
        'ID',
        'Event',
      ]);
    });

    test('the accounts and categories columns, in order', () {
      expect(headers(vi, accountColumns), [
        'Tên',
        'Loại',
        'Nhóm',
        'Tiền tệ',
        'Số dư ban đầu',
        'Tính vào tổng',
        'Ẩn',
        'ID',
      ]);
      expect(headers(vi, categoryColumns), [
        'Tên',
        'Loại',
        'Danh mục cha',
        'Ẩn',
        'ID',
      ]);
      expect(exportColumnName(vi, ExportColumn.deleted), 'Đã xoá');
    });
  });
}
