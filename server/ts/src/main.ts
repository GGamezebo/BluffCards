// Nakama entry point: registers the table match, the lobby RPCs and the account hook.
// Built by `npm run build` into ../nakama/modules/index.js (one ES5 file, global functions).

/** Before-hook of every Nakama request the game never makes. It throws: a returned null would let the requests
 *  without a body (the account itself, its deletion) through. */
var refuseDirect: nkruntime.BeforeHookFunction<any> = function (ctx, logger) {
  logger.warn('direct request refused user=%s', ctx.userId || '');
  throw {message: 'forbidden', code: nkruntime.Codes.PERMISSION_DENIED};
};

var InitModule: nkruntime.InitModule = function (ctx, logger, nk, initializer) {
  ensureBoards(nk);
  initializer.registerMatch(MATCH_MODULE, {
    matchInit: matchInit,
    matchJoinAttempt: matchJoinAttempt,
    matchJoin: matchJoin,
    matchLeave: matchLeave,
    matchLoop: matchLoop,
    matchTerminate: matchTerminate,
    matchSignal: matchSignal,
  });
  initializer.registerRpc('bc_profile', rpcProfile);
  initializer.registerRpc('bc_games', rpcGames);
  initializer.registerRpc('bc_game_seen', rpcGameSeen);
  initializer.registerRpc('bc_contracts', rpcContracts);
  initializer.registerRpc('bc_contracts_claim', rpcContractsClaim);
  initializer.registerRpc('bc_club_gift', rpcClubGift);
  initializer.registerRpc('bc_club_gift_claim', rpcClubGiftClaim);
  initializer.registerRpc('bc_mark_visited', rpcMarkVisited);
  initializer.registerRpc('bc_set_name', rpcSetName);
  initializer.registerRpc('bc_equip', rpcEquip);
  initializer.registerRpc('bc_set_title', rpcSetTitle);
  initializer.registerRpc('bc_set_avatar', rpcSetAvatar);
  initializer.registerRpc('bc_rewards_seen', rpcRewardsSeen);
  initializer.registerRpc('bc_suggest_name', rpcSuggestName);
  initializer.registerRpc('bc_find_table', rpcFindTable);
  initializer.registerRpc('bc_create_room', rpcCreateRoom);
  initializer.registerRpc('bc_join_room', rpcJoinRoom);
  initializer.registerRpc('bc_lesson_done', rpcLessonDone);
  initializer.registerRpc('bc_leaders', rpcLeaders);
  initializer.registerRpc('bc_season_seen', rpcSeasonSeen);
  initializer.registerRpc('bc_social', rpcSocial);
  initializer.registerRpc('bc_relation', rpcRelation);
  initializer.registerRpc('bc_add_friend', rpcAddFriend);
  initializer.registerRpc('bc_create_company', rpcCreateCompany);
  initializer.registerRpc('bc_edit_company', rpcEditCompany);
  initializer.registerRpc('bc_open_company', rpcOpenCompany);
  initializer.registerRpc('bc_invite', rpcInvite);
  initializer.registerRpc('bc_report', rpcReport);
  initializer.registerRpc('bc_block', rpcBlock);
  initializer.registerRpc('bc_unblock', rpcUnblock);
  initializer.registerRpc('bc_blocked', rpcBlocked);
  initializer.registerRpc('bc_delete_account', rpcDeleteAccount);
  initializer.registerRpc('bc_link', rpcLink);
  initializer.registerRpc('bc_admin_tuning', rpcAdminTuning);
  initializer.registerRpc('bc_dev', rpcDev); // Refuses without BC_DEV=1; Nakama cannot register inside an `if`.
  initializer.registerAfterAuthenticateDevice(afterAuthenticateDevice);
  // Nakama answers any signed-in client directly, past our RPCs and their checks. What the game does not use is
  // refused, one line each: Nakama reads these calls from the source, so no loop and no `if`. Left open:
  // AuthenticateDevice, SessionRefresh; on the socket MatchJoin, MatchLeave, MatchDataSend, StatusFollow, StatusUnfollow.
  initializer.registerBeforeGetAccount(refuseDirect);
  initializer.registerBeforeGetMatchmakerStats(refuseDirect);
  initializer.registerBeforeUpdateAccount(refuseDirect);
  initializer.registerBeforeDeleteAccount(refuseDirect);
  initializer.registerBeforeAuthenticateApple(refuseDirect);
  initializer.registerBeforeAuthenticateCustom(refuseDirect);
  initializer.registerBeforeAuthenticateEmail(refuseDirect);
  initializer.registerBeforeAuthenticateFacebook(refuseDirect);
  initializer.registerBeforeAuthenticateFacebookInstantGame(refuseDirect);
  initializer.registerBeforeAuthenticateGameCenter(refuseDirect);
  initializer.registerBeforeAuthenticateGoogle(refuseDirect);
  initializer.registerBeforeAuthenticateSteam(refuseDirect);
  initializer.registerBeforeListChannelMessages(refuseDirect);
  initializer.registerBeforeListFriends(refuseDirect);
  initializer.registerBeforeListFriendsOfFriends(refuseDirect);
  initializer.registerBeforeAddFriends(refuseDirect);
  initializer.registerBeforeDeleteFriends(refuseDirect);
  initializer.registerBeforeBlockFriends(refuseDirect);
  initializer.registerBeforeImportFacebookFriends(refuseDirect);
  initializer.registerBeforeImportSteamFriends(refuseDirect);
  initializer.registerBeforeCreateGroup(refuseDirect);
  initializer.registerBeforeUpdateGroup(refuseDirect);
  initializer.registerBeforeDeleteGroup(refuseDirect);
  initializer.registerBeforeJoinGroup(refuseDirect);
  initializer.registerBeforeLeaveGroup(refuseDirect);
  initializer.registerBeforeAddGroupUsers(refuseDirect);
  initializer.registerBeforeBanGroupUsers(refuseDirect);
  initializer.registerBeforeKickGroupUsers(refuseDirect);
  initializer.registerBeforePromoteGroupUsers(refuseDirect);
  initializer.registerBeforeDemoteGroupUsers(refuseDirect);
  initializer.registerBeforeListGroupUsers(refuseDirect);
  initializer.registerBeforeListUserGroups(refuseDirect);
  initializer.registerBeforeListGroups(refuseDirect);
  initializer.registerBeforeDeleteLeaderboardRecord(refuseDirect);
  initializer.registerBeforeDeleteTournamentRecord(refuseDirect);
  initializer.registerBeforeListLeaderboardRecords(refuseDirect);
  initializer.registerBeforeWriteLeaderboardRecord(refuseDirect);
  initializer.registerBeforeListLeaderboardRecordsAroundOwner(refuseDirect);
  initializer.registerBeforeLinkApple(refuseDirect);
  initializer.registerBeforeLinkCustom(refuseDirect);
  initializer.registerBeforeLinkDevice(refuseDirect);
  initializer.registerBeforeLinkEmail(refuseDirect);
  initializer.registerBeforeLinkFacebook(refuseDirect);
  initializer.registerBeforeLinkFacebookInstantGame(refuseDirect);
  initializer.registerBeforeLinkGameCenter(refuseDirect);
  initializer.registerBeforeLinkGoogle(refuseDirect);
  initializer.registerBeforeLinkSteam(refuseDirect);
  initializer.registerBeforeListMatches(refuseDirect);
  initializer.registerBeforeListNotifications(refuseDirect);
  initializer.registerBeforeDeleteNotifications(refuseDirect);
  initializer.registerBeforeListStorageObjects(refuseDirect);
  initializer.registerBeforeReadStorageObjects(refuseDirect);
  initializer.registerBeforeWriteStorageObjects(refuseDirect);
  initializer.registerBeforeDeleteStorageObjects(refuseDirect);
  initializer.registerBeforeJoinTournament(refuseDirect);
  initializer.registerBeforeListTournamentRecords(refuseDirect);
  initializer.registerBeforeListTournaments(refuseDirect);
  initializer.registerBeforeWriteTournamentRecord(refuseDirect);
  initializer.registerBeforeListTournamentRecordsAroundOwner(refuseDirect);
  initializer.registerBeforeUnlinkApple(refuseDirect);
  initializer.registerBeforeUnlinkCustom(refuseDirect);
  initializer.registerBeforeUnlinkDevice(refuseDirect);
  initializer.registerBeforeUnlinkEmail(refuseDirect);
  initializer.registerBeforeUnlinkFacebook(refuseDirect);
  initializer.registerBeforeUnlinkFacebookInstantGame(refuseDirect);
  initializer.registerBeforeUnlinkGameCenter(refuseDirect);
  initializer.registerBeforeUnlinkGoogle(refuseDirect);
  initializer.registerBeforeUnlinkSteam(refuseDirect);
  initializer.registerBeforeGetUsers(refuseDirect);
  initializer.registerBeforeValidatePurchaseApple(refuseDirect);
  initializer.registerBeforeValidateSubscriptionApple(refuseDirect);
  initializer.registerBeforeValidatePurchaseGoogle(refuseDirect);
  initializer.registerBeforeValidateSubscriptionGoogle(refuseDirect);
  initializer.registerBeforeValidatePurchaseHuawei(refuseDirect);
  (initializer as any).registerBeforeValidatePurchaseFacebookInstant(refuseDirect);
  (initializer as any).registerBeforeListSubscriptions(refuseDirect);
  (initializer as any).registerBeforeGetSubscription(refuseDirect);
  initializer.registerBeforeListParties(refuseDirect);
  initializer.registerBeforeEvent(refuseDirect);
  initializer.registerRtBefore('ChannelJoin', refuseDirect);
  initializer.registerRtBefore('ChannelLeave', refuseDirect);
  initializer.registerRtBefore('ChannelMessageSend', refuseDirect);
  initializer.registerRtBefore('ChannelMessageUpdate', refuseDirect);
  initializer.registerRtBefore('ChannelMessageRemove', refuseDirect);
  initializer.registerRtBefore('MatchCreate', refuseDirect);
  initializer.registerRtBefore('MatchmakerAdd', refuseDirect);
  initializer.registerRtBefore('MatchmakerRemove', refuseDirect);
  initializer.registerRtBefore('PartyCreate', refuseDirect);
  initializer.registerRtBefore('PartyJoin', refuseDirect);
  initializer.registerRtBefore('PartyLeave', refuseDirect);
  initializer.registerRtBefore('PartyPromote', refuseDirect);
  initializer.registerRtBefore('PartyAccept', refuseDirect);
  initializer.registerRtBefore('PartyRemove', refuseDirect);
  initializer.registerRtBefore('PartyClose', refuseDirect);
  initializer.registerRtBefore('PartyJoinRequestList', refuseDirect);
  initializer.registerRtBefore('PartyMatchmakerAdd', refuseDirect);
  initializer.registerRtBefore('PartyMatchmakerRemove', refuseDirect);
  initializer.registerRtBefore('PartyDataSend', refuseDirect);
  initializer.registerRtBefore('PartyUpdate' as any, refuseDirect);
  initializer.registerRtBefore('StatusUpdate', refuseDirect);
  ensureTuningStored(nk, logger);
  var tuning = loadTuning(ctx, nk, logger);
  if (devAllowed(ctx.env)) logger.warn('dev tools are ON (BC_DEV=1): any player can give themself chips and levels');
  logger.info('bluffcards module loaded tuning=%s search=%d bot_scale=%d', JSON.stringify(tuning.overrides),
    tuning.values.searchSec, tuning.values.botDelayScale);
};
