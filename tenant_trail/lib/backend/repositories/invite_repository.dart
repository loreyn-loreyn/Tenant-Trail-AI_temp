import '../models/invite.dart';

abstract class InviteRepository {
  Future<Invite> createInvite({
    required String unitId,
    required String tenantEmail,
  });

  Future<Invite> resendInvite(String inviteId);

  Future<String> redeemCode(String code);
}
