import { after, before, beforeEach, test } from 'node:test';
import { readFileSync } from 'node:fs';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection, deleteDoc, doc, getDoc, getDocs, query, serverTimestamp,
  setDoc, Timestamp, where,
} from 'firebase/firestore';

let env;
let budi;
let dewi;
let guest;

const record = (uid, extra = {}) => ({
  uid,
  name: uid,
  employee_id: '1',
  address: 'Jakarta',
  description: 'Attend',
  datetime: '05 Nov 2026, 08:00',
  type: 'attendance',
  created_at: Timestamp.fromMillis(Date.now() - 60_000),
  synced_at: serverTimestamp(),
  ...extra,
});

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-attendin',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
  budi = env.authenticatedContext('budi').firestore();
  dewi = env.authenticatedContext('dewi').firestore();
  guest = env.unauthenticatedContext().firestore();
});
beforeEach(() => env.clearFirestore());
after(() => env.cleanup());

test('pemilik bisa menulis dan membaca absensinya', async () => {
  await assertSucceeds(setDoc(doc(budi, 'attendance/budi_1'), record('budi')));
  await assertSucceeds(getDoc(doc(budi, 'attendance/budi_1')));
  await assertSucceeds(
    getDocs(query(collection(budi, 'attendance'), where('uid', '==', 'budi'))),
  );
});

test('tanpa login semuanya ditolak', async () => {
  await assertFails(setDoc(doc(guest, 'attendance/budi_1'), record('budi')));
  await assertFails(getDocs(collection(guest, 'attendance')));
});

test('data orang lain tidak bisa dibaca', async () => {
  await setDoc(doc(budi, 'attendance/budi_1'), record('budi'));
  await assertFails(getDoc(doc(dewi, 'attendance/budi_1')));
  await assertFails(getDocs(collection(dewi, 'attendance')));
  await assertFails(
    getDocs(query(collection(dewi, 'attendance'), where('uid', '==', 'budi'))),
  );
});

test('tidak bisa absen atas nama orang lain', async () => {
  await assertFails(setDoc(doc(dewi, 'attendance/budi_1'), record('budi')));
  await assertFails(setDoc(doc(dewi, 'attendance/budi_1'), record('dewi')));
});

test('absensi tidak bisa diubah atau dihapus, tapi boleh dikirim ulang', async () => {
  const ref = doc(budi, 'attendance/budi_1');
  const data = record('budi');
  await setDoc(ref, data);

  await assertSucceeds(setDoc(ref, { ...data, synced_at: serverTimestamp() }, { merge: true }));
  await assertFails(setDoc(ref, { ...data, description: 'Lebih awal' }, { merge: true }));
  await assertFails(deleteDoc(ref));
});

test('jam palsu dan field asing ditolak', async () => {
  const ref = doc(budi, 'attendance/budi_1');
  const tomorrow = Timestamp.fromMillis(Date.now() + 86_400_000);
  await assertFails(setDoc(ref, record('budi', { created_at: tomorrow })));
  await assertFails(setDoc(ref, record('budi', { synced_at: Timestamp.now() })));
  await assertFails(setDoc(ref, record('budi', { admin: true })));
});
