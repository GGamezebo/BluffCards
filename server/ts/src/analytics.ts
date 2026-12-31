// Server-only, best effort. Storage belongs to the account; no names, cards or opponent IDs.
var METRIC_DAY = 'analytics_day';
var METRIC_GAME = 'analytics_game';
var METRIC_CANCEL = 'analytics_cancel';

function metricRow(userId: string, collection: string, key: string, value: any): nkruntime.StorageWriteRequest {
  return {userId: userId, collection: collection, key: key, value: value, permissionRead: 0, permissionWrite: 0};
}

function recordVisit(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string): void {
  try {
    var day = contractDayOf(Date.now());
    var row = metricRow(userId, METRIC_DAY, day, {active: true});
    if (!nk.storageRead([{collection: METRIC_DAY, key: day, userId: userId}]).length) nk.storageWrite([row]);
  } catch (_) { logger.warn('analytics visit unavailable'); }
}

function recordCancellation(nk: nkruntime.Nakama, logger: nkruntime.Logger, s: Seat, state: TableState, voluntary: boolean): void {
  try {
    nk.storageWrite([metricRow(s.id, METRIC_CANCEL, nk.uuidv4(), {
      mode: state.mode, size: state.size, fee: state.fee, reason: voluntary ? 'cancel' : 'disconnect',
      wait: Math.max(0, Date.now() - s.queuedAt!), budget: state.cfg.searchSec
    })]);
  } catch (_) { logger.warn('analytics cancellation unavailable'); }
}

function recordTable(nk: nkruntime.Nakama, logger: nkruntime.Logger, state: TableState, finished: boolean): void {
  try {
    var rows: nkruntime.StorageWriteRequest[] = [];
    var humans = state.seats.filter(function (s) { return s.human; }).length;
    state.seats.forEach(function (s, i) {
      if (!s.human) return;
      var shot = state.progress[i];
      rows.push(metricRow(s.id, METRIC_GAME, state.gameId, {
        kind: state.kind, mode: state.mode, size: state.size, fee: state.fee, rematch: state.reserved,
        humans: humans, started: state.startedAt, budget: state.cfg.searchSec,
        wait: s.queuedAt ? Math.max(0, state.startedAt - s.queuedAt) : null,
        duration: finished ? Math.max(0, state.endedAt - state.startedAt) : null,
        exit: finished ? s.exitKind || 'none' : null,
        completed: finished && (s.exitKind === 'free' || (!s.forfeit && !s.away && !!s.presence)),
        lost: !!s.lostLink, away: !!s.away,
        xp: shot ? shot.xp : null, level: shot ? shot.after.level : null
      }));
    });
    if (rows.length) {
      try { nk.storageWrite(rows); }
      catch (_) {
        // A deleted account must not block the other participants.
        rows.forEach(function (r) {
          try { nk.storageWrite([r]); } catch (_) { logger.warn('analytics participant unavailable'); }
        });
      }
    }
  } catch (_) { logger.warn('analytics game unavailable'); }
}
