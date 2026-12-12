import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/backend_exception.dart';
import '../../models/invite.dart';
import '../../models/profile_models.dart';
import '../../models/unit.dart';
import '../../models/user_profile.dart';
import '../../repositories/profile_repository.dart';

class SupabaseProfileRepository implements ProfileRepository {
  SupabaseProfileRepository(this._client);

  final SupabaseClient _client;

  String _requireUserId() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const BackendException(
        'Please sign in first.',
        code: 'UNAUTHENTICATED',
      );
    }
    return userId;
  }

  @override
  Future<UserProfile?> getCurrentProfile() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return null;
    try {
      final row = await _client
          .from('profiles')
          .select('*')
          .eq('id', userId)
          .maybeSingle();
      if (row == null) return null;
      return UserProfile.fromJson(row);
    } on PostgrestException catch (error) {
      throw BackendException(error.message);
    }
  }

  @override
  Future<UserProfile> updateProfile({
    String? fullName,
    String? bio,
    String? avatarUrl,
  }) async {
    final userId = _requireUserId();
    final updates = <String, dynamic>{};
    if (fullName != null) updates['full_name'] = fullName.trim();
    if (bio != null) {
      final trimmed = bio.trim();
      updates['bio'] = trimmed.isEmpty ? null : trimmed;
    }
    if (avatarUrl != null) {
      final trimmed = avatarUrl.trim();
      updates['avatar_url'] = trimmed.isEmpty ? null : trimmed;
    }

    try {
      final row = await _client
          .from('profiles')
          .update(updates)
          .eq('id', userId)
          .select('*')
          .single();
      return UserProfile.fromJson(row);
    } on PostgrestException catch (error) {
      throw BackendException(error.message);
    }
  }

  @override
  Future<NotificationPrefs> getNotificationPrefs() async {
    final userId = _requireUserId();
    try {
      final row = await _client
          .from('notification_settings')
          .select('user_id, push, email')
          .eq('user_id', userId)
          .maybeSingle();
      if (row == null) {
        return NotificationPrefs(userId: userId, push: true, email: true);
      }
      return NotificationPrefs.fromJson(row);
    } on PostgrestException catch (error) {
      throw BackendException(error.message);
    }
  }

  @override
  Future<NotificationPrefs> updateNotificationPrefs({
    bool? push,
    bool? email,
  }) async {
    final userId = _requireUserId();
    final updates = <String, dynamic>{};
    if (push != null) updates['push'] = push;
    if (email != null) updates['email'] = email;

    try {
      final row = await _client
          .from('notification_settings')
          .update(updates)
          .eq('user_id', userId)
          .select('user_id, push, email')
          .single();
      return NotificationPrefs.fromJson(row);
    } on PostgrestException catch (error) {
      throw BackendException(error.message);
    }
  }

  @override
  Future<List<LandlordManagedUnit>> listLandlordManagedUnits() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return const [];

    try {
      final unitRows = await _client
          .from('units')
          .select('id, landlord_id, address, unit_number, nickname')
          .eq('landlord_id', userId)
          .order('created_at', ascending: false);

      final units = unitRows.map<Unit>((r) => Unit.fromJson(r)).toList();
      if (units.isEmpty) return const [];

      final unitIds = units.map((u) => u.id).toList();

      final memberRows = await _client
          .from('unit_members')
          .select('unit_id, tenant_id')
          .inFilter('unit_id', unitIds)
          .eq('status', 'active');

      final tenantIds = memberRows
          .map((m) => m['tenant_id'] as String)
          .toSet()
          .toList();

      final profilesById = <String, UserProfile>{};
      if (tenantIds.isNotEmpty) {
        final profileRows = await _client
            .from('profiles')
            .select('id, role, full_name, email, avatar_url')
            .inFilter('id', tenantIds);
        for (final row in profileRows) {
          final profile = UserProfile.fromJson(row);
          profilesById[profile.id] = profile;
        }
      }

      final activeTenantByUnitId = <String, UserProfile>{};
      for (final m in memberRows) {
        final unitId = m['unit_id'] as String;
        final tenantId = m['tenant_id'] as String;
        final profile = profilesById[tenantId];
        if (profile != null) {
          activeTenantByUnitId[unitId] = profile;
        }
      }

      final inviteRows = await _client
          .from('invites')
          .select(
            'id, code, unit_id, tenant_email, expires_at, used_at, used_by',
          )
          .inFilter('unit_id', unitIds)
          .isFilter('used_at', null)
          .order('created_at', ascending: false);

      final latestInviteByUnitId = <String, Invite>{};
      for (final row in inviteRows) {
        final invite = Invite.fromJson(row);
        latestInviteByUnitId.putIfAbsent(invite.unitId, () => invite);
      }

      return units.map((unit) {
        final tenant = activeTenantByUnitId[unit.id];
        return LandlordManagedUnit(
          unit: unit,
          activeTenant: tenant,
          pendingInvite: tenant == null ? latestInviteByUnitId[unit.id] : null,
        );
      }).toList();
    } on PostgrestException catch (error) {
      throw BackendException(error.message);
    }
  }

  @override
  Future<void> updateUnit({
    required String unitId,
    required String unitNumber,
    required String address,
    String? nickname,
  }) async {
    _requireUserId();
    final trimmedNickname = nickname?.trim();
    try {
      await _client
          .from('units')
          .update({
            'unit_number': unitNumber.trim(),
            'address': address.trim(),
            'nickname': (trimmedNickname == null || trimmedNickname.isEmpty)
                ? null
                : trimmedNickname,
          })
          .eq('id', unitId);
    } on PostgrestException catch (error) {
      throw BackendException(error.message);
    }
  }

  @override
  Future<void> removeTenantOrUnit(String unitId) async {
    _requireUserId();
    try {
      final activeMember = await _client
          .from('unit_members')
          .select('id')
          .eq('unit_id', unitId)
          .eq('status', 'active')
          .limit(1)
          .maybeSingle();

      if (activeMember != null) {
        await _client
            .from('unit_members')
            .update({
              'status': 'removed',
              'removed_at': DateTime.now().toUtc().toIso8601String(),
            })
            .eq('id', activeMember['id'] as String);
        return;
      }

      await _client.from('units').delete().eq('id', unitId);
    } on PostgrestException catch (error) {
      throw BackendException(error.message);
    }
  }

  @override
  Future<TenantUnitDetails?> getTenantUnitDetails() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return null;

    try {
      final member = await _client
          .from('unit_members')
          .select('unit_id')
          .eq('tenant_id', userId)
          .eq('status', 'active')
          .limit(1)
          .maybeSingle();
      if (member == null) return null;

      final unitRow = await _client
          .from('units')
          .select('id, landlord_id, address, unit_number, nickname')
          .eq('id', member['unit_id'] as String)
          .maybeSingle();
      if (unitRow == null) return null;

      final unit = Unit.fromJson(unitRow);
      final landlordRow = await _client
          .from('profiles')
          .select('id, role, full_name, email, avatar_url')
          .eq('id', unit.landlordId)
          .maybeSingle();

      final landlord = landlordRow != null
          ? UserProfile.fromJson(landlordRow)
          : UserProfile(id: unit.landlordId, fullName: 'Landlord', email: '');

      return TenantUnitDetails(unit: unit, landlord: landlord);
    } on PostgrestException catch (error) {
      throw BackendException(error.message);
    }
  }

  @override
  Future<void> leaveCurrentUnit() async {
    final userId = _requireUserId();
    try {
      await _client
          .from('unit_members')
          .update({
            'status': 'removed',
            'removed_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('tenant_id', userId)
          .eq('status', 'active');
    } on PostgrestException catch (error) {
      throw BackendException(error.message);
    }
  }
}
