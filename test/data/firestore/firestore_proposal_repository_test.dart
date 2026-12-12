import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/firestore_proposal_repository.dart';
import 'package:our_money/domain/proposals/ai_proposal.dart';

/// The parts of the adapter that need no Firebase. The rules are tested in
/// `test/rules/`, the proposals the server makes in `functions/test/`.
void main() {
  Map<String, Object?> stored({String action = 'create'}) => {
    'id': 'p1',
    'action': action,
    'target_id': action == 'create' ? null : 't1',
    'target_zone': action == 'create' ? null : 'shared',
    'base_edited_at': action == 'create'
        ? null
        : Timestamp.fromDate(DateTime.utc(2026, 12, 10)),
    'payload': {'kind': 'expense', 'amount': 1000, 'note': 'a'},
    'client_name': 'Claude Code',
    'token_id': 'tok',
    'created_at': Timestamp.fromDate(DateTime.utc(2026, 12, 11)),
    'expires_at': Timestamp.fromDate(DateTime.utc(2026, 12, 18)),
    'status': 'pending',
    'resolved_at': null,
  };

  group('aiProposalFrom', () {
    test('reads a new-transaction proposal', () {
      final proposal = aiProposalFrom(stored())!;
      expect(proposal.id, 'p1');
      expect(proposal.action, ProposalAction.create);
      expect(proposal.targetId, isNull);
      expect(proposal.baseEditedAt, isNull);
      expect(proposal.payload['amount'], 1000);
      expect(proposal.clientName, 'Claude Code');
      expect(proposal.createdAt, DateTime.utc(2026, 12, 11));
      expect(proposal.expiresAt, DateTime.utc(2026, 12, 18));
    });

    test('reads the target and the base of an edit', () {
      final proposal = aiProposalFrom(stored(action: 'edit'))!;
      expect(proposal.action, ProposalAction.edit);
      expect(proposal.targetId, 't1');
      expect(proposal.targetZone, ProposalZone.shared);
      expect(proposal.baseEditedAt, DateTime.utc(2026, 12, 10));
    });

    test('a document that does not look like a proposal is skipped', () {
      expect(aiProposalFrom({...stored(), 'action': 'merge'}), isNull);
      expect(aiProposalFrom({...stored(), 'payload': 'x'}), isNull);
      expect(aiProposalFrom({...stored(), 'expires_at': null}), isNull);
      expect(aiProposalFrom({...stored()}..remove('id')), isNull);
    });

    test('a missing client name reads as empty', () {
      expect(
        aiProposalFrom({...stored()}..remove('client_name'))!.clientName,
        '',
      );
    });
  });
}
