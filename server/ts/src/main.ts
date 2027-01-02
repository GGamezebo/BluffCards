// Nakama entry point: registers the table match, the lobby RPCs and the account hook.
// Built by `npm run build` into ../nakama/modules/index.js (one ES5 file, global functions).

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
  ensureTuningStored(nk, logger);
  var tuning = loadTuning(ctx, nk, logger);
  if (devAllowed(ctx.env)) logger.warn('dev tools are ON (BC_DEV=1): any player can give themself chips and levels');
  logger.info('bluffcards module loaded tuning=%s search=%d bot_scale=%d', JSON.stringify(tuning.overrides),
    tuning.values.searchSec, tuning.values.botDelayScale);
};
