import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';
import assert from 'node:assert/strict';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  doc,
  getDoc,
  setDoc,
  updateDoc,
  deleteDoc,
  collection,
  getDocs,
  writeBatch,
  arrayUnion,
} from 'firebase/firestore';

/** Stay under security-rules get/exists limit of 20 per batch.
 * Must match Dart `_maxDeletesPerRulesBatch` in:
 *   lib/src/room/room_repository.dart
 *   lib/src/game/game_repository.dart
 *   lib/src/game/choseong_repository.dart
 *   lib/src/game/roulette_repository.dart
 * (AUDIT-2 C-3 — Node cannot import Dart; keep in sync by hand.)
 */
const MAX_DELETES_PER_RULES_BATCH = 10;

async function commitDeletesInChunks(db, refs) {
  for (let i = 0; i < refs.length; i += MAX_DELETES_PER_RULES_BATCH) {
    const batch = writeBatch(db);
    for (const ref of refs.slice(i, i + MAX_DELETES_PER_RULES_BATCH)) {
      batch.delete(ref);
    }
    await assertSucceeds(batch.commit());
  }
}

const __dirname = dirname(fileURLToPath(import.meta.url));
const rules = readFileSync(join(__dirname, '..', 'firestore.rules'), 'utf8');

const PROJECT_ID = 'demo-sullae';
const CODE = '123456';
const HASH_OK = 'v1$abcd$deadbeef';
const HASH_BAD = 'v1$abcd$badbad';

/** @type {import('@firebase/rules-unit-testing').RulesTestEnvironment} */
let testEnv;

test.before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { rules, host: '127.0.0.1', port: 8080 },
  });
});

test.after(async () => {
  await testEnv.cleanup();
});

test.beforeEach(async () => {
  await testEnv.clearFirestore();
});

function authed(uid) {
  return testEnv.authenticatedContext(uid).firestore();
}

function unauthed() {
  return testEnv.unauthenticatedContext().firestore();
}

async function seedOpenRoom({ hostUid = 'A', hasPassword = false } = {}) {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'rooms', CODE), {
      hostUid,
      code: CODE,
      roomName: '파티',
      status: 'waiting',
      selectedGameType: 'cardDraw',
      gameSelectorUid: hostUid,
      hasPassword,
      passwordSalt: hasPassword ? 'abcd' : null,
      roundSettings: { totalRounds: 1, pickTimeLimitSec: 20 },
      customMissions: [],
      customWords: [],
      lastActivityAt: new Date(),
      expiresAt: new Date(Date.now() + 3600_000),
    });
    if (hasPassword) {
      await setDoc(doc(db, 'rooms', CODE, 'private', 'auth'), {
        passwordHash: HASH_OK,
      });
    }
    await setDoc(doc(db, 'rooms', CODE, 'participants', hostUid), {
      nickname: '방장',
      joinedAt: new Date(),
      lastSeenAt: new Date(),
    });
  });
}

// --- Criterion 0: rules get() can read private/auth even when client read is denied ---

test('0: rules get() reads private/auth while client read is denied', async () => {
  await seedOpenRoom({ hasPassword: true });

  // Client direct read must fail (T1)
  await assertFails(getDoc(doc(authed('X'), 'rooms', CODE, 'private', 'auth')));

  // Join with correct proof uses get(private/auth) inside passwordOk()
  await assertSucceeds(
    setDoc(doc(authed('X'), 'rooms', CODE, 'participants', 'X'), {
      nickname: '손님',
      passwordProof: HASH_OK,
      joinedAt: new Date(),
      lastSeenAt: new Date(),
    }),
  );
});

test('1: X can read rooms/{code}', async () => {
  await seedOpenRoom();
  await assertSucceeds(getDoc(doc(authed('X'), 'rooms', CODE)));
});

test('2: X cannot read rooms/{code}/private/auth', async () => {
  await seedOpenRoom({ hasPassword: true });
  await assertFails(getDoc(doc(authed('X'), 'rooms', CODE, 'private', 'auth')));
});

test('3: X cannot steal hostUid', async () => {
  await seedOpenRoom();
  await assertFails(updateDoc(doc(authed('X'), 'rooms', CODE), { hostUid: 'X' }));
});

test('4: X cannot delete room', async () => {
  await seedOpenRoom();
  await assertFails(deleteDoc(doc(authed('X'), 'rooms', CODE)));
});

test('5: A can delete own room', async () => {
  await seedOpenRoom();
  await assertSucceeds(deleteDoc(doc(authed('A'), 'rooms', CODE)));
});

test('6: join locked room without passwordProof denied', async () => {
  await seedOpenRoom({ hasPassword: true });
  await assertFails(
    setDoc(doc(authed('X'), 'rooms', CODE, 'participants', 'X'), {
      nickname: '손님',
      joinedAt: new Date(),
    }),
  );
});

test('7: join locked room with wrong passwordProof denied', async () => {
  await seedOpenRoom({ hasPassword: true });
  await assertFails(
    setDoc(doc(authed('X'), 'rooms', CODE, 'participants', 'X'), {
      nickname: '손님',
      passwordProof: HASH_BAD,
      joinedAt: new Date(),
    }),
  );
});

test('8: join locked room with correct passwordProof succeeds', async () => {
  await seedOpenRoom({ hasPassword: true });
  await assertSucceeds(
    setDoc(doc(authed('X'), 'rooms', CODE, 'participants', 'X'), {
      nickname: '손님',
      passwordProof: HASH_OK,
      joinedAt: new Date(),
    }),
  );
});

test('9: join open room without password succeeds', async () => {
  await seedOpenRoom({ hasPassword: false });
  await assertSucceeds(
    setDoc(doc(authed('X'), 'rooms', CODE, 'participants', 'X'), {
      nickname: '손님',
      joinedAt: new Date(),
    }),
  );
});

test('10: X cannot delete B participant', async () => {
  await seedOpenRoom();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'rooms', CODE, 'participants', 'B'), {
      nickname: 'B',
      joinedAt: new Date(),
    });
  });
  await assertFails(deleteDoc(doc(authed('X'), 'rooms', CODE, 'participants', 'B')));
});

test('11: A can kick B', async () => {
  await seedOpenRoom();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'rooms', CODE, 'participants', 'B'), {
      nickname: 'B',
      joinedAt: new Date(),
    });
  });
  await assertSucceeds(deleteDoc(doc(authed('A'), 'rooms', CODE, 'participants', 'B')));
});

test('12: B can leave', async () => {
  await seedOpenRoom();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'rooms', CODE, 'participants', 'B'), {
      nickname: 'B',
      joinedAt: new Date(),
    });
  });
  await assertSucceeds(deleteDoc(doc(authed('B'), 'rooms', CODE, 'participants', 'B')));
});

test('13: X cannot write game doc', async () => {
  await seedOpenRoom();
  await assertFails(setDoc(doc(authed('X'), 'rooms', CODE, 'game', 'current'), { phase: 'x' }));
});

test('14: member B can write game doc', async () => {
  await seedOpenRoom();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'rooms', CODE, 'participants', 'B'), {
      nickname: 'B',
      joinedAt: new Date(),
    });
  });
  await assertSucceeds(setDoc(doc(authed('B'), 'rooms', CODE, 'game', 'current'), { phase: 'play' }));
});

test('15: X cannot list participants', async () => {
  await seedOpenRoom();
  await assertFails(getDocs(collection(authed('X'), 'rooms', CODE, 'participants')));
});

test('16: member B can list participants', async () => {
  await seedOpenRoom();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'rooms', CODE, 'participants', 'B'), {
      nickname: 'B',
      joinedAt: new Date(),
    });
  });
  await assertSucceeds(getDocs(collection(authed('B'), 'rooms', CODE, 'participants')));
});

test('17: roomName longer than 30 chars denied on create', async () => {
  const name = '가'.repeat(31);
  await assertFails(
    setDoc(doc(authed('A'), 'rooms', CODE), {
      hostUid: 'A',
      code: CODE,
      roomName: name,
      status: 'waiting',
      selectedGameType: 'cardDraw',
      gameSelectorUid: 'A',
      hasPassword: false,
      roundSettings: { totalRounds: 1, pickTimeLimitSec: 20 },
    }),
  );
});

test('18: totalRounds as string denied on create', async () => {
  await assertFails(
    setDoc(doc(authed('A'), 'rooms', CODE), {
      hostUid: 'A',
      code: CODE,
      roomName: '파티',
      status: 'waiting',
      selectedGameType: 'cardDraw',
      gameSelectorUid: 'A',
      hasPassword: false,
      roundSettings: { totalRounds: '1', pickTimeLimitSec: 20 },
    }),
  );
});

test('19: host can transfer hostUid', async () => {
  await seedOpenRoom();
  await assertSucceeds(updateDoc(doc(authed('A'), 'rooms', CODE), { hostUid: 'B' }));
});

test('20: game selector B can update status and selectedGameType', async () => {
  await seedOpenRoom();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await updateDoc(doc(db, 'rooms', CODE), { gameSelectorUid: 'B' });
    await setDoc(doc(db, 'rooms', CODE, 'participants', 'B'), {
      nickname: 'B',
      joinedAt: new Date(),
    });
  });
  await assertSucceeds(
    updateDoc(doc(authed('B'), 'rooms', CODE), {
      status: 'playing',
      selectedGameType: 'nunchi',
    }),
  );
});

test('21: game selector B cannot update hostUid', async () => {
  await seedOpenRoom();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await updateDoc(doc(db, 'rooms', CODE), { gameSelectorUid: 'B' });
    await setDoc(doc(db, 'rooms', CODE, 'participants', 'B'), {
      nickname: 'B',
      joinedAt: new Date(),
    });
  });
  await assertFails(updateDoc(doc(authed('B'), 'rooms', CODE), { hostUid: 'B' }));
});

test('22: member B can update lastActivityAt only', async () => {
  await seedOpenRoom();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'rooms', CODE, 'participants', 'B'), {
      nickname: 'B',
      joinedAt: new Date(),
    });
  });
  await assertSucceeds(
    updateDoc(doc(authed('B'), 'rooms', CODE), { lastActivityAt: new Date() }),
  );
});

test('23: member B cannot update lastActivityAt + roomName', async () => {
  await seedOpenRoom();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'rooms', CODE, 'participants', 'B'), {
      nickname: 'B',
      joinedAt: new Date(),
    });
  });
  await assertFails(
    updateDoc(doc(authed('B'), 'rooms', CODE), {
      lastActivityAt: new Date(),
      roomName: '해킹',
    }),
  );
});

test('unauthenticated cannot read room', async () => {
  await seedOpenRoom();
  await assertFails(getDoc(doc(unauthed(), 'rooms', CODE)));
});

// --- Criteria 24–31 (AUDIT 2026-09-07) ---

test('24: positive control — valid room create succeeds', async () => {
  await assertSucceeds(
    setDoc(doc(authed('A'), 'rooms', CODE), {
      hostUid: 'A',
      code: CODE,
      roomName: '파티',
      status: 'waiting',
      selectedGameType: 'cardDraw',
      gameSelectorUid: 'A',
      hasPassword: false,
      passwordSalt: null,
      roundSettings: { totalRounds: 1, pickTimeLimitSec: 20 },
      customMissions: [],
      customWords: [],
      lastActivityAt: new Date(),
      expiresAt: new Date(Date.now() + 3600_000),
    }),
  );
});

test('25: non-host member cannot write private/auth', async () => {
  await seedOpenRoom({ hasPassword: true });
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'rooms', CODE, 'participants', 'B'), {
      nickname: 'B',
      joinedAt: new Date(),
    });
  });
  await assertFails(
    setDoc(doc(authed('B'), 'rooms', CODE, 'private', 'auth'), {
      passwordHash: HASH_BAD,
    }),
  );
});

test('26: host chunked deleteRoom path (6p + cards6 + history6) succeeds', async () => {
  await seedOpenRoom({ hasPassword: true });
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    for (const uid of ['B', 'C', 'D', 'E', 'F']) {
      await setDoc(doc(db, 'rooms', CODE, 'participants', uid), {
        nickname: uid,
        joinedAt: new Date(),
      });
    }
    await setDoc(doc(db, 'rooms', CODE, 'game', 'current'), { phase: 'play' });
    for (let i = 0; i < 6; i++) {
      await setDoc(doc(db, 'rooms', CODE, 'game', 'current', 'cards', `c${i}`), {
        designId: 'design1',
      });
      await setDoc(doc(db, 'rooms', CODE, 'game', 'current', 'history', `h${i}`), {
        round: i,
      });
    }
  });

  const db = authed('A');
  // Match deleteRoom order: game tree first (while host is still a member), then
  // participants, private, room.
  const refs = [
    ...[0, 1, 2, 3, 4, 5].map((i) => doc(db, 'rooms', CODE, 'game', 'current', 'cards', `c${i}`)),
    ...[0, 1, 2, 3, 4, 5].map((i) => doc(db, 'rooms', CODE, 'game', 'current', 'history', `h${i}`)),
    doc(db, 'rooms', CODE, 'game', 'current'),
    doc(db, 'rooms', CODE, 'participants', 'B'),
    doc(db, 'rooms', CODE, 'participants', 'C'),
    doc(db, 'rooms', CODE, 'participants', 'D'),
    doc(db, 'rooms', CODE, 'participants', 'E'),
    doc(db, 'rooms', CODE, 'participants', 'F'),
    doc(db, 'rooms', CODE, 'participants', 'A'),
    doc(db, 'rooms', CODE, 'private', 'auth'),
    doc(db, 'rooms', CODE),
  ];
  await commitDeletesInChunks(db, refs);
});

test('27: member chunked clear of 25 history docs succeeds', async () => {
  await seedOpenRoom();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'rooms', CODE, 'participants', 'B'), {
      nickname: 'B',
      joinedAt: new Date(),
    });
    await setDoc(doc(db, 'rooms', CODE, 'game', 'current'), { phase: 'play' });
    for (let i = 0; i < 25; i++) {
      await setDoc(doc(db, 'rooms', CODE, 'game', 'current', 'history', `h${i}`), {
        round: i,
      });
    }
  });

  const db = authed('B');
  const refs = Array.from({ length: 25 }, (_, i) =>
    doc(db, 'rooms', CODE, 'game', 'current', 'history', `h${i}`),
  );
  await commitDeletesInChunks(db, refs);
});

test('28: non-host game selector can arrayUnion customMissions', async () => {
  await seedOpenRoom();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await updateDoc(doc(db, 'rooms', CODE), { gameSelectorUid: 'B' });
    await setDoc(doc(db, 'rooms', CODE, 'participants', 'B'), {
      nickname: 'B',
      joinedAt: new Date(),
    });
  });
  await assertSucceeds(
    updateDoc(doc(authed('B'), 'rooms', CODE), {
      customMissions: arrayUnion('한 잔 더'),
    }),
  );
});

test("29: game selector cannot set status to 'lol'", async () => {
  await seedOpenRoom();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await updateDoc(doc(db, 'rooms', CODE), { gameSelectorUid: 'B' });
    await setDoc(doc(db, 'rooms', CODE, 'participants', 'B'), {
      nickname: 'B',
      joinedAt: new Date(),
    });
  });
  await assertFails(updateDoc(doc(authed('B'), 'rooms', CODE), { status: 'lol' }));
});

test('30: host cannot update roomName to 31 chars', async () => {
  await seedOpenRoom();
  await assertFails(
    updateDoc(doc(authed('A'), 'rooms', CODE), { roomName: '가'.repeat(31) }),
  );
});

test('31: member can touchLastSeen (participant lastSeenAt update)', async () => {
  await seedOpenRoom();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'rooms', CODE, 'participants', 'B'), {
      nickname: 'B',
      joinedAt: new Date(),
      lastSeenAt: new Date(0),
    });
  });
  await assertSucceeds(
    updateDoc(doc(authed('B'), 'rooms', CODE, 'participants', 'B'), {
      lastSeenAt: new Date(),
    }),
  );
});

test('32: game selector cannot set customMissions to string', async () => {
  await seedOpenRoom();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await updateDoc(doc(db, 'rooms', CODE), { gameSelectorUid: 'B' });
    await setDoc(doc(db, 'rooms', CODE, 'participants', 'B'), {
      nickname: 'B',
      joinedAt: new Date(),
    });
  });
  await assertFails(
    updateDoc(doc(authed('B'), 'rooms', CODE), { customMissions: 'x' }),
  );
});

test('33: game selector cannot set selectedGameType to non-string', async () => {
  await seedOpenRoom();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await updateDoc(doc(db, 'rooms', CODE), { gameSelectorUid: 'B' });
    await setDoc(doc(db, 'rooms', CODE, 'participants', 'B'), {
      nickname: 'B',
      joinedAt: new Date(),
    });
  });
  await assertFails(
    updateDoc(doc(authed('B'), 'rooms', CODE), { selectedGameType: 42 }),
  );
});

test('34: host cannot set hostUid to non-string', async () => {
  await seedOpenRoom();
  await assertFails(
    updateDoc(doc(authed('A'), 'rooms', CODE), { hostUid: 123 }),
  );
});

test('35: game selector can set customMissions to list (positive)', async () => {
  await seedOpenRoom();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await updateDoc(doc(db, 'rooms', CODE), { gameSelectorUid: 'B' });
    await setDoc(doc(db, 'rooms', CODE, 'participants', 'B'), {
      nickname: 'B',
      joinedAt: new Date(),
    });
  });
  await assertSucceeds(
    updateDoc(doc(authed('B'), 'rooms', CODE), {
      customMissions: ['한 잔 더'],
    }),
  );
});

// --- Anonymous auth (SPEC 2026-09-07) criteria 1–7; 8 = full suite regression ---

const ANON = 'anonA';
const ANON_CODE = '654321';

function validRoomPayload(hostUid, code) {
  return {
    hostUid,
    code,
    roomName: '익명방',
    status: 'waiting',
    selectedGameType: 'cardDraw',
    gameSelectorUid: hostUid,
    hasPassword: false,
    passwordSalt: null,
    roundSettings: { totalRounds: 1, pickTimeLimitSec: 20 },
    customMissions: [],
    customWords: [],
    lastActivityAt: new Date(),
    expiresAt: new Date(Date.now() + 3600_000),
  };
}

test('anon-1: signed-in (anon) can get single room doc', async () => {
  await seedOpenRoom();
  await assertSucceeds(getDoc(doc(authed(ANON), 'rooms', CODE)));
});

test('anon-2: signed-in (anon) cannot list rooms collection', async () => {
  await seedOpenRoom();
  await assertFails(getDocs(collection(authed(ANON), 'rooms')));
});

test('anon-3: Google uid cannot list rooms collection', async () => {
  await seedOpenRoom();
  await assertFails(getDocs(collection(authed('A'), 'rooms')));
});

test('anon-4: anon join locked room with wrong passwordProof denied', async () => {
  await seedOpenRoom({ hasPassword: true });
  await assertFails(
    setDoc(doc(authed(ANON), 'rooms', CODE, 'participants', ANON), {
      nickname: '손님',
      joinedAt: new Date(),
      passwordProof: HASH_BAD,
    }),
  );
});

test('anon-5: anon join locked room with correct passwordProof succeeds', async () => {
  await seedOpenRoom({ hasPassword: true });
  await assertSucceeds(
    setDoc(doc(authed(ANON), 'rooms', CODE, 'participants', ANON), {
      nickname: '손님',
      joinedAt: new Date(),
      passwordProof: HASH_OK,
    }),
  );
});

test('anon-6: anon can create room with valid fields', async () => {
  await assertSucceeds(
    setDoc(doc(authed(ANON), 'rooms', ANON_CODE), validRoomPayload(ANON, ANON_CODE)),
  );
});

test('anon-7: anon cannot delete someone else room', async () => {
  await seedOpenRoom({ hostUid: 'A' });
  await assertFails(deleteDoc(doc(authed(ANON), 'rooms', CODE)));
});
