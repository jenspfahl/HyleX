import 'package:bits/bits.dart';
import 'package:hyle_x/l10n/app_localizations.dart';
import 'package:hyle_x/l10n/app_localizations_en.dart';
import 'package:hyle_x/model/chip.dart';
import 'package:hyle_x/model/common.dart';
import 'package:hyle_x/model/coordinate.dart';
import 'package:hyle_x/model/messaging.dart';
import 'package:hyle_x/model/move.dart';
import 'package:hyle_x/model/play.dart';
import 'package:hyle_x/model/user.dart';
import 'package:hyle_x/utils/fortune.dart';
import 'package:test/test.dart';

Future<void> main() async {

  group("Test bits", () {

    test('Test flags', () {
      final buffer = BitBuffer();

      final writer = buffer.writer();
      writeBool(writer, true);
      print(" b64: ${buffer.toBase64()}");
      print(" size: ${buffer.getSize()}");
      print(" free: ${buffer.getFreeBits()}");
      final reader = buffer.reader();

      expect(buffer.getSize(), 1);

      expect(readBool(reader), true);

    });

    test('Test nullable flags', () {
      final buffer = BitBuffer();

      final writer = buffer.writer();
      writeNullableBool(writer, null);
      writeNullableBool(writer, true);
      print(" b64: ${buffer.toBase64()}");
      print(" size: ${buffer.getSize()}");
      print(" free: ${buffer.getFreeBits()}");
      final reader = buffer.reader();

      expect(buffer.getSize(), 1 + 2);

      expect(readNullableBool(reader), null);
      expect(readNullableBool(reader), true);

    });

    test('Test ints', () {
      final buffer = BitBuffer();

      final writer = buffer.writer();
      writeInt(writer, 0, 5);
      writeInt(writer, 1, 5);
      writeInt(writer, 2, 5);
      writeInt(writer, 3, 5);
      writeInt(writer, 4, 5);

      print(" b64: ${buffer.toBase64()}");
      print(" size: ${buffer.getSize()}");
      print(" free: ${buffer.getFreeBits()}");
      final reader = buffer.reader();

      expect(buffer.getSize(), 5 * 3);

      expect(readInt(reader, 5), 0);
      expect(readInt(reader, 5), 1);
      expect(readInt(reader, 5), 2);
      expect(readInt(reader, 5), 3);
      expect(readInt(reader, 5), 4);
    });

    test('Test nullable ints', () {
      final buffer = BitBuffer();

      final writer = buffer.writer();
      writeNullableInt(writer, 0, 5);
      writeNullableInt(writer, 1, 5);
      writeNullableInt(writer, 2, 5);
      writeNullableInt(writer, 3, 5);
      writeNullableInt(writer, 4, 5);
      writeNullableInt(writer, null, 5);

      print(" b64: ${buffer.toBase64()}");
      print(" size: ${buffer.getSize()}");
      print(" free: ${buffer.getFreeBits()}");
      final reader = buffer.reader();

      expect(buffer.getSize(), 5 * 4 + 1);

      expect(readNullableInt(reader, 5), 0);
      expect(readNullableInt(reader, 5), 1);
      expect(readNullableInt(reader, 5), 2);
      expect(readNullableInt(reader, 5), 3);
      expect(readNullableInt(reader, 5), 4);
      expect(readNullableInt(reader, 5), null);
    });

    test('Test enums', () {
      final buffer = BitBuffer();

      final writer = buffer.writer();
      writeEnum(writer, Operation.values, Operation.Move);

      print(" b64: ${buffer.toBase64()}");
      print(" size: ${buffer.getSize()}");
      print(" free: ${buffer.getFreeBits()}");
      final reader = buffer.reader();

      expect(buffer.getSize(), 1 * 4);

      expect(readEnum(reader, Operation.values), Operation.Move);
    });

    test('Test nullable enums', () {
      final buffer = BitBuffer();

      final writer = buffer.writer();
      writeNullableEnum(writer, Operation.values, null as Operation?);
      writeNullableEnum(writer, Operation.values, Operation.Move);

      print(" b64: ${buffer.toBase64()}");
      print(" size: ${buffer.getSize()}");
      print(" free: ${buffer.getFreeBits()}");
      final reader = buffer.reader();

      expect(buffer.getSize(), 1 * 5 + 1);

      expect(readNullableEnum(reader, Operation.values), null);
      expect(readNullableEnum(reader, Operation.values), Operation.Move);
    });

    test('Test version', () {
      final buffer = BitBuffer();

      final writer = buffer.writer();
      writeVersion(writer, 1);

      print(" b64: ${buffer.toBase64()}");
      print(" size: ${buffer.getSize()}");
      print(" free: ${buffer.getFreeBits()}");
      final reader = buffer.reader();

      expect(buffer.getSize(), 1 * 4);

      expect(readVersion(reader), 1);
    });

    test('Test round', () {
      final buffer = BitBuffer();

      final writer = buffer.writer();
      writeRound(writer, 25, 5);

      print(" b64: ${buffer.toBase64()}");
      print(" size: ${buffer.getSize()}");
      print(" free: ${buffer.getFreeBits()}");
      final reader = buffer.reader();

      expect(buffer.getSize(), 1 * 5);

      expect(readRound(reader, 5), 25);
    });

    test('Test chip', () {
      final buffer = BitBuffer();

      final writer = buffer.writer();
      writeChip(writer, GameChip(3), 5);

      print(" b64: ${buffer.toBase64()}");
      print(" size: ${buffer.getSize()}");
      print(" free: ${buffer.getFreeBits()}");
      final reader = buffer.reader();

      expect(buffer.getSize(), 1 * 3);

      expect(readChip(reader, 5), GameChip(3));
    });

    test('Test coordinate', () {
      final buffer = BitBuffer();

      final writer = buffer.writer();
      writeCoordinate(writer, Coordinate(4,1), 5);

      print(" b64: ${buffer.toBase64()}");
      print(" size: ${buffer.getSize()}");
      print(" free: ${buffer.getFreeBits()}");
      final reader = buffer.reader();

      expect(buffer.getSize(), 1 * 5);

      expect(readCoordinate(reader, 5), Coordinate(4,1));
    });

    test('Test move', () {
      final buffer = BitBuffer();

      final writer = buffer.writer();
      writeMove(writer, Move.skipped(), 5);
      writeMove(writer, Move.placed(GameChip(3), Coordinate(4, 1)), 5);
      writeMove(writer, Move.movedForMessaging(Coordinate(4, 1), Coordinate(0, 1)), 5);

      print(" b64: ${buffer.toBase64()}");
      print(" size: ${buffer.getSize()}");
      print(" free: ${buffer.getFreeBits()}");
      final reader = buffer.reader();

      expect(buffer.getSize(), 2 + 9 + 11);

      expect(readMove(reader, 5), Move.skipped());
      expect(readMove(reader, 5), Move.placed(GameChip(3), Coordinate(4, 1)));
      expect(readMove(reader, 5), Move.movedForMessaging(Coordinate(4, 1), Coordinate(0, 1)));
    });

    test('Test Strings', () {
      final buffer = BitBuffer();

      final writer = buffer.writer();
      writeString(writer, "", maxNameLength);
      writeString(writer, "aBcDeFgHiJkLmNoPqRsTuVwXyZ-_/345xxx", maxNameLength);

      print(" b64: ${buffer.toBase64()}");
      print(" size: ${buffer.getSize()}");
      print(" free: ${buffer.getFreeBits()}");
      final reader = buffer.reader();

      expect(buffer.getSize(), 6 + 6 + 6 * maxNameLength);

      expect(readString(reader), "");
      expect(readString(reader), "aBcDeFgHiJkLmNoPqRsTuVwXyZ-  345");
    });

  });

  final invitorUser = User();
  final inviteeUser = User();

  await invitorUser.awaitKeys();
  await inviteeUser.awaitKeys();

  group("Test messaging", () {

    final invitorContext = CommunicationContext();
    final invitorUserId = invitorUser.id;
    final invitorUserName = "Test.name,1234567890 abcdefghijklmnopqrstuvwxyz";

    final inviteeContext = CommunicationContext();
    final inviteeUserId = inviteeUser.id;
    final inviteePlayerName = "Remote opponent name";
    
    final playId = generateRandomString(playIdLength);
    final playSize = PlaySize.Size7x7;
    final playMode = PlayMode.HyleX;
    final playOpener = PlayOpener.Invitor;

    test('Test send invitation', () async {

      print("----- send invitation --------");


      // send invite
      final invitationMessage = InviteMessage(
          playId,
          playSize,
          playMode,
          playOpener,
          invitorUserId,
          invitorUserName
      );

      final serializedInvitationMessage = _send(
          invitationMessage.serializeWithContext(invitorContext, invitorUser.userSeed));


      // receive invite
      final deserializedInviteMessage = (await serializedInvitationMessage
          .deserialize(inviteeContext, null, _l10n()))
          .$1 as InviteMessage;

      inviteeContext.registerReceivedMessage(serializedInvitationMessage);

      print("playId: ${deserializedInviteMessage.playId}");
      print("playSize: ${deserializedInviteMessage.playSize}");
      print("playMode: ${deserializedInviteMessage.playMode}");
      print("playOpener: ${deserializedInviteMessage.playOpener}");
      print("userId: ${deserializedInviteMessage.invitorUserId}");
      print("invitorName: ${deserializedInviteMessage.invitorUserName}");

      expect(deserializedInviteMessage.playId, playId);
      expect(deserializedInviteMessage.playSize, playSize);
      expect(deserializedInviteMessage.playMode, playMode);
      expect(deserializedInviteMessage.playOpener, playOpener);
      expect(deserializedInviteMessage.invitorUserId, invitorUserId);
      expect(deserializedInviteMessage.invitorUserName,
          normalizeString(invitorUserName, maxNameLength));
      
    });
    
    
    test('Test accept invitation', () async {

      print("----- accept invite --------");

      // accept and respond to invite
      final playOpenerDecision = PlayOpener.Invitee;
      final move = Move.placed(GameChip(1), Coordinate(3, 5));
      
      final acceptInviteMessage = AcceptInviteMessage(
        playId,
        playSize,
        playOpenerDecision,
        inviteeUserId,
        inviteePlayerName,
        move,
      );

      final serializedAcceptInviteMessage = _send(acceptInviteMessage.serializeWithContext(inviteeContext, "seed"));


      // receive accept invite
      final deserializedAcceptInviteMessage = (await serializedAcceptInviteMessage.deserialize(invitorContext, null, _l10n())).$1 as AcceptInviteMessage;

      invitorContext.registerReceivedMessage(serializedAcceptInviteMessage);

      print("playId: ${deserializedAcceptInviteMessage.playId}");
      print("playOpener: ${deserializedAcceptInviteMessage.playOpenerDecision}");
      print("inviteeUserId: ${deserializedAcceptInviteMessage.inviteeUserId}");
      print("inviteeUserName: ${deserializedAcceptInviteMessage.inviteeUserName}");
      print("initialMove: ${deserializedAcceptInviteMessage.initialMove}");

      expect(deserializedAcceptInviteMessage.playId, playId);
      expect(deserializedAcceptInviteMessage.playOpenerDecision, playOpenerDecision);
      expect(deserializedAcceptInviteMessage.inviteeUserId, inviteeUserId);
      expect(deserializedAcceptInviteMessage.inviteeUserName, inviteePlayerName);
      expect(deserializedAcceptInviteMessage.initialMove, move);


    });

    test('Test first invitor move', () async {

      print("----- first invitor move --------");

      // first order move from invitor player
      final round = 1;
      final move = Move.movedForMessaging(Coordinate(3, 5), Coordinate(0, 5));

      final firstInvitorPlayerMoveMessage = MoveMessage(
        playId,
        playSize,
        round,
        move,
      );

      final serializedMoveMessage = _send(firstInvitorPlayerMoveMessage.serializeWithContext(invitorContext, "seed"));

      final deserializedMoveMessage = (await serializedMoveMessage.deserialize(inviteeContext, null, _l10n())).$1 as MoveMessage;

      inviteeContext.registerReceivedMessage(serializedMoveMessage);

      print("playId: ${deserializedMoveMessage.playId}");
      print("round: ${deserializedMoveMessage.round}");
      print("move: ${deserializedMoveMessage.move}");
      print("-------------");

      expect(deserializedMoveMessage.playId, playId);
      expect(deserializedMoveMessage.round, round);
      expect(deserializedMoveMessage.move, move);
    });
  });

  group("Test messaging with signing", () {

    final invitorContext = CommunicationContext();
    final invitorUserId = invitorUser.id;
    final invitorUserName = "Test.name,1234567890 abcdefghijklmnopqrstuvwxyz";

    final inviteeContext = CommunicationContext();
    final inviteeUserId = inviteeUser.id;
    final inviteePlayerName = "Remote opponent name";

    final playId = generateRandomString(playIdLength);
    final playSize = PlaySize.Size7x7;
    final playMode = PlayMode.HyleX;
    final playOpener = PlayOpener.Invitor;

    test('Test send invitation', () async {

      print("----- send signed invitation --------");


      // send invite
      final invitationMessage = InviteMessage(
          playId,
          playSize,
          playMode,
          playOpener,
          invitorUserId,
          invitorUserName
      );

      final serializedInvitationMessage = _send(
          invitationMessage.serializeWithContext(invitorContext, invitorUser.userSeed));

      await serializedInvitationMessage
          .signMessage(invitorUserId, invitorUser.userSeed);

      print("auth sig: ${serializedInvitationMessage.auth}");

      // receive invite
      final deserializedInviteMessage = (await serializedInvitationMessage
          .deserialize(inviteeContext, invitorUserId, _l10n()))
          .$1 as InviteMessage;

      inviteeContext.registerReceivedMessage(serializedInvitationMessage);

      expect(deserializedInviteMessage.playId, playId);
      expect(deserializedInviteMessage.playSize, playSize);
      expect(deserializedInviteMessage.playMode, playMode);
      expect(deserializedInviteMessage.playOpener, playOpener);
      expect(deserializedInviteMessage.invitorUserId, invitorUserId);
      expect(deserializedInviteMessage.invitorUserName,
          normalizeString(invitorUserName, maxNameLength));

    });

    test('Test accept invitation', () async {

      print("----- accept signed invite --------");

      // accept and respond to invite
      final playOpenerDecision = PlayOpener.Invitee;
      final move = Move.placed(GameChip(1), Coordinate(3, 5));

      final acceptInviteMessage = AcceptInviteMessage(
        playId,
        playSize,
        playOpenerDecision,
        inviteeUserId,
        inviteePlayerName,
        move,
      );

      final serializedAcceptInviteMessage = _send(acceptInviteMessage.serializeWithContext(inviteeContext, "seed"));

      await serializedAcceptInviteMessage
          .signMessage(inviteeUserId, inviteeUser.userSeed);

      print("auth sig: ${serializedAcceptInviteMessage.auth}");

      // receive accept invite
      final deserializedAcceptInviteMessage = (await serializedAcceptInviteMessage.deserialize(invitorContext, inviteeUserId, _l10n())).$1 as AcceptInviteMessage;

      invitorContext.registerReceivedMessage(serializedAcceptInviteMessage);

      expect(deserializedAcceptInviteMessage.playId, playId);
      expect(deserializedAcceptInviteMessage.playOpenerDecision, playOpenerDecision);
      expect(deserializedAcceptInviteMessage.inviteeUserId, inviteeUserId);
      expect(deserializedAcceptInviteMessage.inviteeUserName, inviteePlayerName);
      expect(deserializedAcceptInviteMessage.initialMove, move);


    });

  });

  group("Test messaging with signing", () {

    final invitorContext = CommunicationContext();
    final invitorUserId = invitorUser.id;
    final invitorUserName = "Test.name,1234567890 abcdefghijklmnopqrstuvwxyz";

    final inviteeContext = CommunicationContext();
    final inviteeUserId = inviteeUser.id;
    final inviteePlayerName = "Remote opponent name";

    final playId = generateRandomString(playIdLength);
    final playSize = PlaySize.Size7x7;
    final playMode = PlayMode.HyleX;
    final playOpener = PlayOpener.Invitor;

    test('Test send invitation', () async {

      print("----- send signed invitation --------");


      // send invite
      final invitationMessage = InviteMessage(
          playId,
          playSize,
          playMode,
          playOpener,
          invitorUserId,
          invitorUserName
      );

      final serializedInvitationMessage = _send(
          invitationMessage.serializeWithContext(invitorContext, invitorUser.userSeed));

      await serializedInvitationMessage
          .signMessage(invitorUserId, invitorUser.userSeed);

      print("auth sig: ${serializedInvitationMessage.auth}");

      // receive invite
      final deserializedInviteMessage = (await serializedInvitationMessage
          .deserialize(inviteeContext, invitorUserId, _l10n()))
          .$1 as InviteMessage;

      inviteeContext.registerReceivedMessage(serializedInvitationMessage);

      expect(deserializedInviteMessage.playId, playId);
      expect(deserializedInviteMessage.playSize, playSize);
      expect(deserializedInviteMessage.playMode, playMode);
      expect(deserializedInviteMessage.playOpener, playOpener);
      expect(deserializedInviteMessage.invitorUserId, invitorUserId);
      expect(deserializedInviteMessage.invitorUserName,
          normalizeString(invitorUserName, maxNameLength));

    });

    test('Test accept invitation', () async {

      print("----- accept signed invite --------");

      // accept and respond to invite
      final playOpenerDecision = PlayOpener.Invitee;
      final move = Move.placed(GameChip(1), Coordinate(3, 5));

      final acceptInviteMessage = AcceptInviteMessage(
        playId,
        playSize,
        playOpenerDecision,
        inviteeUserId,
        inviteePlayerName,
        move,
      );

      final serializedAcceptInviteMessage = _send(acceptInviteMessage.serializeWithContext(inviteeContext, "seed"));

      await serializedAcceptInviteMessage
          .signMessage(inviteeUserId, inviteeUser.userSeed);

      print("auth sig: ${serializedAcceptInviteMessage.auth}");

      // receive accept invite
      final deserializedAcceptInviteMessage = (await serializedAcceptInviteMessage.deserialize(invitorContext, inviteeUserId, _l10n())).$1 as AcceptInviteMessage;

      invitorContext.registerReceivedMessage(serializedAcceptInviteMessage);

      expect(deserializedAcceptInviteMessage.playId, playId);
      expect(deserializedAcceptInviteMessage.playOpenerDecision, playOpenerDecision);
      expect(deserializedAcceptInviteMessage.inviteeUserId, inviteeUserId);
      expect(deserializedAcceptInviteMessage.inviteeUserName, inviteePlayerName);
      expect(deserializedAcceptInviteMessage.initialMove, move);


    });

  });

  group("Test FullStateMessage", () {
    test('Nullable signature round-trip preserves exact URL-safe signature without padding', () {
      final buffer = BitBuffer();
      final writer = buffer.writer();
      writeNullableSignature(writer, null);
      writeNullableSignature(writer, "");
      writeNullableSignature(writer, "-ASYxKp5");
      writeNullableSignature(writer, "ab_cd-EF");

      final reader = buffer.reader();
      expect(readNullableSignature(reader), isNull);
      expect(readNullableSignature(reader), isNull);
      expect(readNullableSignature(reader), "-ASYxKp5");
      expect(readNullableSignature(reader), "ab_cd-EF");
    });

    test('HyleX mid-game restore (receiver turn & sender turn) reconnects signature chain', () async {
      final userA = User.forTesting("fullstate-user-A");
      userA.name = "Alice";
      final userB = User.forTesting("fullstate-user-B");
      userB.name = "Bob";
      await Future.wait([userA.awaitKeys(), userB.awaitKeys()]);

      // 1. A invites B (Invitor opens = A is Chaos, B is Order)
      final headerA = PlayHeader.multiPlayInvitor(PlaySize.Size5x5, PlayMode.HyleX, PlayOpener.Invitor);
      final inviteMsg = InviteMessage.fromHeaderAndUser(headerA, userA);
      final serInvite = inviteMsg.serializeWithContext(headerA.commContext, userA.userSeed);

      // B receives invite and accepts
      final comContextB = CommunicationContext();
      final (desInvite, errInvite) = await serInvite.deserialize(comContextB, null, _l10n());
      expect(errInvite, isNull);
      comContextB.registerReceivedMessage(serInvite);

      final headerB = PlayHeader.multiPlayInvitee(
          desInvite as InviteMessage, comContextB, PlayState.InvitationAccepted_WaitForOpponent);
      final acceptMsg = AcceptInviteMessage(
          headerB.playId, headerB.playSize, PlayOpener.Invitor, userB.id, userB.name, null);
      final serAccept = acceptMsg.serializeWithContext(headerB.commContext, userB.userSeed);

      // A receives accept
      final (_, errAccept) = await serAccept.deserialize(headerA.commContext, null, _l10n());
      expect(errAccept, isNull);
      headerA.commContext.registerReceivedMessage(serAccept);
      headerA.opponentId = userB.id;
      headerA.opponentName = userB.name;
      headerA.state = PlayState.RemoteOpponentAccepted_ReadyToMove;

      final playA = Play.newMultiPlay(headerA);

      // Round 1 before any moves: A shares FullState to B
      final preMoveFull = FullStateMessage(playA, userA).serialize(userA.userSeed);
      final (desPreMove, errPreMove) = await preMoveFull.deserialize(null, null, _l10n());
      expect(errPreMove, isNull);
      final restoredPreMoveB = (desPreMove as FullStateMessage).toRestoredPlayForReceiver();
      expect(restoredPreMoveB.header.state, PlayState.InvitationAccepted_WaitForOpponent);
      expect(restoredPreMoveB.header.actor, Actor.Invitee);
      expect(restoredPreMoveB.header.opponentId, userA.id);
      expect(restoredPreMoveB.header.opponentName, "Alice");

      // 2. A makes Move 1 (Chaos places chip 0 at 0,0) and sends MoveMessage
      final move1 = Move.placed(GameChip(0), Coordinate(0, 0));
      playA.applyStaleMove(move1);
      playA.commitMove();
      playA.nextPlayer();
      playA.waitForOpponent = true; // A -> WaitForOpponent
      final serMove1 = MoveMessage(headerA.playId, headerA.playSize, 1, move1)
          .serializeWithContext(headerA.commContext, userA.userSeed);
      expect(serMove1.signature, headerA.commContext.roundTripSignature);

      // 3. Suppose B lost their match! A sends signed FullStateMessage to B (B's turn)
      final serFullB = FullStateMessage(playA, userA).serialize(userA.userSeed);
      await serFullB.signMessage(userA.id, userA.userSeed);

      // Tampering with payload must fail Ed25519 verification even when remotePublicKey is null
      final tampered = SerializedMessage(serFullB.payload, "AAAAAAAA", serFullB.auth);
      final (_, tamperErr) = await tampered.deserialize(null, null, _l10n());
      expect(tamperErr, isNotNull);

      // Valid deserialization for B
      final (desFullMsg, fullErr) = await serFullB.deserialize(null, null, _l10n());
      expect(fullErr, isNull);
      final fullMsg = desFullMsg as FullStateMessage;
      expect(fullMsg.senderId, userA.id);
      expect(fullMsg.senderName, "Alice");
      expect(fullMsg.opponentId, userB.id);

      final restoredB = fullMsg.toRestoredPlayForReceiver();
      expect(restoredB.header.actor, Actor.Invitee);
      expect(restoredB.header.state, PlayState.ReadyToMove);
      expect(restoredB.header.opponentId, userA.id);
      expect(restoredB.header.opponentName, "Alice");
      expect(restoredB.currentRole, Role.Order);
      expect(restoredB.currentRound, 1);
      expect(restoredB.matrix.getChip(Coordinate(0, 0)), GameChip(0));
      expect(restoredB.journal.length, 1);

      // 4. B continues playing: B makes Move 2 (Order moves chip 0,0 -> 0,2) and sends to A
      final move2 = Move.moved(GameChip(0), Coordinate(0, 0), Coordinate(0, 2));
      restoredB.applyStaleMove(move2);
      restoredB.commitMove();
      restoredB.nextPlayer();
      restoredB.waitForOpponent = true;
      final serMove2 = MoveMessage(restoredB.header.playId, restoredB.header.playSize, 1, move2)
          .serializeWithContext(restoredB.header.commContext, userB.userSeed);

      // A validates Move 2 against A's existing commContext!
      final (desMove2, errMove2) = await serMove2.deserialize(headerA.commContext, userB.id, _l10n());
      expect(errMove2, isNull);
      expect((desMove2 as MoveMessage).move.to, Coordinate(0, 2));
      headerA.commContext.registerReceivedMessage(serMove2);
      playA.applyStaleMove(desMove2.move);
      playA.commitMove();
      playA.nextPlayer();
      playA.waitForOpponent = false; // A -> ReadyToMove

      // 5. Now it's A's turn (ReadyToMove). Suppose B loses match AGAIN and A sends FullState!
      final serFullB2 = FullStateMessage(playA, userA).serialize(userA.userSeed);
      final (desFullMsg2, fullErr2) = await serFullB2.deserialize(null, userA.id, _l10n());
      expect(fullErr2, isNull);
      final restoredB2 = (desFullMsg2 as FullStateMessage).toRestoredPlayForReceiver();
      expect(restoredB2.header.state, PlayState.WaitForOpponent);
      expect(restoredB2.currentRole, Role.Chaos);
      expect(restoredB2.currentRound, 2);
      expect(restoredB2.matrix.getChip(Coordinate(0, 2)), GameChip(0));

      // 6. A makes Move 3 (Chaos places chip 1 at 1,1) and sends to restoredB2
      final move3 = Move.placed(GameChip(1), Coordinate(1, 1));
      playA.applyStaleMove(move3);
      playA.commitMove();
      playA.nextPlayer();
      playA.waitForOpponent = true;
      final serMove3 = MoveMessage(headerA.playId, headerA.playSize, 2, move3)
          .serializeWithContext(headerA.commContext, userA.userSeed);

      // restoredB2 validates Move 3 seamlessly!
      final (desMove3, errMove3) = await serMove3.deserialize(restoredB2.header.commContext, userA.id, _l10n());
      expect(errMove3, isNull);
      expect((desMove3 as MoveMessage).move, move3);
    });

    test('Classic mode restore handles Game 1 end, post-swap boundary, and Game 2 replay', () async {
      final userA = User.forTesting("classic-user-A");
      userA.name = "Alice";
      final userB = User.forTesting("classic-user-B");
      userB.name = "Bob";
      await Future.wait([userA.awaitKeys(), userB.awaitKeys()]);

      final headerA = PlayHeader.multiPlayInvitor(PlaySize.Size2x2, PlayMode.Classic, PlayOpener.Invitor);
      headerA.opponentId = userB.id;
      headerA.opponentName = userB.name;
      headerA.forceState(PlayState.ReadyToMove);
      final playA = Play.newMultiPlay(headerA);

      // Play a complete 2x2 Classic Game 1 (4 placements, 3 skips; Chaos is A, Order is B)
      final game1Moves = [
        Move.placed(GameChip(0), Coordinate(0, 0)),
        Move.skipped(),
        Move.placed(GameChip(0), Coordinate(1, 0)),
        Move.skipped(),
        Move.placed(GameChip(1), Coordinate(0, 1)),
        Move.skipped(),
        Move.placed(GameChip(1), Coordinate(1, 1)),
      ];
      for (int i = 0; i < game1Moves.length; i++) {
        playA.applyStaleMove(game1Moves[i]);
        playA.commitMove();
        if (i < game1Moves.length - 1) {
          playA.nextPlayer();
        }
      }
      expect(playA.isFirstGameOverForClassicMode(), isTrue);
      final expectedGame1OrderPoints = playA.stats.getPoints(Role.Order);
      expect(expectedGame1OrderPoints, greaterThan(0));

      // Phase A: End of Game 1, not swapped yet (A waits for B to swap)
      playA.header.forceState(PlayState.FirstGameFinished_WaitForOpponent);
      playA.switchRole();
      playA.currentChip = null;

      final serAtEnd1 = FullStateMessage(playA, userA).serialize(userA.userSeed);
      final (desEnd1, errEnd1) = await serAtEnd1.deserialize(null, null, _l10n());
      expect(errEnd1, isNull);
      final restoredBEnd1 = (desEnd1 as FullStateMessage).toRestoredPlayForReceiver();
      expect(restoredBEnd1.header.state, PlayState.FirstGameFinished_ReadyToSwap);
      expect(restoredBEnd1.header.rolesSwapped, isFalse);
      expect(restoredBEnd1.isFirstGameOverForClassicMode(), isTrue);
      expect(restoredBEnd1.stats.getPoints(Role.Order), expectedGame1OrderPoints);

      // Phase B: B swaps to Game 2 (0 moves in Game 2 yet) and shares FullState to A
      restoredBEnd1.swapGameForClassicMode();
      expect(restoredBEnd1.header.rolesSwapped, isTrue);
      expect(restoredBEnd1.currentRole, Role.Chaos);
      expect(restoredBEnd1.currentRound, 1);

      final serPostSwap = FullStateMessage(restoredBEnd1, userB).serialize(userB.userSeed);
      final (desPostSwap, errPostSwap) = await serPostSwap.deserialize(null, null, _l10n());
      expect(errPostSwap, isNull);
      final restoredAPostSwap = (desPostSwap as FullStateMessage).toRestoredPlayForReceiver();
      expect(restoredAPostSwap.header.state, PlayState.WaitForOpponent);
      expect(restoredAPostSwap.header.rolesSwapped, isTrue);
      expect(restoredAPostSwap.header.playOpener, PlayOpener.Invitee);
      expect(restoredAPostSwap.classicModeFirstMatrix, isNotNull);
      expect(restoredAPostSwap.stats.classicModeFirstRoundOrderPoints, expectedGame1OrderPoints);
      expect(restoredAPostSwap.currentRole, Role.Chaos);
      expect(restoredAPostSwap.currentRound, 1);

      // Phase C: B makes 1st move of Game 2 and shares FullState to A
      final g2Move1 = Move.placed(GameChip(0), Coordinate(0, 0));
      restoredBEnd1.applyStaleMove(g2Move1);
      restoredBEnd1.commitMove();
      restoredBEnd1.nextPlayer();
      restoredBEnd1.waitForOpponent = true;

      final serGame2 = FullStateMessage(restoredBEnd1, userB).serialize(userB.userSeed);
      final (desGame2, errGame2) = await serGame2.deserialize(null, null, _l10n());
      expect(errGame2, isNull);
      final restoredAGame2 = (desGame2 as FullStateMessage).toRestoredPlayForReceiver();
      expect(restoredAGame2.header.state, PlayState.ReadyToMove);
      expect(restoredAGame2.header.rolesSwapped, isTrue);
      expect(restoredAGame2.header.playOpener, PlayOpener.Invitee);
      expect(restoredAGame2.currentRole, Role.Order);
      expect(restoredAGame2.currentRound, 1);
      expect(restoredAGame2.matrix.getChip(Coordinate(0, 0)), GameChip(0));
      expect(restoredAGame2.classicModeFirstMatrix, isNotNull);
      expect(restoredAGame2.stats.classicModeFirstRoundOrderPoints, expectedGame1OrderPoints);
      expect(restoredAGame2.journal.length, game1Moves.length + 1);
    });

    test('13x13 Classic journal > 512 moves round-trips cleanly', () async {
      final userA = User.forTesting("big-journal-A");
      userA.name = "Alice";
      final userB = User.forTesting("big-journal-B");
      await Future.wait([userA.awaitKeys(), userB.awaitKeys()]);

      final bigMoves = List<Move>.generate(600, (i) {
        if (i.isEven) {
          final cell = (i ~/ 2) % 169;
          return Move.placed(GameChip(cell % 13), Coordinate(cell % 13, cell ~/ 13));
        }
        return Move.skipped();
      });

      final msg = FullStateMessage.raw(
        playId: "AbCdEfGh",
        playSize: PlaySize.Size13x13,
        playMode: PlayMode.Classic,
        playOpener: PlayOpener.Invitee,
        senderId: userA.id,
        senderName: userA.name,
        opponentId: userB.id,
        opponentName: "Bob",
        senderState: PlayState.WaitForOpponent,
        senderActor: Actor.Invitor,
        rolesSwapped: true,
        moves: bigMoves,
        senderPreSignature: "preSig-1",
        senderRoundTripSignature: "rndSig_2",
      );

      final serialized = msg.serialize(userA.userSeed);
      final (deserialized, err) = await serialized.deserialize(null, null, _l10n());
      expect(err, isNull);
      final parsed = deserialized as FullStateMessage;
      expect(parsed.moves.length, 600);
      expect(parsed.moves.first, bigMoves.first);
      expect(parsed.moves.last, bigMoves.last);
      expect(parsed.opponentName, "Bob");
      expect(parsed.senderPreSignature, "preSig-1");
      expect(parsed.senderRoundTripSignature, "rndSig_2");
    });

    test('Sender can self-restore own signed FullStateMessage and continue signature chain', () async {
      final userA = User.forTesting("self-restore-A");
      userA.name = "Alice";
      final userB = User.forTesting("self-restore-B");
      userB.name = "Bob";
      await Future.wait([userA.awaitKeys(), userB.awaitKeys()]);

      // Setup A (Invitor, Chaos) and B (Invitee, Order)
      final headerA = PlayHeader.multiPlayInvitor(PlaySize.Size5x5, PlayMode.HyleX, PlayOpener.Invitor);
      final serInvite = InviteMessage.fromHeaderAndUser(headerA, userA)
          .serializeWithContext(headerA.commContext, userA.userSeed);

      final comContextB = CommunicationContext();
      final (desInvite, _) = await serInvite.deserialize(comContextB, null, _l10n());
      comContextB.registerReceivedMessage(serInvite);

      final headerB = PlayHeader.multiPlayInvitee(
          desInvite as InviteMessage, comContextB, PlayState.InvitationAccepted_WaitForOpponent);
      final serAccept = AcceptInviteMessage(
          headerB.playId, headerB.playSize, PlayOpener.Invitor, userB.id, userB.name, null)
          .serializeWithContext(headerB.commContext, userB.userSeed);

      await serAccept.deserialize(headerA.commContext, null, _l10n());
      headerA.commContext.registerReceivedMessage(serAccept);
      headerA.opponentId = userB.id;
      headerA.opponentName = userB.name;
      headerA.state = PlayState.RemoteOpponentAccepted_ReadyToMove;

      final playA = Play.newMultiPlay(headerA);
      final playB = Play.newMultiPlay(headerB);

      // A makes Move 1 (Chaos) and sends to B
      final move1 = Move.placed(GameChip(0), Coordinate(0, 0));
      playA.applyStaleMove(move1);
      playA.commitMove();
      playA.nextPlayer();
      playA.waitForOpponent = true;
      final serMove1 = MoveMessage(headerA.playId, headerA.playSize, 1, move1)
          .serializeWithContext(headerA.commContext, userA.userSeed);

      // B receives Move 1
      final (desMove1, err1) = await serMove1.deserialize(headerB.commContext, userA.id, _l10n());
      expect(err1, isNull);
      headerB.commContext.registerReceivedMessage(serMove1);
      playB.applyStaleMove((desMove1 as MoveMessage).move);
      playB.commitMove();
      playB.nextPlayer();
      playB.waitForOpponent = false;

      // Case 1: A shares signed FullState while waiting for B (WaitForOpponent), then A self-restores!
      final serFullWait = FullStateMessage(playA, userA).serialize(userA.userSeed);
      await serFullWait.signMessage(userA.id, userA.userSeed);

      final (desFullWait, errWait) = await serFullWait.deserialize(null, null, _l10n());
      expect(errWait, isNull);
      final restoredAWait = (desFullWait as FullStateMessage).toRestoredPlayForSender();
      expect(restoredAWait.header.actor, Actor.Invitor);
      expect(restoredAWait.header.state, PlayState.WaitForOpponent);
      expect(restoredAWait.header.opponentId, userB.id);
      expect(restoredAWait.header.opponentName, "Bob");
      expect(restoredAWait.currentRole, Role.Order);
      expect(restoredAWait.matrix.getChip(Coordinate(0, 0)), GameChip(0));

      // B makes Move 2 and sends to self-restored A -> validates cleanly!
      final move2 = Move.moved(GameChip(0), Coordinate(0, 0), Coordinate(0, 2));
      playB.applyStaleMove(move2);
      playB.commitMove();
      playB.nextPlayer();
      playB.waitForOpponent = true;
      final serMove2 = MoveMessage(headerB.playId, headerB.playSize, 1, move2)
          .serializeWithContext(headerB.commContext, userB.userSeed);

      final (desMove2, err2) = await serMove2.deserialize(restoredAWait.header.commContext, userB.id, _l10n());
      expect(err2, isNull);
      restoredAWait.header.commContext.registerReceivedMessage(serMove2);
      restoredAWait.applyStaleMove((desMove2 as MoveMessage).move);
      restoredAWait.commitMove();
      restoredAWait.nextPlayer();
      restoredAWait.waitForOpponent = false; // A -> ReadyToMove

      // Case 2: A shares signed FullState when it's A's turn (ReadyToMove), then A self-restores!
      final serFullReady = FullStateMessage(restoredAWait, userA).serialize(userA.userSeed);
      await serFullReady.signMessage(userA.id, userA.userSeed);

      final (desFullReady, errReady) = await serFullReady.deserialize(null, null, _l10n());
      expect(errReady, isNull);
      final restoredAReady = (desFullReady as FullStateMessage).toRestoredPlayForSender();
      expect(restoredAReady.header.actor, Actor.Invitor);
      expect(restoredAReady.header.state, PlayState.ReadyToMove);
      expect(restoredAReady.currentRole, Role.Chaos);
      expect(restoredAReady.currentRound, 2);
      expect(restoredAReady.currentChip, isNotNull);

      // Self-restored A makes Move 3 and sends to B -> B validates cleanly!
      final move3 = Move.placed(restoredAReady.currentChip!, Coordinate(1, 1));
      restoredAReady.applyStaleMove(move3);
      restoredAReady.commitMove();
      restoredAReady.nextPlayer();
      restoredAReady.waitForOpponent = true;
      final serMove3 = MoveMessage(restoredAReady.header.playId, restoredAReady.header.playSize, 2, move3)
          .serializeWithContext(restoredAReady.header.commContext, userA.userSeed);

      final (desMove3, err3) = await serMove3.deserialize(headerB.commContext, userA.id, _l10n());
      expect(err3, isNull);
      expect((desMove3 as MoveMessage).move, move3);
    });
  });

  group("Test utils", () {
    test('Test URL extract', () {
      expect(extractAppLinkFromString("https://hx.jepfa.de"), null);
      expect(extractAppLinkFromString("https://hx.jepfa.de/d/"), null);
      expect(extractAppLinkFromString("https://hx.jepfa.de/e/abc/def"), null);
      expect(extractAppLinkFromString("https://hx.jepfa.de/d/abc/def"), Uri.parse("https://hx.jepfa.de/d/abc/def"));
      expect(extractAppLinkFromString("https://hx.jepfa.de/d/abc/def/"), Uri.parse("https://hx.jepfa.de/d/abc/def"));
      expect(extractAppLinkFromString("bla bla https://hx.jepfa.de/d/abc/def/ bla bla"), Uri.parse("https://hx.jepfa.de/d/abc/def"));
      expect(extractAppLinkFromString("bla bla https://hx.jepfa.de/d/abc/def/xyz bla bla"), Uri.parse("https://hx.jepfa.de/d/abc/def/xyz"));
      expect(extractAppLinkFromString("bla bla https://hx.jepfa.de/d/abc/def/xyz/ bla bla"), Uri.parse("https://hx.jepfa.de/d/abc/def/xyz"));
    });

    test('Test SerializedMessage from URL', () {
      expect(SerializedMessage.fromString("https://hx.jepfa.de"), null);
      expect(SerializedMessage.fromString("https://hx.jepfa.de/d/payload/chainSignature"), SerializedMessage("payload", "chainSignature"));
      expect(SerializedMessage.fromString("https://hx.jepfa.de/d/payload/chainSignature/authSigh"), SerializedMessage("payload", "chainSignature", "authSig"));
     });
  });
}

AppLocalizations _l10n() {
  return AppLocalizationsEn();
}





SerializedMessage _send(SerializedMessage message) {
  print("|");
  print("|");
  print("payload = ${message.payload}");
  print("signature = ${message.signature}");
  print("url = ${message.toUrl()}");
  print("|");
  print("|");
  print("|");
  print("V");

  return message;
}

