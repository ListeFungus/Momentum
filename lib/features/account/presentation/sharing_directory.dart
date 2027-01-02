import 'package:momentum/core/firebase/account_sync.dart';
import 'package:momentum/core/firebase/spark_store.dart';
import 'package:momentum/features/account/presentation/sharing_scope.dart';

typedef ShareRecord = Map<String, dynamic>;

class SharePerson {
  const SharePerson(this.uid, this.name, [this.handle, this.avatarVersion]);

  factory SharePerson.fromProfile(Map profile) => SharePerson(
    profile['uid'] as String,
    profile['name'] as String,
    profile['handle'] as String?,
    profile['avatarVersion'] as String?,
  );

  final String uid, name;
  final String? handle;
  final String? avatarVersion;

  String get label => handle == null ? name : '$name · @$handle';
}

String otherParty(ShareRecord grant) =>
    (grant['incoming'] == true ? grant['owner'] : grant['recipient']) as String;

bool isCurrentShare(ShareRecord grant) =>
    grant['status'] == 'pending' || grant['status'] == 'accepted';

/// The grant list already contains pending, accepted and closed invitations.
/// Only an accepted connection makes someone a suggested recipient.
class SharingDirectory {
  SharingDirectory._(this.records, this.contactsAvailable);

  final List<ShareRecord> records;
  final bool contactsAvailable;
  final connections = <SharePerson>[];
  final _people = <String, SharePerson>{};

  // Spark stores recipientName only on acceptance. Keep an exact lookup in
  // this account session only, never in the shared-day projection or backup.
  static final _lookups = Expando<Map<String, SharePerson>>();

  void remember(AccountSync sync, SharePerson person) {
    (_lookups[sync] ??= {})[person.uid] = person;
    _people[person.uid] = person;
  }

  SharePerson person(String uid) =>
      _people[uid] ?? SharePerson(uid, 'Name nicht verfügbar');

  Iterable<ShareRecord> forPerson(String uid) =>
      records.where((record) => otherParty(record) == uid);

  static Future<SharingDirectory> load(SharingScope scope) async {
    Future<List<ShareRecord>> read(bool people) async {
      final rows = <ShareRecord>[];
      String? after;
      do {
        final data = {if (after != null) 'after': after};
        final page =
            people
                ? await scope.people('list', data)
                : await scope.call('listInvitations', data);
        final entries = page[people ? 'connections' : 'results'] as List;
        rows.addAll(entries.map((entry) => Map<String, dynamic>.from(entry)));
        after = page['after'] as String?;
      } while (after != null);
      return rows;
    }

    var available = true;
    final pages = await Future.wait([
      read(false),
      read(true).onError<SparkException>((error, _) {
        if (error.code == 'unauthenticated') throw error;
        available = false;
        return [];
      }),
    ]);
    final uid = scope.sync.uid;
    final directory = SharingDirectory._(
      pages.first
          .where(
            (row) =>
                row['incoming'] == true
                    ? row['recipient'] == uid && row['owner'] is String
                    : row['owner'] == uid && row['recipient'] is String,
          )
          .toList(),
      available,
    );
    for (final record in directory.records) {
      final other = otherParty(record);
      final incoming = record['incoming'] == true;
      final name = record[incoming ? 'senderName' : 'recipientName'];
      if (name is String && name.trim().isNotEmpty) {
        directory._people[other] = SharePerson(
          other,
          name,
          incoming ? record['senderHandle'] as String? : null,
        );
      }
    }
    directory._people.addAll(_lookups[scope.sync] ?? {});
    for (final row in pages.last) {
      final profile = row['profile'];
      if (profile is! Map ||
          profile['uid'] != row['uid'] ||
          profile['uid'] == uid) {
        continue;
      }
      final person = SharePerson.fromProfile(profile);
      directory._people[person.uid] = person;
      if (row['state'] == 'accepted') directory.connections.add(person);
    }
    directory.connections.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return directory;
  }
}
