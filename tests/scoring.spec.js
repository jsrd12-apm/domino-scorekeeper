import { test, expect } from '@playwright/test';
import {
  applyModeChange,
  bonusTotal,
  canAcceptBonus,
  createId,
  incrementSets,
  isDuplicateSave,
  migrateRound,
  roundTotals,
  saveFingerprint,
  gameWinner,
  syncSeriesWithWinner,
  uncountCurrentGame,
  seriesWinnerSide,
  roundEntryProblem,
} from '../src/scoring.js';

test.describe('scoring domain helpers', () => {
  test('round totals include paso and +10 bonus totals', () => {
    const rounds = [
      { a: 30, b: 0, bonusA: bonusTotal({ pasoCount: 1, tenCount: 1, pasoValue: 25, bonus10Value: 10 }), bonusB: 0 },
      { a: 0, b: 40, bonusA: 0, bonusB: bonusTotal({ pasoCount: 2, tenCount: 0, pasoValue: 25, bonus10Value: 10 }) },
    ];

    expect(roundTotals(rounds)).toEqual({ totalA: 65, totalB: 90 });
  });

  test('set increment in best-of-3 stops at clinch', () => {
    expect(incrementSets({ bestOf: 3, setsA: 0, setsB: 0, winner: 'a' })).toEqual({ setsA: 1, setsB: 0 });
    expect(incrementSets({ bestOf: 3, setsA: 1, setsB: 0, winner: 'a' })).toEqual({ setsA: 2, setsB: 0 });
    expect(incrementSets({ bestOf: 3, setsA: 2, setsB: 0, winner: 'a' })).toEqual({ setsA: 2, setsB: 0 });
    expect(incrementSets({ bestOf: 1, setsA: 0, setsB: 0, winner: 'a' })).toEqual({ setsA: 0, setsB: 0 });
  });

  test('mode change semantics keep same mode and reset different modes', () => {
    const state = {
      bestOf: 3,
      setsA: 1,
      setsB: 0,
      teamA: { id: createId(), name: 'Nosotros' },
      teamB: { id: createId(), name: 'Ellos' },
    };

    const same = applyModeChange(state, 3);
    expect(same.setsA).toBe(1);
    expect(same.setsB).toBe(0);
    expect(same.teamA.id).toBe(state.teamA.id);

    const different = applyModeChange(state, 5);
    expect(different.setsA).toBe(0);
    expect(different.setsB).toBe(0);
    expect(different.teamA.id).not.toBe(state.teamA.id);

    const single = applyModeChange(state, 1);
    expect(single.setsA).toBe(0);
    expect(single.setsB).toBe(0);
  });

  test('duplicate save fingerprint guard only checks the latest history entry', () => {
    const fingerprint = saveFingerprint({ rounds: [{ a: 200, b: 0 }], totalA: 200, totalB: 0 });

    expect(isDuplicateSave([{ fingerprint }], fingerprint)).toBe(true);
    expect(isDuplicateSave([{ fingerprint: 'other' }, { fingerprint }], fingerprint)).toBe(false);
  });

  test('migrateRound defaults missing +10 counts while preserving raw legacy bonus totals', () => {
    const migrated = migrateRound({ a: 20, b: 0, bonusA: 35 });

    expect(migrated).toMatchObject({
      a: 20,
      b: 0,
      bonusA: 35,
      bonusB: 0,
      bonusCountA: 0,
      bonusCountB: 0,
      tenCountA: 0,
      tenCountB: 0,
      legacyBonusA: 35,
    });
  });

  test('strict bonus mode can be disabled', () => {
    expect(canAcceptBonus({
      currentTotal: 199,
      pendingBonusValue: 25,
      additionalBonusValue: 25,
      target: 200,
      strictMode: false,
    })).toBe(true);
  });

  test('strict bonus allows exactly hitting the target', () => {
    expect(canAcceptBonus({
      currentTotal: 170,
      pendingBonusValue: 5,
      additionalBonusValue: 25,
      target: 200,
      strictMode: true,
    })).toBe(true);
  });

  test('strict bonus rejects overshooting by one', () => {
    expect(canAcceptBonus({
      currentTotal: 175,
      pendingBonusValue: 0,
      additionalBonusValue: 26,
      target: 200,
      strictMode: true,
    })).toBe(false);
  });

  test('strict bonus counts stacked pending bonuses', () => {
    expect(canAcceptBonus({
      currentTotal: 170,
      pendingBonusValue: 0,
      additionalBonusValue: 25,
      target: 200,
      strictMode: true,
    })).toBe(true);
    expect(canAcceptBonus({
      currentTotal: 170,
      pendingBonusValue: 25,
      additionalBonusValue: 25,
      target: 200,
      strictMode: true,
    })).toBe(false);
  });

  test('strict bonus rejects when current total already exceeds target', () => {
    expect(canAcceptBonus({
      currentTotal: 205,
      pendingBonusValue: 0,
      additionalBonusValue: 10,
      target: 200,
      strictMode: true,
    })).toBe(false);
  });

  test('strict bonus arithmetic includes pending paso and +10 values', () => {
    const pendingBonusValue = bonusTotal({ pasoCount: 1, tenCount: 2, pasoValue: 25, bonus10Value: 10 });
    expect(canAcceptBonus({
      currentTotal: 140,
      pendingBonusValue,
      additionalBonusValue: 15,
      target: 200,
      strictMode: true,
    })).toBe(true);
    expect(canAcceptBonus({
      currentTotal: 141,
      pendingBonusValue,
      additionalBonusValue: 15,
      target: 200,
      strictMode: true,
    })).toBe(false);
  });
});

test.describe('series and early-end helpers', () => {
  test('forced winner overrides totals', () => {
    expect(gameWinner({ totalA: 50, totalB: 120, target: 200, forcedWinner: 'a' })).toBe('a');
    expect(gameWinner({ totalA: 50, totalB: 210, target: 200 })).toBe('b');
    expect(gameWinner({ totalA: 50, totalB: 120, target: 200 })).toBe(null);
  });

  test('a win is added to the series once and taken back when it goes away', () => {
    const base = { bestOf: 3, setsA: 0, setsB: 0, countedWinner: null, countedAdded: false };
    const won = { ...base, ...syncSeriesWithWinner(base, 'a') };
    expect(won).toMatchObject({ setsA: 1, setsB: 0, countedWinner: 'a', countedAdded: true });
    expect(syncSeriesWithWinner(won, 'a')).toBe(null);
    const undone = { ...won, ...syncSeriesWithWinner(won, null) };
    expect(undone).toMatchObject({ setsA: 0, setsB: 0, countedWinner: null });
    const flipped = { ...won, ...syncSeriesWithWinner(won, 'b') };
    expect(flipped).toMatchObject({ setsA: 0, setsB: 1, countedWinner: 'b' });
  });

  test('a clinched series is not pushed past the clinch', () => {
    const s = { bestOf: 3, setsA: 2, setsB: 0, countedWinner: null, countedAdded: false };
    const next = { ...s, ...syncSeriesWithWinner(s, 'a') };
    expect(next).toMatchObject({ setsA: 2, countedWinner: 'a', countedAdded: false });
    expect({ ...next, ...syncSeriesWithWinner(next, null) }).toMatchObject({ setsA: 2 });
  });

  test('single games never add sets', () => {
    const s = { bestOf: 1, setsA: 0, setsB: 0 };
    expect(syncSeriesWithWinner(s, 'a')).toMatchObject({ setsA: 0, setsB: 0, countedAdded: false });
  });

  test('uncounting removes only what was added', () => {
    expect(uncountCurrentGame({ setsA: 1, setsB: 1, countedWinner: 'b', countedAdded: true })).toMatchObject({ setsA: 1, setsB: 0 });
    expect(uncountCurrentGame({ setsA: 2, setsB: 0, countedWinner: 'a', countedAdded: false })).toMatchObject({ setsA: 2, setsB: 0 });
  });

  test('series winner and entry checks', () => {
    expect(seriesWinnerSide({ bestOf: 3, setsA: 2, setsB: 1 })).toBe('a');
    expect(seriesWinnerSide({ bestOf: 5, setsA: 2, setsB: 1 })).toBe(null);
    expect(seriesWinnerSide({ bestOf: 1, setsA: 5, setsB: 0 })).toBe(null);
    expect(roundEntryProblem({ a: '30', b: '20' })).toBe('both');
    expect(roundEntryProblem({ a: '', b: '' })).toBe('empty');
    expect(roundEntryProblem({ a: '', b: '', pendingCount: 1 })).toBe(null);
    expect(roundEntryProblem({ a: '30', b: '' })).toBe(null);
  });
});
