export function createId() {
  if (typeof crypto !== 'undefined' && crypto.randomUUID) {
    return crypto.randomUUID();
  }
  return `id-${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 10)}`;
}

export function ensureTeamId(team = {}) {
  return { ...team, id: team.id || createId() };
}

// Storage versioning point for rounds.
// Current round schema:
// - a, b: main round score for each team
// - bonusA, bonusB: persisted raw bonus totals for display/backward compatibility
// - bonusCountA, bonusCountB: Paso Corrido counts
// - tenCountA, tenCountB: +10 bonus counts
export function migrateRound(r = {}) {
  const bonusA = Number(r.bonusA || 0);
  const bonusB = Number(r.bonusB || 0);
  const hasPasoCountA = r.bonusCountA != null;
  const hasPasoCountB = r.bonusCountB != null;
  const hasTenCountA = r.tenCountA != null;
  const hasTenCountB = r.tenCountB != null;

  return {
    a: Number(r.a || 0),
    b: Number(r.b || 0),
    bonusA,
    bonusB,
    bonusCountA: hasPasoCountA ? Math.max(0, Number(r.bonusCountA) || 0) : 0,
    bonusCountB: hasPasoCountB ? Math.max(0, Number(r.bonusCountB) || 0) : 0,
    tenCountA: hasTenCountA ? Math.max(0, Number(r.tenCountA) || 0) : 0,
    tenCountB: hasTenCountB ? Math.max(0, Number(r.tenCountB) || 0) : 0,
    legacyBonusA: !hasPasoCountA && !hasTenCountA && bonusA > 0 ? bonusA : r.legacyBonusA,
    legacyBonusB: !hasPasoCountB && !hasTenCountB && bonusB > 0 ? bonusB : r.legacyBonusB,
    // Bonus values in force when the round was added (since v0.0.27), so a
    // later change in Ajustes doesn't rewrite old rounds when they're edited.
    ...(r.pasoValue != null ? { pasoValue: Number(r.pasoValue) } : {}),
    ...(r.tenValue != null ? { tenValue: Number(r.tenValue) } : {}),
  };
}

export function bonusTotal({ pasoCount = 0, tenCount = 0, pasoValue = 25, bonus10Value = 10 }) {
  return Math.max(0, Number(pasoCount) || 0) * pasoValue
    + Math.max(0, Number(tenCount) || 0) * bonus10Value;
}

export function canAcceptBonus({
  currentTotal,
  pendingBonusValue,
  additionalBonusValue,
  target,
  strictMode,
}) {
  if (!strictMode) return true;
  return Number(currentTotal || 0)
    + Number(pendingBonusValue || 0)
    + Number(additionalBonusValue || 0) <= Number(target || 0);
}

export function roundTotals(rounds = []) {
  return rounds.reduce((totals, round) => ({
    totalA: totals.totalA + Number(round.a || 0) + Number(round.bonusA || 0),
    totalB: totals.totalB + Number(round.b || 0) + Number(round.bonusB || 0),
  }), { totalA: 0, totalB: 0 });
}

export function winnerSide({ totalA, totalB, target }) {
  if (totalA >= target && totalA > totalB) return 'a';
  if (totalB >= target && totalB > totalA) return 'b';
  return null;
}

export function shouldIncrementSet({ bestOf, setsA, setsB, winner }) {
  if (bestOf <= 1 || !winner) return false;
  const setsToWin = Math.ceil(bestOf / 2);
  return setsA < setsToWin && setsB < setsToWin;
}

export function incrementSets({ bestOf, setsA, setsB, winner }) {
  if (!shouldIncrementSet({ bestOf, setsA, setsB, winner })) {
    return { setsA, setsB };
  }
  return {
    setsA: winner === 'a' ? setsA + 1 : setsA,
    setsB: winner === 'b' ? setsB + 1 : setsB,
  };
}

export function applyModeChange(state, nextBestOf) {
  const bestOf = Number(nextBestOf) || 1;
  const modeChanged = state.bestOf !== bestOf;
  const resetSets = modeChanged || bestOf === 1;
  return {
    ...state,
    bestOf,
    setsA: resetSets ? 0 : state.setsA,
    setsB: resetSets ? 0 : state.setsB,
    teamA: modeChanged ? ensureTeamId({ ...state.teamA, id: createId() }) : ensureTeamId(state.teamA),
    teamB: modeChanged ? ensureTeamId({ ...state.teamB, id: createId() }) : ensureTeamId(state.teamB),
  };
}

export function saveFingerprint({ rounds, totalA, totalB }) {
  return JSON.stringify({ rounds, totalA, totalB });
}

export function isDuplicateSave(history = [], fingerprint) {
  return !!fingerprint && history[0]?.fingerprint === fingerprint;
}

// Count wins between the two current teams across history.
// teamA / teamB can be team objects ({ id, name }) or plain names. A saved game
// matches a team by its id (so renaming a team keeps its record) or by its name
// (so games saved before ids existed, or after a mode change, still count).
// Optional sinceTimestamp filters to entries newer than that ms epoch.
// Returns { winsA, winsB, total } where winsA = teamA's wins.
export function headToHeadFromHistory(history, teamA, teamB, sinceTimestamp = null) {
  let winsA = 0;
  let winsB = 0;
  let total = 0;
  const norm = (t) => (typeof t === 'string' ? { name: t } : (t || {}));
  const A = norm(teamA);
  const B = norm(teamB);
  if (!Array.isArray(history) || !A.name || !B.name) {
    return { winsA, winsB, total };
  }
  const same = (saved, current) => !!saved && (
    (saved.id && current.id && saved.id === current.id) || saved.name === current.name
  );
  for (const g of history) {
    if (!g || !g.teamA || !g.teamB) continue;
    if (sinceTimestamp != null) {
      const t = new Date(g.date).getTime();
      if (Number.isNaN(t) || t < sinceTimestamp) continue;
    }
    let savedForA = null;
    let savedForB = null;
    if (same(g.teamA, A) && same(g.teamB, B)) { savedForA = g.teamA; savedForB = g.teamB; }
    else if (same(g.teamA, B) && same(g.teamB, A)) { savedForA = g.teamB; savedForB = g.teamA; }
    else continue;
    total += 1;
    if (g.winner && g.winner === savedForA.name) winsA += 1;
    else if (g.winner && g.winner === savedForB.name) winsB += 1;
  }
  return { winsA, winsB, total };
}

// Returns ms epoch for the start of "today" in the user's local timezone.
export function startOfTodayMs(now = new Date()) {
  const d = new Date(now);
  d.setHours(0, 0, 0, 0);
  return d.getTime();
}

// Winner of the game in progress. A game ended early with "Terminar ronda"
// carries forcedWinner ('a' | 'b'), which overrides the totals.
export function gameWinner({ totalA, totalB, target, forcedWinner = null }) {
  if (forcedWinner === 'a' || forcedWinner === 'b') return forcedWinner;
  return winnerSide({ totalA, totalB, target });
}

// Keeps the series score in step with the game in progress, so a win counts
// the moment it happens (no need to press Guardar first).
// state.countedWinner: side whose win of the current game is already reflected
// state.countedAdded: whether that win actually added a set (false once clinched)
// Returns a patch for state, or null when nothing needs to change.
export function syncSeriesWithWinner(state, winner) {
  const counted = state.countedWinner || null;
  const next = winner || null;
  if (counted === next) return null;
  let setsA = Number(state.setsA || 0);
  let setsB = Number(state.setsB || 0);
  if (counted && state.countedAdded) {
    if (counted === 'a') setsA = Math.max(0, setsA - 1);
    else setsB = Math.max(0, setsB - 1);
  }
  let added = false;
  if (next) {
    const inc = incrementSets({ bestOf: state.bestOf, setsA, setsB, winner: next });
    added = inc.setsA !== setsA || inc.setsB !== setsB;
    setsA = inc.setsA;
    setsB = inc.setsB;
  }
  return { setsA, setsB, countedWinner: next, countedAdded: added };
}

// Takes the current game's counted win back out of the series score
// (used when a game is discarded without saving).
export function uncountCurrentGame(state) {
  let setsA = Number(state.setsA || 0);
  let setsB = Number(state.setsB || 0);
  if (state.countedWinner && state.countedAdded) {
    if (state.countedWinner === 'a') setsA = Math.max(0, setsA - 1);
    else setsB = Math.max(0, setsB - 1);
  }
  return { setsA, setsB, countedWinner: null, countedAdded: false };
}

export function seriesWinnerSide({ bestOf, setsA, setsB }) {
  if (!bestOf || bestOf <= 1) return null;
  const setsToWin = Math.ceil(bestOf / 2);
  if (setsA >= setsToWin) return 'a';
  if (setsB >= setsToWin) return 'b';
  return null;
}

// A hand (mano) is won by one team only. Returns 'both' when both scores were
// typed, 'empty' when nothing was entered, or null when the entry is fine.
export function roundEntryProblem({ a, b, pendingCount = 0 }) {
  const na = Number(a) || 0;
  const nb = Number(b) || 0;
  if (na > 0 && nb > 0) return 'both';
  if (na === 0 && nb === 0 && !pendingCount) return 'empty';
  return null;
}
