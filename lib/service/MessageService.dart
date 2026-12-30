
import 'package:flutter/material.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:hyle_x/app.dart';
import 'package:hyle_x/model/common.dart';
import 'package:hyle_x/service/PreferenceService.dart';
import 'package:hyle_x/service/StorageService.dart';
import 'package:language_code/language_code.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_localizations.dart';
import '../model/messaging.dart';
import '../model/move.dart';
import '../model/play.dart';
import '../model/user.dart';
import '../ui/dialogs.dart';
import '../ui/pages/multi_player_matches.dart';
import '../ui/ui_utils.dart';


class MessageService {

  static final MessageService _service = MessageService._internal();
  static bool enableMocking = false;


  factory MessageService() {
    return _service;
  }

  MessageService._internal() {}


  Future<void> sendCurrentPlayState(
      PlayHeader playHeader,
      User user,
      BuildContext Function()? contextProvider,
      bool showAllOptions) async {
    if (!playHeader.isStateShareable()) {
      // cannot send this state
      print("It is not possible to send a message for state ${playHeader.state}");
      return;
    }

    if (enableMocking) {
      print("sendState ${playHeader.state}");
      return;
    }


    switch (playHeader.state) {
      case PlayState.RemoteOpponentInvited: {
        await sendRemoteOpponentInvitation(playHeader, user, contextProvider, showAllOptions: showAllOptions);
        break;
      }

      case PlayState.InvitationAccepted_WaitForOpponent: {
        final play = await StorageService().loadMultiPlayFromHeader(playHeader);
        final lastMove = play?.lastMoveFromJournal;
        await sendInvitationAccepted(playHeader, user, lastMove, contextProvider, showAllOptions: showAllOptions);
        break;
      }
      case PlayState.InvitationRejected: {
        await sendInvitationRejected(playHeader, user, contextProvider, showAllOptions: showAllOptions);
        break;
      }
      case PlayState.Lost:
      case PlayState.Won:
      case PlayState.FirstGameFinished_WaitForOpponent:
      case PlayState.WaitForOpponent: {
        if (playHeader.rolesSwapped != true // don't do this if roles swapped
            && playHeader.actor == Actor.Invitee
            && playHeader.currentRound == 1) {
          final play = await StorageService().loadMultiPlayFromHeader(playHeader);
          final lastMove = play?.lastMoveFromJournal;
          await sendInvitationAccepted(playHeader, user, lastMove, contextProvider, showAllOptions: showAllOptions);
        }
        else {
          final play = await StorageService().loadMultiPlayFromHeader(playHeader);
          await sendMove(playHeader, user, play!.lastMoveFromJournal!, contextProvider, showAllOptions: showAllOptions);
        }
        break;
      }
      case PlayState.Resigned: {
        await sendResignation(playHeader, user, contextProvider, showAllOptions: showAllOptions);
        break;
      }
      case PlayState.InvitationAccepted_ReadyToMove:
      case PlayState.ReadyToMove:
      case PlayState.FirstGameFinished_ReadyToSwap:
      case PlayState.InvitationPending:
      case PlayState.RemoteOpponentAccepted_ReadyToMove:
      case PlayState.OpponentResigned:
      case PlayState.Closed:
      case PlayState.Initialised: {
        debugPrint("nothing to send for ${playHeader.state}, take action instead!");
      }

    }
  }


  Future<SerializedMessage> sendRemoteOpponentInvitation(
      PlayHeader header,
      User user,
      BuildContext Function()? contextProvider,
      {
        bool saveState = true, 
        bool share = true,
        bool showAllOptions = false,
        bool showPlayCreatedMessage = false,
      }) {


    final inviteMessage = InviteMessage.fromHeaderAndUser(header, user);
    final serializedMessage = inviteMessage.serializeWithContext(header.commContext, user.userSeed);

    return _saveAndShare(
        serializedMessage, 
        header,
        user,
        (l10n) {
          final playModeSuffix = header.playMode == PlayMode.Classic
              ? ", ${PlayMode.Classic.getName(l10n)}"
              : "";
          return user.name.isEmpty
              ? l10n.messaging_inviteMessageWithoutName(header.dimension, playModeSuffix)
              : l10n.messaging_inviteMessage(header.dimension, user.name, playModeSuffix);
        },
        contextProvider,
        saveState, 
        share,
        showAllOptions,
        showPlayCreatedMessage: showPlayCreatedMessage,
    );
  }


  Future<SerializedMessage> sendInvitationAccepted(
      PlayHeader header,
      User user,
      Move? initialMove,
      BuildContext Function()? contextProvider,
      {
        bool saveState = true,
        bool share = true,
        bool showAllOptions = false,
        bool showPlayCreatedMessage = false
      }) {
    final playOpener = header.playOpener;
    if (playOpener == null  || playOpener == PlayOpener.InviteeChooses) {
      throw Exception("No playOpener decision");
    }
    final acceptMessage = AcceptInviteMessage(
        header.playId,
        header.playSize,
        playOpener,
        user.id,
        user.name,
        initialMove
    );

    final serializedMessage = acceptMessage.serializeWithContext(header.commContext, user.userSeed);

    final localUserRole = header.actor.getActorRoleFor(playOpener);
    final remoteUserRole = localUserRole?.opponentRole;
    
    return _saveAndShare(
        serializedMessage,
        header,
        user,
        (l10n) => l10n.messaging_acceptInvitation(remoteUserRole?.name??"?", localUserRole?.name??"?"),
        contextProvider,
        saveState,
        share,
        showAllOptions,
        showPlayCreatedMessage: showPlayCreatedMessage,
        round: initialMove != null && playOpener == PlayOpener.Invitee ? 1 : null
    );
  }

  
  Future<SerializedMessage> sendInvitationRejected(
      PlayHeader header,
      User user,
      BuildContext Function()? contextProvider,
      {
        bool saveState = true,
        bool share = true,
        bool showAllOptions = false,
      }) {
    final rejectMessage = RejectInviteMessage(
        header.playId,
        header.playSize,
        user.id);
    final serializedMessage = rejectMessage.serializeWithContext(header.commContext, user.userSeed);

    return _saveAndShare(
        serializedMessage,
        header,
        user,
        (l10n) => l10n.messaging_rejectInvitation,
        contextProvider,
        saveState,
        share,
        showAllOptions,
    );
  }

  Future<SerializedMessage> sendMove(
      PlayHeader header,
      User user,
      Move move,
      BuildContext Function()? contextProvider,
      {
        bool saveState = true,
        bool share = true,
        bool showAllOptions = false,
      }) async {
    final round = await _getRoundForState(header);
    final moveMessage = MoveMessage(
        header.playId,
        header.playSize,
        round,
        move);
    final serializedMessage = moveMessage.serializeWithContext(header.commContext, user.userSeed);


    return _saveAndShare(
        serializedMessage,
        header,
        user,
        (l10n) {
          final role = header.getLocalRoleForMultiPlay()?.name ?? "?";
          switch (header.state) {
            case PlayState.Won:
              return l10n.messaging_lastMoveWon(role);
            case PlayState.Lost:
              return l10n.messaging_lastMoveLost(role);
            case PlayState.FirstGameFinished_WaitForOpponent:
              return l10n.messaging_lastMoveFirstGame(role);
            default:
              return l10n.messaging_nextMove(role, round);
          }
        },
        contextProvider,
        saveState,
        share,
        showAllOptions,
        round: round
    );
  }

  Future<SerializedMessage> sendResignation(
      PlayHeader header,
      User user,
      BuildContext Function()? contextProvider,
      {
        bool saveState = true,
        bool share = true,
        bool showAllOptions = false,
      }) async {
    final round = await _getRoundForState(header);

    final resignationMessage = ResignMessage(
        header.playId,
        header.playSize,
        round);
    final serializedMessage = resignationMessage.serializeWithContext(header.commContext, user.userSeed);

    return _saveAndShare(
        serializedMessage,
        header,
        user,
        (l10n) =>  l10n.messaging_resign(round),
        contextProvider,
        saveState,
        share,
        showAllOptions,
        round: round
    );
  }

  Future<SerializedMessage> sendFullStateMessage(
      Play play,
      User user,
      BuildContext Function()? contextProvider,
      {
        bool saveState = false,
        bool share = true,
        bool showAllOptions = false,
      }) {

    final fullMessage = FullStateMessage(play, user);
    final serializedMessage = fullMessage.serialize(user.userSeed);

    return _saveAndShare(
        serializedMessage,
        play.header,
        user,
        (l10n) {
          final playModeSuffix = play.header.playMode == PlayMode.Classic
              ? ", ${PlayMode.Classic.getName(l10n)}"
              : "";
          final nextPlayer = play.currentPlayer == PlayerType.LocalUser
              ? l10n.dialog_whoToStartMe
              : l10n.player_localUser;
          return user.name.isEmpty
              ? l10n.messaging_fullStateMessageWithoutName(
                  play.header.dimension, nextPlayer, playModeSuffix, play.currentRound)
              : l10n.messaging_fullStateMessage(
                  play.header.dimension, user.name, nextPlayer, playModeSuffix, play.currentRound);
        },
        contextProvider,
        saveState,
        share,
        showAllOptions,
        round: play.currentRound,
    );
  }

  void _share(
      PlayHeader header,
      User user,
      SerializedMessage serializedMessage,
      String Function(AppLocalizations) getText,
      BuildContext rootContext,
      bool saveState,
      bool showAllOptions,
      bool showPlayCreatedMessage,
      int? round
      ) {

    final l10n = AppLocalizations.of(rootContext)!;

    if (!showAllOptions && header.props[HeaderProps.rememberMessageSending] == "as_message") {
      _shareAsMessage(rootContext, serializedMessage, getText, header, round, user, showPlayCreatedMessage, l10n);
    }
    else if (!showAllOptions && header.props[HeaderProps.rememberMessageSending] == "as_qr_code") {
      _shareAsQrCode(rootContext, serializedMessage, header, round, user, showPlayCreatedMessage);
    }
    else {
    
      showModalBottomSheet(
        context: rootContext,

        builder: (BuildContext bottomSheetContext) {

          bool remember = false;
          bool signMessages = header.props[HeaderProps.signMessages] == true;
          String _messageLanguage = header.props[HeaderProps.messageLanguage] ?? Localizations.localeOf(bottomSheetContext).languageCode;

          return SafeArea(
            child: FutureBuilder(
              future: PreferenceService().getBool(PreferenceService.PREF_SEND_MESSAGE_IN_DIFFERENT_LANGUAGES),
              builder: (futureContext, asyncSnapshot) {
                return StatefulBuilder(
                  builder: (BuildContext statefulBuilderContext, setState) {

                    final showLanguages = asyncSnapshot.data??false;

                    final deviceLangCode = LanguageCode.code;

                    var languagePopupMenuItems = <PopupMenuItem<String>>[];
                    if (showLanguages) {
                      languagePopupMenuItems = AppLocalizations.supportedLocales
                          .map((locale) => LanguageCodes.fromLocale(locale))
                          .map((langCode) => PopupMenuItem<String>(
                        value: langCode.locale.languageCode,
                        child: Text((_messageLanguage == langCode.code ? "✓ " : "  ") +
                            (deviceLangCode.locale.languageCode == langCode.code ? "* ": "") +
                            l10n.messaging_sendYourMoveAsMessageInLanguage(langCode.code.toUpperCase()) + " (" + langCode.nativeName + ")",
                        style: TextStyle(fontWeight: (_messageLanguage == langCode.code ? FontWeight.bold: null))),
                      ))
                          .toList();
                    }


                    return Container(
                      height: 350,
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          mainAxisSize: MainAxisSize.max,
                          spacing: 5,
                          children: [
                            Text("[${header.getReadablePlayId()}]"),
                            Text(l10n.messaging_sendYourMove),
                            showLanguages ? buildFilledButtonWithDropDown(
                                statefulBuilderContext,
                                Icons.near_me,
                                l10n.messaging_sendYourMoveAsMessage,
                                _messageLanguage,
                                () async {
                                  header.props[HeaderProps.rememberMessageSending] = remember ? "as_message" : "";
                                  header.props[HeaderProps.signMessages] = signMessages;
                                  if (saveState) {
                                    await StorageService().saveMultiPlayHeader(header);
                                  }

                                  Navigator.of(statefulBuilderContext).pop("as_message");
                                  _shareAsMessage(rootContext, serializedMessage, getText, header, round, user, showPlayCreatedMessage, l10n);
                                },
                                languagePopupMenuItems,
                                (popupId) {
                                  setState(() => _messageLanguage = popupId);
                                  if (header.props[HeaderProps.messageLanguage] != _messageLanguage) {
                                    header.props[HeaderProps.messageLanguage] = _messageLanguage;
                                    StorageService().saveMultiPlayHeader(header);
                                  }
                                },
                              )
                              : buildFilledButton(
                              statefulBuilderContext,
                              Icons.near_me,
                              l10n.messaging_sendYourMoveAsMessage,
                              () async {
                                header.props[HeaderProps.rememberMessageSending] = remember ? "as_message" : "";
                                header.props[HeaderProps.signMessages] = signMessages;
                                if (saveState) {
                                  await StorageService().saveMultiPlayHeader(header);
                                }

                                Navigator.of(statefulBuilderContext).pop("as_message");
                                _shareAsMessage(rootContext, serializedMessage, getText, header, round, user, showPlayCreatedMessage, l10n);
                              },
                            ),


                            buildFilledButton(
                                statefulBuilderContext,
                                Icons.qr_code_2,
                                l10n.messaging_sendYourMoveAsQrCode,
                                    () async {
                                      header.props[HeaderProps.rememberMessageSending] = remember ? "as_qr_code" : "";
                                      header.props[HeaderProps.signMessages] = signMessages;

                                      if (saveState) {
                                        await StorageService().saveMultiPlayHeader(header);
                                      }
                                      Navigator.of(statefulBuilderContext).pop("as_qr_code");
                                      _shareAsQrCode(rootContext, serializedMessage, header, round, user, showPlayCreatedMessage);

                                }),
                            CheckboxListTile(
                                title: Text(l10n.messaging_rememberDecision),
                                value: remember,
                                dense: true,
                                checkboxShape: RoundedRectangleBorder(borderRadius: BorderRadiusGeometry.all(Radius.elliptical(10, 20))),
                                onChanged: (value) {
                                  setState(() {
                                    if (value != null) {
                                      remember = value;
                                    }
                                  });
                                }),
                            if (PreferenceService().signMessages == SignMessages.OnDemand)
                              CheckboxListTile(
                                  title: Text(l10n.messaging_signMessages),
                                  value: signMessages,
                                  dense: true,
                                  checkboxShape: RoundedRectangleBorder(borderRadius: BorderRadiusGeometry.all(Radius.elliptical(10, 20))),
                                  onChanged: (value) {
                                    setState(() {
                                      if (value != null) {
                                        signMessages = value;
                                      }
                                    });
                                  })
                          ],
                        )
                      ),
                    );
                  },
                );
              }
            ),
          );


        },
      ).then((performedAction) {
        if (showPlayCreatedMessage && performedAction == null && rootContext.mounted && ModalRoute.of(rootContext)?.isCurrent == true) {
          showPlayCreatedDialog(rootContext, user, header, l10n);
        }
      });

    }

  }

  void showPlayCreatedDialog(BuildContext context, User user, PlayHeader header, AppLocalizations l10n) {
    showMessageWithJumpOption(null, l10n.dialog_matchCreated(header.getReadablePlayId()), l10n, header, context, user);

  }
  

  void showMessageWithJumpOption(IconData? icon, String text, AppLocalizations l10n, PlayHeader header, BuildContext context, User user) {
    showChoiceDialog(text,
        icon: icon,
        firstString: l10n.dialog_goToMatch,
        firstHandler: () {
          openMultiPlayerMatches(context, user, header.playId);
        },
        secondString: l10n.close,
        secondHandler: () {});
  }
  
  Future<void> _signMessageIfNeeded(SerializedMessage serializedMessage, PlayHeader header, User user) async {
    if (PreferenceService().signMessages == SignMessages.Never) {
      return;
    }
    if (PreferenceService().signMessages == SignMessages.Always
        || header.props[HeaderProps.signMessages] == true) {
      await serializedMessage.signMessage(user.id, user.userSeed);
    }
  }

  void _shareAsQrCode(
      BuildContext context,
      SerializedMessage message,
      PlayHeader playHeader,
      int? round,
      User user,
      bool showPlayCreatedMessage,
      ) {

    final l10n = AppLocalizations.of(context)!;
    final roundIndicator = round != null ? "-(r$round)" : "";

    _signMessageIfNeeded(message, playHeader, user).then((_) {
      SmartDialog.show(builder: (dialogContext) {
        return buildSmartDialogContainer(
          dialogContext,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              Text("[${playHeader.getReadablePlayId()}]$roundIndicator", style: TextStyle(color: Colors.white)),
              Text(playHeader.opponentName != null
                  ? l10n.messaging_scanQrCodeFromOpponentWithName(playHeader.opponentName??"?")
                  : l10n.messaging_scanQrCodeFromOpponent, style: TextStyle(color: Colors.white)),
              QrImageView(
                data: message.toUrl(),
                version: QrVersions.auto,
                backgroundColor: Colors.white,
                size: 250.0,
              )
            ],
          ),
        );
      })
      .then((_) {
        if (showPlayCreatedMessage && context.mounted && ModalRoute.of(context)?.isCurrent == true) {
          showPlayCreatedDialog(context, user, playHeader, l10n);
        }
      });
    });
    
  }

  void _shareAsMessage(
      BuildContext context,
      SerializedMessage serializedMessage,
      String Function(AppLocalizations) getText,
      PlayHeader playHeader,
      int? round,
      User user,
      bool showPlayCreatedMessage,
      AppLocalizations l10n,
      ) {

    _signMessageIfNeeded(serializedMessage, playHeader, user).then((_) async {
      final overwriteLanguages = await PreferenceService().getBool(PreferenceService.PREF_SEND_MESSAGE_IN_DIFFERENT_LANGUAGES)??false;
      final language = overwriteLanguages
          ? playHeader.props[HeaderProps.messageLanguage] ?? Localizations.localeOf(context).languageCode
          : Localizations.localeOf(context).languageCode;
      final locale = Locale(language);
      final l10nForMessage = await AppLocalizations.delegate.load(locale);
      final text = getText(l10nForMessage);
      final roundIndicator = round != null ? "-(r$round)" : "";
      final shareMessage = '[${playHeader.getReadablePlayId()}]$roundIndicator $text\n${serializedMessage.toUrl()}';

      SharePlus.instance.share(
          ShareParams(text: shareMessage, subject: '$APP_NAME interaction'))
          .then((_) {
        if (showPlayCreatedMessage && context.mounted && ModalRoute.of(context)?.isCurrent == true) {
          showPlayCreatedDialog(context, user, playHeader, l10n);
        }
      });
    });
    
  }


  Future<SerializedMessage> _saveAndShare(
      SerializedMessage serializedMessage,
      PlayHeader header,
      User user,
      String Function(AppLocalizations) getText,
      BuildContext Function()? contextProvider,
      bool saveState,
      bool share,
      bool showAllOptions, {
        bool showPlayCreatedMessage = false,
        int? round,
      }) async {
    
    if (enableMocking) {
      print("send ${serializedMessage.toUrl()}");
      return serializedMessage;
    }

    if (saveState) {
      await StorageService().saveMultiPlayHeader(header);
    }

    debugPrint(" >>>>>>> ${serializedMessage.toUrl()}");
    if (share && contextProvider != null) {
      _share(header, user, serializedMessage, getText, contextProvider(),
          saveState, showAllOptions, showPlayCreatedMessage, round);
    }
    return serializedMessage;
  }

  Future<int> _getRoundForState(PlayHeader header) async {
    final play = await StorageService().loadMultiPlayFromHeader(header);
    if (play == null) {
      return 0;
    }
    final currentRole = play.currentRole;
    final currentRound = header.currentRound;
    // transition from Order to Chaos increased the round (only for non-final states)
    return !header.state.isFinal &&
            !play.isGameOver() &&
            currentRole == Role.Chaos &&
            currentRound > 1
        ? currentRound - 1
        : currentRound;
  }

}



