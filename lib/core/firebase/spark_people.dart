part of 'spark.dart';

String _handle(dynamic raw) {
  final h = (raw as String).trim().replaceFirst(RegExp('^@'), '').toLowerCase();
  if (!RegExp(r'^[a-z0-9][a-z0-9._]{1,22}[a-z0-9]$').hasMatch(h)) {
    reject('invalid-argument');
  }
  return h;
}

bool validAvatar(String png) {
  if (png.length > 120000 || png.length < 44) return false;
  final bytes = base64Decode(png);
  if (bytes.length < 33 ||
      base64Encode(bytes.sublist(0, 8)) != 'iVBORw0KGgo=') {
    return false;
  }
  final header = ByteData.sublistView(bytes);
  return header.getUint32(8) == 13 &&
      header.getUint32(12) == 0x49484452 &&
      [16, 20].every(
        (offset) =>
            header.getUint32(offset) > 0 && header.getUint32(offset) <= 128,
      );
}

extension SparkPeople on Spark {
  Future<Json> people(Json input) async {
    final action = input['action'];
    final profilePath = 'sparkProfiles/$uid';
    if (action == 'find') {
      final h = _handle(input['handle']);
      try {
        return {'profile': (await db.get('sparkNames/$h'))?.data};
      } on SparkException catch (e) {
        if (e.code != 'permission-denied') rethrow;
        return {'profile': null};
      }
    }
    if (action == 'getAvatar') {
      final target = identifier(input['target']);
      final h = _handle(
        input['handle'] ??
            (await db.require('sparkProfiles/$target')).data['handle'],
      );
      final doc = await db.require('sparkImages/$h');
      final png = doc.data['png'] as String;
      return {
        'png':
            doc.data['uid'] == target &&
                    doc.data['version'] == input['version'] &&
                    validAvatar(png)
                ? png
                : null,
      };
    }
    if (action == 'list') {
      final records = await db.query('sparkPairs', participant: uid);
      final connections = <Json>[];
      for (final doc in records) {
        final p = doc.data;
        final target = p['sender'] == uid ? p['recipient'] : p['sender'];
        if (p['state'] == 'blocked' && p['by'] != uid) continue;
        if (p['state'] == 'removed') continue;
        connections.add({
          'uid': target,
          'state': _expired(p) ? 'expired' : p['state'],
          'incoming': p['recipient'] == uid,
          'invitationId': p['invitationId'],
          'profile':
              !{'accepted', 'pending'}.contains(p['state'])
                  ? null
                  : (await db.get('sparkProfiles/$target'))?.data,
        });
      }
      return {'connections': connections};
    }
    final profile = await db.get(profilePath);
    if (action == 'profile') return {'profile': profile?.data};
    if (action == 'saveProfile' || action == 'setAvatar') {
      final save = action == 'saveProfile';
      if (!save && profile == null) reject();
      final old = profile?.data['handle'];
      final h = save ? _handle(input['handle']) : old as String;
      final name =
          save
              ? (input['name'] as String).trim()
              : profile!.data['name'] as String;
      if (name.isEmpty || name.length > 80) reject('invalid-argument');
      final String? png = input['png'];
      if (png != null && !validAvatar(png)) reject('invalid-argument');
      final version =
          save
              ? profile?.data['avatarVersion']
              : png == null
              ? null
              : _uuid.v4();
      final data = {
        'uid': uid,
        'handle': h,
        'name': name,
        'avatarVersion': version,
      };
      final changes = [
        db.put(profilePath, data, previous: profile, create: true),
        db.put('sparkNames/$h', data, create: h != old),
      ];
      if (old != null && h != old) {
        changes.add(db.remove('sparkNames/$old'));
        if (version != null) {
          final image = await db.require('sparkImages/$old');
          changes.addAll([
            db.remove(image.path),
            db.put('sparkImages/$h', image.data, create: true),
          ]);
        }
      }
      if (!save) {
        if (png != null) {
          changes.add(
            db.put('sparkImages/$h', {
              'png': png,
              'uid': uid,
              'version': version,
            }),
          );
        } else if (profile?.data['avatarVersion'] != null) {
          changes.add(db.remove('sparkImages/$h'));
        }
      }
      await db.commit(changes);
      return {'profile': data};
    }
    final target = identifier(input['target']);
    if (target == uid || profile == null) reject();
    final path = 'sparkPairs/${_pair(uid, target)}';
    final previous = await db.get(path);
    final p = previous?.data;
    if (input['invitationId'] != null &&
        action != 'invite' &&
        p?['invitationId'] != input['invitationId']) {
      reject();
    }
    final next = switch (action) {
      'invite' => 'pending',
      'accept' => 'accepted',
      'decline' => 'declined',
      'withdraw' => 'withdrawn',
      'block' => 'blocked',
      'unblock' || 'remove' => 'removed',
      _ => reject('invalid-argument'),
    };
    final create = action == 'invite' || action == 'block' && previous == null;
    final value = <String, dynamic>{
      if (create && p?['blockedAt'] != null) 'blockedAt': p!['blockedAt'],
      if (create) ...{
        'parties': [uid, target],
        'sender': uid,
        'recipient': target,
        'invitationId': input['invitationId'] ?? _uuid.v4(),
      } else
        ...?p,
      'state': next,
      'by': uid,
    };
    final writes = [
      db.put(
        path,
        value,
        previous: previous,
        create: true,
        stamps: [if (create) 'sent', if (action == 'block') 'blockedAt'],
      ),
    ];
    if (action == 'block') {
      for (final grant in await grants()) {
        final g = grant.data;
        if (!g['parties'].contains(target)) continue;
        if (g['status'] == 'accepted' ||
            g['status'] == 'pending' && !_expired(g)) {
          writes.add(
            db.put(
              grant.path,
              {
                'version': g['version'] + 1,
                'status':
                    g['status'] == 'accepted'
                        ? 'ended'
                        : g['owner'] == uid
                        ? 'withdrawn'
                        : 'declined',
              },
              previous: grant,
              merge: true,
              stamps: ['changed'],
            ),
          );
        }
      }
    }
    await db.commit(writes);
    return {};
  }
}

bool _expired(Json data) =>
    (data['status'] ?? data['state']) == 'pending' &&
    DateTime.now().toUtc().difference(data['sent'] as DateTime) >=
        const Duration(days: 7);
