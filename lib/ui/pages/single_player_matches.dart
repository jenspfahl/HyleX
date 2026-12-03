import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:hyle_x/service/PreferenceService.dart';
import 'package:hyle_x/service/StorageService.dart';
import 'package:hyle_x/ui/pages/start_page.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../l10n/app_localizations.dart';
import '../../model/common.dart';
import '../../model/play.dart';
import '../../model/user.dart';
import '../../utils/dates.dart';
import '../dialogs.dart';
import 'game_ground.dart';


GlobalKey<SinglePlayerMatchesState> globalSinglePlayerMatchesKey = GlobalKey();

enum SortOrder {BY_CREATED_AT, BY_LATEST}



class SinglePlayerMatches extends StatefulWidget {

  final User user;
  final String? scrollToPlayId;

  SinglePlayerMatches(this.user, {
    super.key,
    this.scrollToPlayId = null,
  });

  @override
  State<SinglePlayerMatches> createState() => SinglePlayerMatchesState();
}

class SinglePlayerMatchesState extends State<SinglePlayerMatches> {

  late SortOrder _sortOrder;


  final _listScrollController = ItemScrollController();
  String? _scrollToPlayId = null;
  String? _highlightPlayId = null;
  
  


  @override
  void initState() {
    super.initState();

    _scrollToPlayId = widget.scrollToPlayId;
    _highlightPlayId = _scrollToPlayId;

    _sortOrder = SortOrder.BY_CREATED_AT;
    PreferenceService().getInt(PreferenceService.PREF_SINGLE_PLAY_SORT_ORDER)
        .then((value) {
          if (value != null) {
            setState(() => _sortOrder = SortOrder.values.firstWhere((p) => p.index == value));
          }
    });

  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;


    return Scaffold(
        appBar: AppBar(
          title: Text(l10n.singlePlayList_title),
          actions: [
            IconButton(
                icon: const Icon(Icons.sort),
                onPressed: () {
                  showChoiceDialog(l10n.singlePlayList_sortBy + ":",
                      width: 350,
                      height: 300,
                      firstString: l10n.singlePlayList_sortByCreatedAtTitle,
                      firstDescriptionString: l10n.singlePlayList_sortByCreatedAtDesc,
                      firstHandler: () => _triggerSort(SortOrder.BY_CREATED_AT),
                      secondString: l10n.singlePlayList_sortByRecentlyPlayedTitle,
                      secondDescriptionString: l10n.singlePlayList_sortByRecentlyPlayedDesc,
                      secondHandler: () => _triggerSort(SortOrder.BY_LATEST),
                    highlightButtonIndex:  _sortOrder == SortOrder.BY_CREATED_AT ? 0: 1
                  );
                }),
          ],
        ),
        body: SafeArea(
          child: FutureBuilder<List<PlayHeader>>(
              future: StorageService().loadAllSinglePlayHeaders(),
              builder: (BuildContext context,
                  AsyncSnapshot<List<PlayHeader>> snapshot) {
                if (snapshot.hasData && snapshot.data!.isNotEmpty) {
                  final sorted = _sort(snapshot.data!);
                  return _buildList(sorted);
                }
                else if (snapshot.hasError) {
                  print("loading error: ${snapshot.error}");
                  return Center(child: Text("${l10n.singlePlayList_errorDuringLoading}\n${snapshot.error}"));
                }
                else {
                  return Center(child: Text(l10n.singlePlayList_nothingFound));
                }
              }),
        )
    );

  }

  Widget _buildList(List<PlayHeader> items) {
    return Container(
      color: Theme
          .of(context)
          .colorScheme
          .surface,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: ScrollablePositionedList.builder(
            itemScrollController: _listScrollController,
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return _buildPlayLine(item);
            }),
      ),
    );
  }


  Widget _buildPlayLine(PlayHeader playHeader) {
    final l10n = AppLocalizations.of(context)!;
    final currentLocale = Localizations.localeOf(context);
    final languageCode = currentLocale.languageCode;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: 0, horizontal: 8),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          _updateHighlightedPlay(playHeader, true);
        },
        child: Container(
          decoration: BoxDecoration(
              border: Border(bottom: BorderSide(), left: BorderSide()),
              color: _highlightPlayId == playHeader.playId
                  ? Theme.of(context).colorScheme.surface.withValues(red: 0.87, green: 0.87, blue: 0.9)
                  : null,
          ),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              children: [
                Container(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      _updateHighlightedPlay(playHeader, false);
                      _startSinglePlayerGame(
                          context, playHeader);
                    },
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.start,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Container(
                              //  color: Colors.red,
                                child: Html(
                                    data: " " + playHeader.getTitle(l10n, languageCode, showDetails: true, asHtml: true),
                                    style: {
                                      "p": Style(
                                          fontSize: FontSize(16),
                                          fontWeight: FontWeight.w500,
                                        margin: Margins(bottom: Margin(3), top: Margin(1.5)),
                                        padding: HtmlPaddings(top: HtmlPadding(4))
                                      ),
                                      "b": Style(
                                          fontSize: FontSize(18),
                                          fontWeight: FontWeight.bold,
                                      ),
                                    }
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(_getHeaderSubLine(playHeader),
                            style: TextStyle(fontStyle: FontStyle.italic, fontWeight: FontWeight.w600)),
                        Text(_getHeaderBodyLine(playHeader), style: TextStyle(fontStyle: FontStyle.italic)),
    
                        if (playHeader.lastTimestamp != null) Text("${l10n.matchMenu_lastActivity} " + format(playHeader.lastTimestamp!, l10n, languageCode), style: TextStyle(color: Colors.grey[500])),
                      ],
                    ),
                  ),
                ),
    
                Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Divider(),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18.0),
                      child: OverflowBar(
                        alignment: MainAxisAlignment.end,
                        overflowAlignment: OverflowBarAlignment.end,
                        children: [
    
                            IconButton(onPressed: () {
                              _updateHighlightedPlay(playHeader, false);
                              _startSinglePlayerGame(
                                  context, playHeader);
                            }, icon: Icon(Icons.not_started_outlined)),
                            IconButton(onPressed: () {
                              _updateHighlightedPlay(playHeader, false);
                              ask(
                                  icon: Icons.delete,
                                  title: playHeader.getReadablePlayId(),
                                  playHeader.state.isFinal
                                      ? l10n.dialog_deleteFinalMatch(playHeader.getReadablePlayId())
                                      : l10n.dialog_deleteOngoingMatch(playHeader.getReadablePlayId()),
                                  l10n, () {
                                setState(() {
                                  StorageService().deleteSinglePlay(playHeader);
                                });
                              });
                            }, icon: Icon(Icons.delete)),
                          ]),
                    )
                  ])
              ],
            ),
          ),),
      ),
    );
  }

  void _updateHighlightedPlay(PlayHeader playHeader, bool allowRemoveHighlight) {
    setState(() {
      if (allowRemoveHighlight && _highlightPlayId == playHeader.playId) {
        _highlightPlayId = null;
      }
      else {
        _highlightPlayId = playHeader.playId;
      }
    });
  }


  String _getHeaderSubLine(PlayHeader playHeader) {
    final l10n = AppLocalizations.of(context)!;

    final sb = StringBuffer("${playHeader.dimension} x ${playHeader.dimension}");

    final localRole = playHeader.getRoleForSinglePlay();

    if (localRole != null) {
      sb.write(" ${l10n.as} ${localRole.name}");
    }

    return sb.toString();
  }

  String _getHeaderBodyLine(PlayHeader playHeader) {

    final l10n = AppLocalizations.of(context)!;
    final sb = StringBuffer();


    if (playHeader.currentRound > 0) {
      sb.write(l10n.gameHeader_roundOf(playHeader.currentRound, playHeader.maxRounds));
    }
    if (playHeader.playMode == PlayMode.Classic) {
      sb.write(" (${playHeader.rolesSwapped == true
          ? l10n.matchMenu_gameInMatchSecond
          : l10n.matchMenu_gameInMatchFirst})");
    }
    return sb.toString();
  }

  Future<void> _startSinglePlayerGame(BuildContext context, PlayHeader header) async {
    final l10n = AppLocalizations.of(context)!;

    await showProgressDialog(l10n.dialog_loadingGame);
    final play = await StorageService().loadSinglePlayAsCurrent(header);
    if (play == null) {
      return;
    }
    Navigator.push(context,
        MaterialPageRoute(builder: (context) {
          return HyleXGround(
              widget.user,
              play);
        },
            settings: RouteSettings(name: PLAY_GROUND))).then((_) {
          // reload when navigating back
          setState(() {
            debugPrint("reload all play header");
          });
    });
  }


  void playHeaderChanged() {
    setState(() {
      debugPrint("enforce reload of play headers");
    });
  }

  List<PlayHeader> _sort(List<PlayHeader> list) {
    switch (_sortOrder) {
      case SortOrder.BY_CREATED_AT:
        return list.sortedBy((e) => e.createdAt?.toIso8601String() ?? "-"+e.getReadablePlayId()).reversed.toList();
      case SortOrder.BY_LATEST:
        return list.sortedBy((e) => e.lastTimestamp?.toIso8601String() ?? e.getReadablePlayId()).reversed.toList();
      
    }
  }

  _triggerSort(SortOrder sortOrder) {
    setState(() {
      _sortOrder = sortOrder;
    });
    PreferenceService().setInt(PreferenceService.PREF_SINGLE_PLAY_SORT_ORDER, sortOrder.index);
  }



}


